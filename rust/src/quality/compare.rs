//! What a recording says against its script: words left out, repeated, added
//! or read as others.

use super::{
    diff::{blocks, changes, ratio, Change},
    reading::{same, Reading},
    rounded,
    text::{normalized, Aliases},
    Finding,
};
use std::collections::HashSet;

/// A word found in a recording, in seconds.
#[derive(Debug, Clone, PartialEq, serde::Deserialize)]
pub struct Word {
    pub word: String,
    pub start: f64,
    pub end: f64,
}

/// When each character is spoken, where that is known.
pub type Clock = Vec<Option<(f64, f64)>>;

/// The time of every normalized character of `text`, from the words an
/// alignment found in it.
pub fn clock(text: &str, words: &[Word], seconds: f64, aliases: &Aliases) -> Clock {
    let text = normalized(text, aliases);
    let (mut raw, mut spans) = (Vec::new(), Vec::new());
    for Word { word, start, end } in words {
        if !(0.0 <= *start && start < end && *end <= seconds + 0.12) {
            continue;
        }
        let word = normalized(word, aliases);
        let step = (end - start) / word.len().max(1) as f64;
        for i in 0..word.len() {
            spans.push((start + step * i as f64, start + step * (i + 1) as f64));
        }
        raw.extend(word);
    }
    let mut clock = vec![None; text.len()];
    // Normalization across a word boundary can change the length, like 二万.
    for block in blocks(&raw, &text) {
        for i in 0..block.length {
            clock[block.b + i] = Some(spans[block.a + i]);
        }
    }
    clock
}

/// Runs of changes that only spell the same reading differently are left
/// out. A few characters that happen to agree may lie between them.
pub(super) fn heard_changes(expected: &[char], heard: &[char], reading: Reading) -> Vec<Change> {
    const BETWEEN: usize = 2;
    const JOINED: usize = 4;
    let list = changes(expected, heard);
    let mut kept = Vec::new();
    let mut i = 0;
    while i < list.len() {
        let near = (i + 1..list.len().min(i + JOINED))
            .take_while(|&j| list[j].a.start - list[j - 1].a.end <= BETWEEN)
            .last()
            .unwrap_or(i);
        let alike = (i..=near).rev().find(|&j| {
            same(
                &expected[list[i].a.start..list[j].a.end],
                &heard[list[i].b.start..list[j].b.end],
                reading,
            )
        });
        if let Some(j) = alike {
            i = j + 1;
        } else {
            kept.push(list[i].clone());
            i += 1;
        }
    }
    kept
}

/// The characters of the normalized `text` that follow a space in it. Empty
/// when normalization reaches across spaces.
fn after_spaces(text: &str, length: usize, aliases: &Aliases) -> HashSet<usize> {
    let mut places = HashSet::new();
    let mut place = 0;
    for word in text.split_whitespace() {
        places.insert(place);
        place += normalized(word, aliases).len();
    }
    if place == length {
        places
    } else {
        HashSet::new()
    }
}

/// The findings, each with the line of text older reports hold.
pub fn compare(
    script: &str,
    transcript: &str,
    seconds: f64,
    aliases: &Aliases,
    clock: &Clock,
    language: Option<&str>,
) -> Vec<(String, Finding)> {
    let expected = normalized(script, aliases);
    let heard = normalized(transcript, aliases);
    let reading = Reading::of(language, &[expected.as_slice(), &heard].concat());
    let script_gaps = after_spaces(script, expected.len(), aliases);
    let heard_gaps = after_spaces(transcript, heard.len(), aliases);
    let at = |i: usize| clock.get(i).copied().flatten();
    let estimated = |i: usize| seconds * i as f64 / heard.len().max(1) as f64;
    heard_changes(&expected, &heard, reading)
        .into_iter()
        .map(|change| {
            let (missing, extra) = (&expected[change.a.clone()], &heard[change.b.clone()]);
            let (from, to) = (change.b.start, change.b.end);
            let start = at(from)
                .map(|span| span.0)
                .or_else(|| at(from.checked_sub(1)?).map(|span| span.1))
                .unwrap_or_else(|| estimated(from));
            let end = if extra.is_empty() {
                start
            } else {
                at(to - 1).map_or_else(|| estimated(to), |span| span.1)
            };
            let kind = if extra.is_empty() {
                "omission"
            } else if !missing.is_empty() {
                "substitution"
            } else if heard[..from].ends_with(extra) || heard[to..].starts_with(extra) {
                "repeat"
            } else {
                "extra"
            };
            let side = |text: &[char], from: usize, gaps: &HashSet<usize>| {
                if text.is_empty() {
                    return "∅".to_owned();
                }
                let mut words = String::new();
                for (i, &c) in text.iter().enumerate() {
                    if i > 0 && gaps.contains(&(from + i)) {
                        words.push(' ');
                    }
                    words.push(c);
                }
                words
            };
            let detail = format!(
                "{} → {}",
                side(missing, change.a.start, &script_gaps),
                side(extra, change.b.start, &heard_gaps)
            );
            let start = start.min(seconds);
            let mut finding = Finding::at(kind, start, end.clamp(start, seconds));
            finding.detail = Some(detail.clone());
            (format!("≈{start:.2}s {detail}"), finding)
        })
        .collect()
}

/// How much of the script was heard as written or in another spelling.
pub fn likeness(
    script: &str,
    transcript: &str,
    aliases: &Aliases,
    language: Option<&str>,
) -> Option<f64> {
    let expected = normalized(script, aliases);
    let heard = normalized(transcript, aliases);
    let reading = Reading::of(language, &[expected.as_slice(), &heard].concat());
    if expected.is_empty() {
        return None;
    }
    // Spelled the way the script is where both are read the same.
    let mut spelled = Vec::new();
    let mut place = 0;
    for change in heard_changes(&expected, &heard, reading) {
        spelled.extend(&expected[place..change.a.start]);
        spelled.extend(&heard[change.b]);
        place = change.a.end;
    }
    spelled.extend(&expected[place..]);
    Some(rounded(ratio(&expected, &spelled), 6))
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn word(word: &str, start: f64, end: f64) -> Word {
        Word {
            word: word.into(),
            start,
            end,
        }
    }

    fn issues(script: &str, heard: &str, clock: &Clock) -> Vec<String> {
        compare(script, heard, 2.0, &Aliases::default(), clock, None)
            .into_iter()
            .map(|(issue, _)| issue)
            .collect()
    }

    #[test]
    fn differences_have_the_time_they_are_heard_at() {
        let heard = "你好。再见。";
        let words = [word("你好。", 0.0, 1.2), word("再见。", 1.4, 2.0)];
        let clock = clock(heard, &words, 2.0, &Aliases::default());
        assert_eq!(issues("你好再说", heard, &clock), ["≈1.70s 说 → 见"]);
        assert_eq!(issues("你好再见吧", heard, &clock), ["≈2.00s 吧 → ∅"]);
        assert!(issues("二万四千赫兹", "24000Hz", &vec![]).is_empty());
    }

    #[test]
    fn differences_are_told_apart() {
        for (expected, heard, kind) in [
            ("今天下雨了", "今天雨了", "omission"),
            ("你好吗", "你好好吗", "repeat"),
            ("你好吗", "你很好吗", "extra"),
            ("你好吗", "他好吗", "substitution"),
        ] {
            let aliases = Aliases::default();
            let found = compare(expected, heard, 3.0, &aliases, &vec![], None);
            assert_eq!(found.len(), 1);
            let finding = &found[0].1;
            assert_eq!(finding.kind, kind);
            let (start, end) = (finding.start.unwrap(), finding.end.unwrap());
            assert!(0.0 <= start && start <= end && end <= 3.0);
        }
    }

    #[test]
    fn words_keep_the_spaces_between_them() {
        assert_eq!(
            issues("We finally saw the sunrise.", "We finally", &vec![]),
            ["≈2.00s saw the sunrise → ∅"]
        );
    }

    #[test]
    fn spellings_of_one_reading_are_no_difference() {
        assert!(issues("她在这里", "他在这里", &vec![]).is_empty());
        assert!(issues("子どもの手紙です", "こどものてがみです", &vec![]).is_empty());
        assert_eq!(issues("她在这里", "我在这里", &vec![]).len(), 1);
        let aliases = Aliases::new(json!({"TTS": "提提艾斯"}).as_object().unwrap());
        assert!(compare("TTS", "提提爱斯", 2.0, &aliases, &vec![], None).is_empty());
    }

    #[test]
    fn likeness_ignores_spelling() {
        let like = |a, b| likeness(a, b, &Aliases::default(), None);
        assert_eq!(like("她在这里", "他在这里"), Some(1.0));
        assert_eq!(
            like("今天天气很好", "昨天出了太阳").map(|r| r < 0.9),
            Some(true)
        );
        assert_eq!(like("", "你好"), None);
    }
}
