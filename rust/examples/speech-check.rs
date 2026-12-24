//! Stands in for the program that recognizes and aligns speech, without any
//! model. It hears what the script says, evenly over the recording, except
//! for what `speech-check.json` beside it asks for:
//!
//! ```text
//! {"delay": 200,                       milliseconds a step takes
//!  "heard": {"script": "other text"},  what is heard instead of a script
//!  "error": "out_of_memory",           the code to fail with
//!  "fallback": "library_missing",      why the CPU is used
//!  "message": "CUDA library missing: x", what it or the failure says
//!  "exit": true}                       ends without saying why
//! ```

use serde_json::{json, Value};
use std::{path::Path, time::Duration};

fn say(event: Value) {
    println!("{event}");
}

fn seconds(path: &str) -> Option<f64> {
    let reader = hound::WavReader::open(path).ok()?;
    Some(f64::from(reader.duration()) / f64::from(reader.spec().sample_rate))
}

/// Characters in East Asian scripts are words of their own.
fn words(text: &str, seconds: f64) -> Vec<Value> {
    let mut words = vec![String::new()];
    for c in text.chars() {
        if !c.is_alphanumeric() {
            words.push(String::new());
        } else if c.is_ascii() {
            words.last_mut().unwrap().push(c);
        } else {
            words.extend([c.to_string(), String::new()]);
        }
    }
    words.retain(|word| !word.is_empty());
    let step = seconds / words.len().max(1) as f64;
    let timed = words.iter().enumerate().map(|(i, word)| {
        let start = i as f64 * step;
        json!({"word": word, "start": start, "end": start + step})
    });
    timed.collect()
}

fn main() {
    let request = std::env::args().nth(2).expect("--request FILE");
    let request: Value = serde_json::from_slice(&std::fs::read(request).unwrap()).unwrap();
    let script = std::env::current_exe()
        .unwrap()
        .with_file_name("speech-check.json");
    let script: Value =
        std::fs::read(script).map_or(json!({}), |text| serde_json::from_slice(&text).unwrap());
    let message = script["message"].as_str().unwrap_or("as asked");
    let step = || {
        std::thread::sleep(Duration::from_millis(script["delay"].as_u64().unwrap_or(0)));
    };
    if script["exit"] == true {
        std::process::exit(3);
    }
    let mut start = json!({"event": "start", "protocol": 1, "device": "cuda:0"});
    if request["device"] == "cpu" {
        start["device"] = json!("cpu");
    } else if let Some(code) = script["fallback"].as_str() {
        start["device"] = json!("cpu");
        start["fallback"] = json!({"code": code, "message": message});
    }
    say(start);
    let refused = script["error"].as_str().filter(|code| {
        // Without a graphics card there is nothing to run out of.
        *code != "out_of_memory" || request["device"] != "cpu"
    });
    let missing = ["asr_model", "align_model"]
        .into_iter()
        .find(|key| !Path::new(request[key].as_str().unwrap()).is_file());
    if let Some(code) = refused.or(missing.map(|_| "model_missing")) {
        step();
        say(json!({"event": "error", "code": code, "message": message}));
        std::process::exit(1);
    }
    let items = request["items"].as_array().unwrap();
    let mut heard = Vec::new();
    say(json!({"event": "stage", "stage": "recognize", "total": items.len()}));
    for item in items {
        step();
        let text = item["text"].as_str().unwrap();
        if let Some(seconds) = seconds(item["path"].as_str().unwrap()) {
            let said = script["heard"][text].as_str().unwrap_or(text);
            say(
                json!({"event": "recognized", "id": item["id"], "text": said,
                "language": item["language"]}),
            );
            heard.push((item, text, said, seconds));
        } else {
            say(
                json!({"event": "item_error", "id": item["id"], "stage": "recognize",
                "code": "audio_invalid", "message": "not a recording"}),
            );
        }
    }
    say(json!({"event": "stage", "stage": "align", "total": heard.len()}));
    for (item, text, said, seconds) in heard {
        step();
        for (source, text) in [("text", text), ("heard", said)] {
            say(
                json!({"event": "aligned", "id": item["id"], "source": source,
                "words": words(text, seconds)}),
            );
        }
    }
    say(json!({"event": "done"}));
}
