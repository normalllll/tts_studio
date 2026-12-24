//! Downloads one file in parallel segments from sources that serve the same
//! bytes. The parts already written are recorded beside the partial file, so
//! a download continues after an interruption or a change of source, and a
//! file gets its final name only after its SHA-256 was checked.

use crate::{
    api::problem::{Problem, ProblemCode},
    files,
};
use anyhow::{bail, ensure, Context, Result};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::{
    fs::{self, File, OpenOptions},
    io::{Read, Seek, SeekFrom, Write},
    path::{Path, PathBuf},
    sync::{
        atomic::{AtomicU32, AtomicU64, AtomicUsize, Ordering},
        Arc, Mutex, OnceLock,
    },
    time::Duration,
};
use tokio::{sync::watch, time::timeout};
use tokio_util::sync::CancellationToken;

const SEGMENT: u64 = 16 * 1024 * 1024;
const CONNECTIONS: usize = 8;

/// How long and how often sources are tried.
#[derive(Debug, Clone, Copy)]
pub struct Patience {
    /// Without any data for this long, a connection has failed.
    pub stall: Duration,
    /// The wait after a first failure; it doubles up to eight times this.
    pub backoff: Duration,
    /// Failures in a row before the next source is tried.
    pub failures: u32,
}

impl Default for Patience {
    fn default() -> Self {
        Self {
            stall: Duration::from_secs(30),
            backoff: Duration::from_secs(1),
            failures: 6,
        }
    }
}

/// A file to download, with its address at each source by source id.
#[derive(Debug, Clone)]
pub struct Job {
    pub name: String,
    pub size: u64,
    pub sha256: String,
    pub urls: Vec<(String, String)>,
}

#[derive(Serialize, Deserialize)]
struct Record {
    size: u64,
    sha256: String,
    segment: u64,
    /// Bytes written of each segment.
    done: Vec<u64>,
}

/// The partial file of a download and its record of written parts.
#[derive(Debug, Clone)]
pub struct Partial {
    pub data: PathBuf,
    record: PathBuf,
}

impl Partial {
    pub fn new(folder: &Path, sha256: &str) -> Self {
        let name = &sha256[..16.min(sha256.len())];
        Self {
            data: folder.join(format!("{name}.part")),
            record: folder.join(format!("{name}.json")),
        }
    }

    fn load(&self, size: u64, sha256: &str) -> Option<Record> {
        let record: Record = serde_json::from_slice(&fs::read(&self.record).ok()?).ok()?;
        let count = size.div_ceil(SEGMENT) as usize;
        let written = fs::metadata(&self.data).ok()?.len();
        (record.size == size
            && record.sha256 == sha256
            && record.segment == SEGMENT
            && record.done.len() == count
            && written == size)
            .then_some(record)
    }

    /// Bytes already downloaded; zero when there is nothing to continue.
    pub fn downloaded(&self, size: u64, sha256: &str) -> u64 {
        self.load(size, sha256)
            .map_or(0, |record| record.done.iter().sum())
    }

    /// Writes the progress. Segments finish at the same time and share the
    /// temporary file, so the lock is held until it is renamed.
    fn save(&self, record: &Mutex<Record>) -> Result<()> {
        let record = record.lock().unwrap();
        let temporary = self.record.with_extension("tmp");
        fs::write(&temporary, serde_json::to_vec(&*record)?)
            .and_then(|()| fs::rename(&temporary, &self.record))
            .with_context(|| format!("cannot write {}", self.record.display()))
    }

    pub fn exists(&self) -> bool {
        self.data.exists() || self.record.exists()
    }

    pub fn remove(&self) {
        let _ = fs::remove_file(&self.data);
        let _ = fs::remove_file(&self.record);
    }
}

pub fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|byte| format!("{byte:02x}")).collect()
}

fn cancelled() -> Problem {
    Problem::new(ProblemCode::Cancelled, "")
}

/// Hashes a file, reporting the bytes read so far.
pub fn sha256(path: &Path, cancel: &CancellationToken, progress: impl Fn(u64)) -> Result<String> {
    let mut file = File::open(path).with_context(|| format!("cannot open {}", path.display()))?;
    let mut hash = Sha256::new();
    let mut buffer = vec![0; 4 << 20];
    let mut total = 0;
    loop {
        ensure!(!cancel.is_cancelled(), cancelled());
        let count = file.read(&mut buffer)?;
        if count == 0 {
            return Ok(hex(&hash.finalize()));
        }
        hash.update(&buffer[..count]);
        total += count as u64;
        progress(total);
    }
}

fn http() -> &'static reqwest::Client {
    static CLIENT: OnceLock<reqwest::Client> = OnceLock::new();
    CLIENT.get_or_init(|| {
        reqwest::Client::builder()
            .user_agent("tts-studio")
            .connect_timeout(Duration::from_secs(15))
            .build()
            .expect("HTTP client")
    })
}

struct Shared {
    job: Job,
    partial: Partial,
    record: Mutex<Record>,
    next: AtomicUsize,
    downloaded: Arc<AtomicU64>,
    /// Failures in a row at the current source.
    failures: AtomicU32,
    /// Sources given up on since the last byte arrived.
    given_up: AtomicUsize,
    position: Mutex<Position>,
    source: Arc<Mutex<String>>,
    /// The id of the source to try first; it may change at any time.
    preferred: watch::Receiver<String>,
    patience: Patience,
}

/// Which source is in use: the number of steps from the preferred one.
#[derive(Clone, PartialEq)]
struct Position {
    preferred: String,
    steps: usize,
}

enum Failure {
    /// The user chose another source.
    Moved,
    /// Trying again or elsewhere may help.
    Source(String),
    /// The source has another file, or none, at this address.
    Changed(String),
    Fatal(anyhow::Error),
}

impl Shared {
    /// The source to use now. A new preference starts over with it.
    fn current(&self) -> (Position, &(String, String)) {
        let preferred = self.preferred.borrow().clone();
        let mut position = self.position.lock().unwrap();
        if position.preferred != preferred {
            *position = Position {
                preferred,
                steps: 0,
            };
            self.failures.store(0, Ordering::Relaxed);
            self.given_up.store(0, Ordering::Relaxed);
        }
        let mut sources: Vec<_> = self.job.urls.iter().collect();
        sources.sort_by_key(|(id, _)| *id != position.preferred);
        (position.clone(), sources[position.steps % sources.len()])
    }

    /// Leaves a source that keeps failing. False once every source failed.
    fn leave(&self, from: &Position) -> bool {
        let mut position = self.position.lock().unwrap();
        // Only the first of the parallel connections moves on.
        if *position == *from {
            position.steps += 1;
            self.failures.store(0, Ordering::Relaxed);
            self.given_up.fetch_add(1, Ordering::Relaxed);
        }
        self.given_up.load(Ordering::Relaxed) < self.job.urls.len()
    }

    /// Appends to a segment until it is complete.
    async fn fetch(&self, index: usize, url: &str) -> Result<(), Failure> {
        let start = index as u64 * SEGMENT;
        let length = SEGMENT.min(self.job.size - start);
        let done = self.record.lock().unwrap().done[index];
        if done == length {
            return Ok(());
        }
        let temporary = |error: reqwest::Error| Failure::Source(error_text(&error));
        let range = format!("bytes={}-{}", start + done, start + length - 1);
        let request = http().get(url).header("Range", range).send();
        let mut preferred = self.preferred.clone();
        preferred.mark_unchanged();
        let response = tokio::select! {
            response = timeout(self.patience.stall, request) => response,
            Ok(()) = preferred.changed() => return Err(Failure::Moved),
        };
        let mut response = response
            .map_err(|_| Failure::Source("the connection timed out".into()))?
            .map_err(temporary)?;
        let status = response.status();
        if status.as_u16() == 404 {
            return Err(Failure::Changed(format!("HTTP {status}")));
        }
        // "bytes 0-9/100". ModelScope answers with status 200 and this header
        // for files outside its large file storage.
        let range = response
            .headers()
            .get("content-range")
            .and_then(|value| value.to_str().ok()?.strip_prefix("bytes ")?.split_once('/'))
            .map(|(range, total)| (range.split('-').next().unwrap_or_default(), total));
        let first = match range {
            Some((first, total)) => {
                if total.parse().is_ok_and(|total: u64| total != self.job.size) {
                    return Err(Failure::Changed("the file has another size".into()));
                }
                first.parse().ok()
            }
            None => Some(0),
        };
        if !status.is_success() || first != Some(start + done) {
            return Err(Failure::Source(format!("HTTP {status}")));
        }
        let fatal = |error: std::io::Error| Failure::Fatal(error.into());
        let mut file = OpenOptions::new()
            .write(true)
            .open(&self.partial.data)
            .map_err(fatal)?;
        file.seek(SeekFrom::Start(start + done)).map_err(fatal)?;
        let mut written = done;
        while written < length {
            let chunk = tokio::select! {
                chunk = timeout(self.patience.stall, response.chunk()) => chunk,
                Ok(()) = preferred.changed() => return Err(Failure::Moved),
            };
            let chunk = chunk
                .map_err(|_| Failure::Source("the connection stalled".into()))?
                .map_err(temporary)?
                .ok_or_else(|| Failure::Source("the connection closed early".into()))?;
            let count = chunk.len().min((length - written) as usize);
            file.write_all(&chunk[..count]).map_err(fatal)?;
            written += count as u64;
            self.record.lock().unwrap().done[index] = written;
            self.downloaded.fetch_add(count as u64, Ordering::Relaxed);
            self.failures.store(0, Ordering::Relaxed);
            self.given_up.store(0, Ordering::Relaxed);
        }
        Ok(())
    }

    async fn work(&self) -> Result<()> {
        let count = self.record.lock().unwrap().done.len();
        loop {
            let index = self.next.fetch_add(1, Ordering::Relaxed);
            if index >= count {
                return Ok(());
            }
            loop {
                let (position, (id, url)) = self.current();
                self.source.lock().unwrap().clone_from(id);
                let (reason, changed) = match self.fetch(index, url).await {
                    Ok(()) => break,
                    Err(Failure::Moved) => continue,
                    Err(Failure::Fatal(error)) => return Err(error),
                    Err(Failure::Source(reason)) => (reason, false),
                    Err(Failure::Changed(reason)) => (reason, true),
                };
                let failures = self.failures.fetch_add(1, Ordering::Relaxed) + 1;
                if (changed || failures >= self.patience.failures) && !self.leave(&position) {
                    bail!(if changed {
                        Problem::new(ProblemCode::SourceChanged, self.job.name.clone())
                    } else {
                        Problem::new(ProblemCode::Network, format!("{id}: {reason}"))
                    });
                }
                tokio::time::sleep(self.patience.backoff * (1 << failures.min(4)) / 2).await;
            }
            self.partial.save(&self.record)?;
        }
    }
}

/// The error with its causes, which `reqwest` leaves out of its own text.
fn error_text(error: &reqwest::Error) -> String {
    let mut text = error.to_string();
    let mut source = std::error::Error::source(error);
    while let Some(cause) = source {
        text = cause.to_string();
        source = cause.source();
    }
    text
}

/// Observes a running download.
#[derive(Clone, Default)]
pub struct Progress {
    pub downloaded: Arc<AtomicU64>,
    /// Bytes hashed after the download finished.
    pub verified: Arc<AtomicU64>,
    /// The source in use.
    pub source: Arc<Mutex<String>>,
}

/// Downloads `job` into `partial`, checks it and moves it to `target`, which
/// must not exist. Cancelling keeps what was downloaded.
pub async fn download(
    job: Job,
    partial: Partial,
    target: &Path,
    preferred: watch::Receiver<String>,
    progress: Progress,
    patience: Patience,
    cancel: &CancellationToken,
) -> Result<()> {
    let folder = partial.data.parent().context("invalid download folder")?;
    fs::create_dir_all(folder).with_context(|| format!("cannot create {}", folder.display()))?;
    let record = match partial.load(job.size, &job.sha256) {
        Some(record) => record,
        None => {
            partial.remove();
            let file = File::create(&partial.data)
                .with_context(|| format!("cannot write {}", partial.data.display()))?;
            // Reserves the space, so a full disk shows now and not at the end.
            file.set_len(job.size).map_err(|error| {
                partial.remove();
                match files::free_space(folder) {
                    Some(available) if available < job.size => {
                        anyhow::Error::new(Problem::disk_full(job.size, available))
                    }
                    _ => error.into(),
                }
            })?;
            Record {
                size: job.size,
                sha256: job.sha256.clone(),
                segment: SEGMENT,
                done: vec![0; job.size.div_ceil(SEGMENT) as usize],
            }
        }
    };
    progress
        .downloaded
        .store(record.done.iter().sum(), Ordering::Relaxed);
    let first = preferred.borrow().clone();
    let shared = Arc::new(Shared {
        record: Mutex::new(record),
        next: AtomicUsize::new(0),
        downloaded: progress.downloaded.clone(),
        failures: AtomicU32::new(0),
        given_up: AtomicUsize::new(0),
        position: Mutex::new(Position {
            preferred: first,
            steps: 0,
        }),
        source: progress.source.clone(),
        preferred,
        patience,
        partial: partial.clone(),
        job,
    });
    partial.save(&shared.record)?;

    let mut workers = tokio::task::JoinSet::new();
    for _ in 0..CONNECTIONS {
        let shared = shared.clone();
        workers.spawn(async move { shared.work().await });
    }
    let result = loop {
        tokio::select! {
            () = cancel.cancelled() => break Err(cancelled().into()),
            finished = workers.join_next() => match finished {
                None => break Ok(()),
                Some(Ok(Ok(()))) => {}
                Some(Ok(Err(error))) => break Err(error),
                Some(Err(error)) => break Err(error.into()),
            },
        }
    };
    workers.shutdown().await;
    partial.save(&shared.record)?;
    result?;

    let (data, token) = (partial.data.clone(), cancel.clone());
    let verified = progress.verified.clone();
    let actual = tokio::task::spawn_blocking(move || {
        sha256(&data, &token, |bytes| {
            verified.store(bytes, Ordering::Relaxed)
        })
    })
    .await??;
    if actual != shared.job.sha256 {
        partial.remove();
        bail!(Problem::new(
            ProblemCode::HashMismatch,
            shared.job.name.clone()
        ));
    }
    publish(&partial.data, target)?;
    partial.remove();
    Ok(())
}

/// Gives a finished file its final name without replacing another file.
pub fn publish(from: &Path, target: &Path) -> Result<()> {
    ensure!(
        !target.exists(),
        Problem::new(ProblemCode::ModelFileExists, target.display().to_string())
    );
    if let Some(folder) = target.parent() {
        fs::create_dir_all(folder)?;
    }
    fs::rename(from, target).with_context(|| format!("cannot write {}", target.display()))
}

#[cfg(test)]
pub mod tests {
    use super::*;
    use crate::files::testing::Temp;
    use axum::{
        body::Body,
        extract::State,
        http::{HeaderMap, StatusCode},
        response::Response,
        routing::get,
        Router,
    };
    use std::sync::atomic::AtomicBool;

    const PATIENCE: Patience = Patience {
        stall: Duration::from_millis(400),
        backoff: Duration::from_millis(1),
        failures: 3,
    };

    /// A source with switches for the ways one fails.
    pub struct Server {
        bytes: Vec<u8>,
        /// Bytes to serve before connections break off.
        pub budget: AtomicU64,
        ignores_ranges: AtomicBool,
        /// Answers ranges with status 200.
        plain_status: AtomicBool,
        stalls: AtomicBool,
        pub requests: AtomicUsize,
    }

    async fn serve(State(server): State<Arc<Server>>, headers: HeaderMap) -> Response {
        server.requests.fetch_add(1, Ordering::Relaxed);
        if server.stalls.load(Ordering::Relaxed) {
            std::future::pending::<()>().await;
        }
        if server.ignores_ranges.load(Ordering::Relaxed) {
            return Response::new(Body::from(server.bytes.clone()));
        }
        let range = headers["range"].to_str().unwrap().strip_prefix("bytes=");
        let (start, end) = range.unwrap().split_once('-').unwrap();
        let (start, end): (usize, usize) = (start.parse().unwrap(), end.parse().unwrap());
        let wanted = (end + 1 - start) as u64;
        let granted = server
            .budget
            .try_update(Ordering::SeqCst, Ordering::SeqCst, |left| {
                Some(left.saturating_sub(wanted))
            })
            .unwrap()
            .min(wanted);
        Response::builder()
            .status(if granted == 0 {
                StatusCode::SERVICE_UNAVAILABLE
            } else if server.plain_status.load(Ordering::Relaxed) {
                StatusCode::OK
            } else {
                StatusCode::PARTIAL_CONTENT
            })
            .header(
                "content-range",
                format!("bytes {start}-{end}/{}", server.bytes.len()),
            )
            .body(Body::from(
                server.bytes[start..start + granted as usize].to_vec(),
            ))
            .unwrap()
    }

    pub async fn server(bytes: Vec<u8>, budget: u64) -> (String, Arc<Server>) {
        let server = Arc::new(Server {
            bytes,
            budget: AtomicU64::new(budget),
            ignores_ranges: AtomicBool::new(false),
            plain_status: AtomicBool::new(false),
            stalls: AtomicBool::new(false),
            requests: AtomicUsize::new(0),
        });
        let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
        let url = format!("http://{}/file", listener.local_addr().unwrap());
        let app = Router::new()
            .route("/file", get(serve))
            .with_state(server.clone());
        tokio::spawn(async move { axum::serve(listener, app).await.unwrap() });
        (url, server)
    }

    /// Two whole segments and a bit, different everywhere.
    fn content() -> Vec<u8> {
        (0..(SEGMENT * 2 + 1000) as u32 / 4)
            .flat_map(|value| value.wrapping_mul(2_654_435_761).to_le_bytes())
            .collect()
    }

    pub fn hash(bytes: &[u8]) -> String {
        hex(&Sha256::digest(bytes))
    }

    fn job(bytes: &[u8], urls: &[&str]) -> Job {
        Job {
            name: "model.gguf".into(),
            size: bytes.len() as u64,
            sha256: hash(bytes),
            urls: urls
                .iter()
                .enumerate()
                .map(|(index, url)| (format!("source{index}"), (*url).to_owned()))
                .collect(),
        }
    }

    async fn run(
        temp: &Temp,
        job: &Job,
        prefer: &str,
        cancel: &CancellationToken,
    ) -> Result<Progress> {
        let progress = Progress::default();
        let (_sender, preferred) = watch::channel(prefer.to_owned());
        download(
            job.clone(),
            Partial::new(&temp.0, &job.sha256),
            &temp.path("model.gguf"),
            preferred,
            progress.clone(),
            PATIENCE,
            cancel,
        )
        .await?;
        Ok(progress)
    }

    fn code(result: Result<Progress>) -> ProblemCode {
        Problem::from_error(result.err().expect("an error")).code
    }

    #[tokio::test]
    async fn continues_an_interrupted_download_from_the_other_source() {
        let temp = Temp::new();
        let bytes = content();
        let (first, _) = server(bytes.clone(), SEGMENT + SEGMENT / 2).await;
        let interrupted = job(&bytes, &[&first]);
        let cancel = CancellationToken::new();
        assert_eq!(
            code(run(&temp, &interrupted, "source0", &cancel).await),
            ProblemCode::Network
        );
        assert!(!temp.path("model.gguf").exists());
        let partial = Partial::new(&temp.0, &interrupted.sha256);
        let downloaded = partial.downloaded(interrupted.size, &interrupted.sha256);
        assert_eq!(downloaded, SEGMENT + SEGMENT / 2);

        // The first source is still down; the second serves only what is left.
        let (second, server) = server(bytes.clone(), bytes.len() as u64 - downloaded).await;
        let resumed = job(&bytes, &[&first, &second]);
        let progress = run(&temp, &resumed, "source0", &cancel).await.unwrap();
        assert_eq!(*progress.source.lock().unwrap(), "source1");
        assert!(server.requests.load(Ordering::Relaxed) > 0);
        assert_eq!(fs::read(temp.path("model.gguf")).unwrap(), bytes);
        assert!(!partial.exists());
    }

    #[test]
    fn segments_finishing_together_all_save_the_progress() {
        let temp = Temp::new();
        let partial = Partial::new(&temp.0, &"0".repeat(64));
        let record = Mutex::new(Record {
            size: SEGMENT,
            sha256: "0".repeat(64),
            segment: SEGMENT,
            done: vec![1],
        });
        std::thread::scope(|scope| {
            for _ in 0..8 {
                scope.spawn(|| {
                    for _ in 0..50 {
                        partial.save(&record).unwrap();
                    }
                });
            }
        });
    }

    #[tokio::test]
    async fn starts_with_the_preferred_source() {
        let temp = Temp::new();
        let bytes = content();
        let (first, unused) = server(bytes.clone(), u64::MAX).await;
        let (second, _) = server(bytes.clone(), u64::MAX).await;
        let job = job(&bytes, &[&first, &second]);
        run(&temp, &job, "source1", &CancellationToken::new())
            .await
            .unwrap();
        assert_eq!(unused.requests.load(Ordering::Relaxed), 0);
    }

    #[tokio::test]
    async fn a_new_choice_of_source_applies_to_a_running_download() {
        let temp = Temp::new();
        let bytes = content();
        let (first, stalled) = server(bytes.clone(), u64::MAX).await;
        let (second, _) = server(bytes.clone(), u64::MAX).await;
        stalled.stalls.store(true, Ordering::Relaxed);
        let job = job(&bytes, &[&first, &second]);
        let (sender, preferred) = watch::channel("source0".to_owned());
        let patience = Patience {
            stall: Duration::from_secs(60),
            ..PATIENCE
        };
        let (target, cancel) = (temp.path("model.gguf"), CancellationToken::new());
        let partial = Partial::new(&temp.0, &job.sha256);
        let progress = Progress::default();
        let running = download(
            job, partial, &target, preferred, progress, patience, &cancel,
        );
        let choose = async {
            tokio::time::sleep(Duration::from_millis(100)).await;
            sender.send("source1".into()).unwrap();
        };
        let (result, ()) = timeout(Duration::from_secs(20), async {
            tokio::join!(running, choose)
        })
        .await
        .unwrap();
        result.unwrap();
        assert_eq!(fs::read(target).unwrap(), bytes);
    }

    #[tokio::test]
    async fn discards_a_file_with_the_wrong_checksum() {
        let temp = Temp::new();
        let bytes = content();
        let (url, _) = server(bytes.clone(), u64::MAX).await;
        let mut job = job(&bytes, &[&url]);
        job.sha256 = "0".repeat(64);
        assert_eq!(
            code(run(&temp, &job, "", &CancellationToken::new()).await),
            ProblemCode::HashMismatch
        );
        assert_eq!(fs::read_dir(&temp.0).unwrap().count(), 0);
    }

    #[tokio::test]
    async fn never_replaces_an_existing_file() {
        let temp = Temp::new();
        let bytes = content();
        let (url, _) = server(bytes.clone(), u64::MAX).await;
        temp.write("model.gguf", "mine");
        let result = run(&temp, &job(&bytes, &[&url]), "", &CancellationToken::new()).await;
        assert_eq!(code(result), ProblemCode::ModelFileExists);
        assert_eq!(fs::read(temp.path("model.gguf")).unwrap(), b"mine");
    }

    #[tokio::test]
    async fn gives_up_on_sources_that_stall_or_changed() {
        let temp = Temp::new();
        let bytes = content();
        let (url, server) = server(bytes.clone(), u64::MAX).await;
        let cancel = CancellationToken::new();
        server.stalls.store(true, Ordering::Relaxed);
        assert_eq!(
            code(run(&temp, &job(&bytes, &[&url]), "", &cancel).await),
            ProblemCode::Network
        );
        server.stalls.store(false, Ordering::Relaxed);
        server.ignores_ranges.store(true, Ordering::Relaxed);
        assert_eq!(
            code(run(&temp, &job(&bytes, &[&url]), "", &cancel).await),
            ProblemCode::Network
        );
        server.ignores_ranges.store(false, Ordering::Relaxed);
        let longer = [bytes.as_slice(), &[1; 40]].concat();
        assert_eq!(
            code(run(&temp, &job(&longer, &[&url]), "", &cancel).await),
            ProblemCode::SourceChanged
        );
    }

    #[tokio::test]
    async fn accepts_ranges_sent_with_status_200() {
        let temp = Temp::new();
        let bytes = content();
        let (url, server) = server(bytes.clone(), u64::MAX).await;
        server.plain_status.store(true, Ordering::Relaxed);
        let cancel = CancellationToken::new();
        run(&temp, &job(&bytes, &[&url]), "", &cancel)
            .await
            .unwrap();
        assert!(!Partial::new(&temp.0, &job(&bytes, &[&url]).sha256).exists());
    }

    #[tokio::test]
    async fn cancelling_keeps_the_partial_file() {
        let temp = Temp::new();
        let bytes = content();
        let (url, server) = server(bytes.clone(), SEGMENT).await;
        let job = job(&bytes, &[&url]);
        let cancel = CancellationToken::new();
        let _ = run(&temp, &job, "", &cancel).await;
        server.stalls.store(true, Ordering::Relaxed);
        cancel.cancel();
        assert_eq!(
            code(run(&temp, &job, "", &cancel).await),
            ProblemCode::Cancelled
        );
        let partial = Partial::new(&temp.0, &job.sha256);
        assert_eq!(partial.downloaded(job.size, &job.sha256), SEGMENT);
    }
}
