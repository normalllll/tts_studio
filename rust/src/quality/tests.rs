use super::*;
use crate::files::testing::Temp;
use std::f64::consts::TAU;

/// A tone of `seconds` at `pitch` Hz.
fn recording(temp: &Temp, name: &str, pitch: f64, seconds: f64) -> String {
    let path = temp.path(name);
    let spec = hound::WavSpec {
        channels: 1,
        sample_rate: 24_000,
        bits_per_sample: 16,
        sample_format: hound::SampleFormat::Int,
    };
    let mut writer = hound::WavWriter::create(&path, spec).unwrap();
    for i in 0..(seconds * 24_000.0) as usize {
        let sample = (TAU * pitch * i as f64 / 24_000.0).sin() * 5000.0;
        writer.write_sample(sample as i16).unwrap();
    }
    writer.finalize().unwrap();
    path.display().to_string()
}

fn row(value: Value) -> Row {
    let Value::Object(fields) = value else {
        panic!("not a row")
    };
    Row::new(fields)
}

fn measured(mut row: Row) -> Row {
    let path = PathBuf::from(row.field("path"));
    let samples = crate::speech::read_mono(&path, metrics::RATE).unwrap();
    row.measures = metrics::measure(&samples);
    row
}

fn word(word: &str, start: f64, end: f64) -> Word {
    Word {
        word: word.into(),
        start,
        end,
    }
}

#[test]
fn without_speech_only_the_sound_is_reported() {
    let temp = Temp::new();
    let path = recording(&temp, "a.wav", 200.0, 1.0);
    let rows = vec![
        measured(row(json!({"path": path, "text": "第一句", "number": 1}))),
        measured(row(json!({"path": path, "text": "第一句", "number": 2}))),
    ];
    let rows = conclude(rows, Vec::new(), &Aliases::default()).unwrap();
    assert_eq!(rows[0]["checks"], json!(["sound"]));
    assert_eq!(rows[0]["speed"], json!(3.0));
    assert!(rows[0].get("heard").is_none() && rows[0].get("alignment").is_none());
    let issues = rows[1]["issues"].as_array().unwrap();
    assert!(issues.contains(&json!("duplicate")));
    let finding = rows[1]["findings"].as_array().unwrap().last().unwrap();
    assert_eq!(finding, &json!({"kind": "duplicate", "note": false}));
}

#[test]
fn a_report_says_what_was_checked() {
    let temp = Temp::new();
    let path = recording(&temp, "a.wav", 200.0, 2.0);
    let captions = ["你好。", "再见。"];
    let rows = ["你好。再见。", "", "你好。再见。"].map(|text| {
        measured(row(
            json!({"path": path, "text": text, "captions": captions}),
        ))
    });
    let words = vec![word("你好", 0.0, 0.9), word("再见", 1.1, 1.9)];
    let speech = vec![
        Speech {
            heard: Some("你好。再见。".into()),
            script_words: words.clone(),
            heard_words: words,
            ..Default::default()
        },
        Speech {
            heard: Some("你好。".into()),
            ..Default::default()
        },
        Speech {
            problem: Some(Problem::new(ProblemCode::AudioUnreadable, "")),
            ..Default::default()
        },
    ];
    let rows = conclude(rows.into(), speech, &Aliases::default()).unwrap();
    assert_eq!(rows[0]["checks"], json!(["sound", "words", "captions"]));
    assert_eq!(rows[0]["alignment"]["cuts"], json!([1.0]));
    assert_eq!(rows[0]["alignment"]["captions"], json!(captions));
    // What is heard stands in for a script that is missing.
    assert_eq!(rows[1]["checks"], json!(["sound", "words"]));
    assert_eq!(rows[1]["text"], "你好。");
    assert_eq!(rows[2]["checks"], json!(["sound"]));
    assert!(rows[0].get("unread").is_none());
    assert_eq!(rows[2]["unread"], "failed");
}

#[test]
fn a_recording_too_long_for_the_models_is_not_reported_as_checked() {
    let temp = Temp::new();
    let path = recording(&temp, "a.wav", 200.0, 116.0);
    let rows = vec![measured(row(json!({"path": path, "text": "你好。"})))];
    let rows = conclude(rows, vec![Speech::default()], &Aliases::default()).unwrap();
    assert_eq!(rows[0]["checks"], json!(["sound"]));
    assert_eq!(rows[0]["unread"], "long");
}

/// Compares the checks with recordings whose defects are known and with the
/// results of the earlier Python worker. `TTS_STUDIO_QUALITY_SAMPLES` is a
/// folder with
///
/// - `corpus.json`: the recordings, their scripts, defects and pauses;
/// - `r-py.json`: what the Python worker found, by recording;
/// - `f-q17.json`: recognized text and its alignment;
/// - `r-al.json`: the alignment of the scripts.
///
/// `TTS_STUDIO_QUALITY_REPORT` receives every difference as JSON.
#[test]
#[ignore = "needs the annotated recordings"]
fn agrees_with_annotated_recordings() {
    let folder = PathBuf::from(std::env::var("TTS_STUDIO_QUALITY_SAMPLES").unwrap());
    let load = |name: &str| -> Value {
        serde_json::from_slice(&std::fs::read(folder.join(name)).unwrap()).unwrap()
    };
    let corpus = load("corpus.json");
    let corpus = corpus.as_array().unwrap();
    let [earlier, recognized, aligned] = ["r-py.json", "f-q17.json", "r-al.json"].map(load);
    let aliases = Aliases::default();
    let plain = |text: &str| normalized(text, &aliases);
    let words = |value: &Value| -> Vec<Word> {
        serde_json::from_value(value["words"].clone()).unwrap_or_default()
    };

    let mut rows: Vec<Row> = corpus
        .iter()
        .enumerate()
        .map(|(i, sample)| {
            row(json!({
                "path": sample["path"], "text": sample["text"], "captions": sample["captions"],
                "role": sample["voice"], "language": sample["lang"], "number": i * 2,
            }))
        })
        .collect();
    std::thread::scope(|scope| {
        for part in rows.chunks_mut(corpus.len().div_ceil(4)) {
            scope.spawn(move || {
                for row in part {
                    *row = measured(std::mem::take(row));
                }
            });
        }
    });
    let speech = corpus
        .iter()
        .map(|sample| {
            let id = sample["id"].as_str().unwrap();
            let heard = &recognized["rows"][id];
            Speech {
                heard: heard["text"].as_str().map(str::to_owned),
                language: heard["language"].as_str().map(str::to_owned),
                heard_words: words(heard),
                script_words: words(&aligned["rows"][id]),
                problem: None,
            }
        })
        .collect();
    let results = conclude(rows, speech, &aliases).unwrap();

    let mut differences = Vec::new();
    let mut causes = std::collections::BTreeMap::<&str, usize>::new();
    let mut score = std::collections::BTreeMap::<(String, &str), (usize, usize)>::new();
    let mut count = |lang: &str, what: &'static str, hit: bool| {
        let entry = score.entry((lang.to_owned(), what)).or_default();
        entry.0 += usize::from(hit);
        entry.1 += 1;
    };
    let mut errors = std::collections::BTreeMap::<String, (usize, usize)>::new();
    let (mut worst_level, mut worst_pitch) = (0f64, 0f64);
    for (sample, result) in corpus.iter().zip(&results) {
        let text = |value: &Value| value.as_str().unwrap_or_default().to_owned();
        let (id, kind, lang) = (
            text(&sample["id"]),
            text(&sample["kind"]),
            text(&sample["lang"]),
        );
        let old = &earlier["rows"][&id];
        let number = |value: &Value| value.as_f64().unwrap();

        // What does not depend on the recognizer agrees.
        let length = number(&result["seconds"]) - number(&old["seconds"]);
        assert!(length.abs() < 1e-9, "{id}");
        let level = (number(&result["db"]) - number(&old["db"])).abs();
        worst_level = worst_level.max(level);
        assert!(level <= 0.1, "{id}: {level} dB");
        let (f0, before) = (number(&result["f0"]), number(&old["f0"]));
        let pitch = if before == 0.0 {
            f0
        } else {
            (f0 / before - 1.0).abs()
        };
        worst_pitch = worst_pitch.max(pitch);
        assert!(pitch <= 0.02, "{id}: {f0} Hz, was {before} Hz");
        let of_sound = |row: &Value| -> Vec<Value> {
            row["findings"]
                .as_array()
                .unwrap()
                .iter()
                .filter(|finding| !WORDS.contains(&finding["kind"].as_str().unwrap()))
                .cloned()
                .collect()
        };
        let (sound, before) = (of_sound(result), of_sound(old));
        if sound != before {
            // Medians of a group round to one decimal.
            *causes.entry("a property of the sound").or_default() += 1;
            differences.push(json!({"id": id, "cause": "sound", "is": sound, "was": before}));
        }

        // Without readings, the same text gives the findings it gave before.
        let expected = plain(&text(&sample["text"]));
        let changed = |heard: &str, reading| -> Vec<String> {
            let heard = plain(heard);
            let side = |part: &[char]| {
                if part.is_empty() {
                    "∅".to_owned()
                } else {
                    part.iter().collect()
                }
            };
            compare::heard_changes(&expected, &heard, reading)
                .into_iter()
                .map(|c| format!("{} → {}", side(&expected[c.a]), side(&heard[c.b])))
                .collect()
        };
        let details = |row: &Value| -> Vec<String> {
            let findings = row["findings"].as_array().unwrap().iter();
            findings
                .filter(|finding| WORDS.contains(&finding["kind"].as_str().unwrap()))
                .map(|finding| text(&finding["detail"]))
                .collect()
        };
        let was = details(old);
        let earlier_text = text(&old["heard"]);
        assert_eq!(changed(&earlier_text, reading::Reading::None), was, "{id}");

        // Every other difference comes from the recognizer or the readings.
        let is = details(result);
        let heard = text(&result["heard"]);
        if is != was {
            let cause = if plain(&heard) == plain(&earlier_text) {
                "spelled differently, read the same"
            } else if changed(&heard, reading::Reading::None) == is {
                "recognized differently"
            } else {
                "recognized differently, and some of it read the same"
            };
            *causes.entry(cause).or_default() += 1;
            differences.push(json!({
                "id": id, "cause": cause, "is": is, "was": was,
                "heard": heard, "heard_before": earlier_text,
            }));
        }

        // Known defects are found, and nothing else.
        let language = speech::language(&lang);
        let reading = reading::Reading::of(language, &expected);
        let spoken = plain(&heard);
        let found = compare::heard_changes(&expected, &spoken, reading);
        if ["clean", "joined"].contains(&kind.as_str()) {
            count(&lang, "false alarm", !found.is_empty());
            let raw = compare::heard_changes(&expected, &spoken, reading::Reading::None);
            count(&lang, "false alarm by character", !raw.is_empty());
            let entry = errors.entry(lang.clone()).or_default();
            entry.0 += raw.iter().map(|c| c.a.len().max(c.b.len())).sum::<usize>();
            entry.1 += expected.len();
        } else if kind == "trunc" {
            let lost = number(&sample["defect"]);
            let seconds = number(&sample["seconds"]);
            let tail = (lost * expected.len() as f64 / (seconds + lost)).round() as usize + 1;
            let from = expected.len().saturating_sub(tail.max(2));
            count(&lang, "trunc", found.iter().any(|c| c.a.end >= from));
        } else {
            let defect = plain(&text(&sample["defect"]));
            let at = (0..expected.len()).find(|&i| expected[i..].starts_with(&defect));
            let hit = at.map_or(!found.is_empty(), |at| {
                let pad = if kind == "repeat" { defect.len() } else { 0 };
                found.iter().any(|c| {
                    c.a.start <= at + defect.len() + pad
                        && c.a.end + pad >= at
                        && (kind != "repeat" || !c.b.is_empty())
                })
            });
            let kind = ["omit", "repeat", "misread"]
                .into_iter()
                .find(|&k| k == kind)
                .unwrap();
            count(&lang, kind, hit);
            if !hit {
                differences.push(json!({"id": id, "cause": "missed", "heard": heard}));
            }
        }
        if kind == "joined" {
            let plan = &result["alignment"];
            for (i, gap) in sample["gaps"].as_array().unwrap().iter().enumerate() {
                let off = plan["cuts"][i]
                    .as_f64()
                    .map(|cut| (number(&gap[0]) - cut).max(cut - number(&gap[1])).max(0.0));
                let safe = plan["safe"] == true;
                count(&lang, "cut", off.is_some());
                count(
                    &lang,
                    "cut in the pause",
                    off.is_some_and(|off| off <= 0.03),
                );
                count(&lang, "cut safe", safe);
                count(
                    &lang,
                    "cut safe but wrong",
                    safe && off.is_some_and(|off| off > 0.05),
                );
            }
        }
    }

    println!(
        "level within {worst_level:.4} dB, pitch within {:.2}%",
        worst_pitch * 100.0
    );
    for ((lang, what), (hits, all)) in &score {
        let share = 100.0 * *hits as f64 / *all as f64;
        println!("{lang} {what}: {hits}/{all} = {share:.0}%");
    }
    for (lang, (wrong, all)) in &errors {
        println!(
            "{lang} character errors: {:.1}%",
            100.0 * *wrong as f64 / *all as f64
        );
    }
    println!("differences from the Python worker: {causes:?}");
    if let Some(path) = std::env::var_os("TTS_STUDIO_QUALITY_REPORT") {
        std::fs::write(path, serde_json::to_vec_pretty(&differences).unwrap()).unwrap();
    }
    let share = |lang: &str, what: &'static str| {
        let (hits, all) = score[&(lang.to_owned(), what)];
        hits as f64 / all as f64
    };
    for (lang, alarms, truncated, pauses, safe) in [
        ("zh", 0.08, 1.0, 0.95, 0.95),
        ("ja", 0.18, 0.97, 0.97, 0.93),
        ("en", 0.05, 0.91, 1.0, 0.91),
    ] {
        for defect in ["omit", "repeat", "misread"] {
            assert_eq!(share(lang, defect), 1.0, "{lang} {defect}");
        }
        assert!(share(lang, "false alarm") <= alarms, "{lang}");
        assert!(share(lang, "trunc") >= truncated, "{lang}");
        assert!(share(lang, "cut in the pause") >= pauses, "{lang}");
        assert!(share(lang, "cut safe") >= safe, "{lang}");
    }
}

/// Kinds of findings that come from comparing with the script.
const WORDS: [&str; 5] = [
    "omission",
    "repeat",
    "extra",
    "substitution",
    "consecutive ASR mismatches",
];
