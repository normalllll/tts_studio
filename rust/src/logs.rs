use std::{
    collections::VecDeque,
    sync::{Mutex, OnceLock},
    time::{SystemTime, UNIX_EPOCH},
};
use tokio::sync::broadcast;

pub use crate::api::studio::{LogLevel, LogLine};

const CAPACITY: usize = 4000;

struct Journal {
    lines: VecDeque<LogLine>,
    next: u64,
    sender: broadcast::Sender<LogLine>,
}

fn journal() -> &'static Mutex<Journal> {
    static JOURNAL: OnceLock<Mutex<Journal>> = OnceLock::new();
    JOURNAL.get_or_init(|| {
        Mutex::new(Journal {
            lines: VecDeque::with_capacity(CAPACITY),
            next: 1,
            sender: broadcast::channel(1024).0,
        })
    })
}

pub fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as i64
}

pub fn push(source: &str, level: LogLevel, text: impl Into<String>) {
    let mut journal = journal().lock().unwrap();
    let line = LogLine {
        sequence: journal.next,
        time_ms: now_ms(),
        source: source.to_owned(),
        level,
        text: text.into(),
    };
    journal.next += 1;
    if journal.lines.len() == CAPACITY {
        journal.lines.pop_front();
    }
    journal.lines.push_back(line.clone());
    let _ = journal.sender.send(line);
}

pub fn info(source: &str, text: impl Into<String>) {
    push(source, LogLevel::Info, text);
}
pub fn warn(source: &str, text: impl Into<String>) {
    push(source, LogLevel::Warning, text);
}
pub fn error(source: &str, text: impl Into<String>) {
    push(source, LogLevel::Error, text);
}

pub fn recent() -> Vec<LogLine> {
    journal().lock().unwrap().lines.iter().cloned().collect()
}

pub fn subscribe() -> broadcast::Receiver<LogLine> {
    journal().lock().unwrap().sender.subscribe()
}
