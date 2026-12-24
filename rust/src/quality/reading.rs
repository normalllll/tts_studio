//! Whether two spellings are read the same, so that a recognizer writing one
//! homophone for another is no misreading.

use std::{collections::HashMap, collections::HashSet, sync::LazyLock};

/// The language whose readings apply.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Reading {
    Chinese,
    Japanese,
    /// Spelled as it is read.
    None,
}

impl Reading {
    /// The language of a line, from what it is said to be in, or else from
    /// the kana in it.
    pub fn of(language: Option<&str>, text: &[char]) -> Self {
        let language = language.unwrap_or_default().to_lowercase();
        if ["ja", "jp", "japanese"].contains(&language.as_str()) {
            Self::Japanese
        } else if ["zh", "cn", "chinese", "zh-cn", "zh-tw"].contains(&language.as_str()) {
            Self::Chinese
        } else if text.iter().any(|&c| is_kana(c)) {
            Self::Japanese
        } else if text.iter().any(|c| table().contains_key(c)) {
            Self::Chinese
        } else {
            Self::None
        }
    }
}

struct Entry {
    /// Pinyin without tones.
    chinese: &'static str,
    /// Hiragana, with a dot before the ending that is written in kana.
    japanese: &'static str,
}

/// One line per character: the character, its pinyin, and after a tab its
/// kana. Made by `readings.py`.
fn table() -> &'static HashMap<char, Entry> {
    static TABLE: LazyLock<HashMap<char, Entry>> = LazyLock::new(|| {
        include_str!("readings.txt")
            .lines()
            .filter_map(|line| {
                let c = line.chars().next()?;
                let (chinese, japanese) = line[c.len_utf8()..]
                    .split_once('\t')
                    .unwrap_or((&line[c.len_utf8()..], ""));
                Some((c, Entry { chinese, japanese }))
            })
            .collect()
    });
    &TABLE
}

/// Longer passages differ in more than the choice of a character.
const LONGEST: usize = 16;

/// Whether `a` can be read like `b`.
pub fn same(a: &[char], b: &[char], reading: Reading) -> bool {
    if a.is_empty() || b.is_empty() || a.len().max(b.len()) > LONGEST {
        return false;
    }
    match reading {
        Reading::None => false,
        Reading::Chinese => a.len() == b.len() && a.iter().zip(b).all(|(&a, &b)| sound(a, b)),
        Reading::Japanese => kana_meet(a, b),
    }
}

fn sound(a: char, b: char) -> bool {
    a == b
        || table().get(&a).zip(table().get(&b)).is_some_and(|(a, b)| {
            a.chinese
                .split_whitespace()
                .any(|sound| b.chinese.split_whitespace().any(|other| other == sound))
        })
}

fn is_kana(c: char) -> bool {
    matches!(c, 'ぁ'..='ゖ' | 'ァ'..='ヺ')
}

fn hiragana(c: char) -> char {
    match c {
        'ァ'..='ヶ' => char::from_u32(c as u32 - 0x60).unwrap_or(c),
        _ => c,
    }
}

/// The kana a character stands for in some word.
fn kana(c: char, first: bool) -> Vec<Vec<char>> {
    let Some(entry) = table().get(&c).filter(|entry| !entry.japanese.is_empty()) else {
        return vec![vec![hiragana(c)]];
    };
    let mut list = Vec::new();
    for reading in entry.japanese.split_whitespace() {
        // The ending is written in kana, or left to the character: 受け付け
        // and 受付.
        let stem = reading.split('.').next().unwrap_or(reading);
        for part in [stem.to_owned(), reading.replace('.', "")] {
            let part: Vec<char> = part.chars().collect();
            // 学校: がく before こう is がっ.
            if let [start @ .., 'く' | 'つ' | 'ち' | 'き'] = part.as_slice() {
                if !start.is_empty() {
                    list.push([start, &['っ']].concat());
                }
            }
            // 手紙: かみ after て is がみ.
            if let Some(voiced) = voiced(part[0]).filter(|_| !first) {
                for start in voiced {
                    list.push([&[start], &part[1..]].concat());
                }
            }
            list.push(part);
        }
    }
    list.sort();
    list.dedup();
    list
}

fn voiced(c: char) -> Option<Vec<char>> {
    const PLAIN: &str = "かきくけこさしすせそたちつてと";
    const VOICED: &str = "がぎぐげござじずぜぞだぢづでど";
    const BREATH: &str = "はひふへほ";
    if let Some(at) = PLAIN.chars().position(|plain| plain == c) {
        return VOICED.chars().nth(at).map(|voiced| vec![voiced]);
    }
    let at = BREATH.chars().position(|breath| breath == c)?;
    Some(vec![
        "ばびぶべぼ".chars().nth(at)?,
        "ぱぴぷぺぽ".chars().nth(at)?,
    ])
}

/// Whether some reading of `a` is one of `b`: both are read on from where the
/// other is ahead until both end together.
fn kana_meet(a: &[char], b: &[char]) -> bool {
    type Ahead = Vec<char>;
    // Characters read of each, and the kana one of them is ahead by.
    let mut open: Vec<(usize, usize, bool, Ahead)> = vec![(0, 0, false, Vec::new())];
    let mut seen = HashSet::new();
    while let Some(state) = open.pop() {
        if !seen.insert(state.clone()) {
            continue;
        }
        let (i, j, b_ahead, ahead) = state;
        if ahead.is_empty() && i == a.len() && j == b.len() {
            return true;
        }
        let a_reads = b_ahead || (ahead.is_empty() && i < a.len());
        let (text, at) = if a_reads { (a, i) } else { (b, j) };
        let Some(&c) = text.get(at) else { continue };
        for reading in kana(c, at == 0) {
            let common = reading.len().min(ahead.len());
            if reading[..common] != ahead[..common] {
                continue;
            }
            let (i, j) = if a_reads { (i + 1, j) } else { (i, j + 1) };
            open.push(if reading.len() > ahead.len() {
                (i, j, !a_reads, reading[common..].to_vec())
            } else {
                (i, j, b_ahead, ahead[common..].to_vec())
            });
        }
    }
    false
}

#[cfg(test)]
mod tests {
    use super::*;

    fn alike(a: &str, b: &str, reading: Reading) -> bool {
        let chars = |text: &str| text.chars().collect::<Vec<_>>();
        same(&chars(a), &chars(b), reading)
    }

    #[test]
    fn chinese_homophones() {
        for (a, b) in [("她", "他"), ("的", "得"), ("記錄", "记录"), ("行", "航")] {
            assert!(alike(a, b, Reading::Chinese), "{a} {b}");
        }
        for (a, b) in [("空", "天"), ("空气", "天气"), ("四", "是的"), ("前", "后")] {
            assert!(!alike(a, b, Reading::Chinese), "{a} {b}");
        }
    }

    #[test]
    fn japanese_spellings_of_one_reading() {
        for (a, b) in [
            ("町", "街"),
            ("子供", "こども"),
            ("学校", "がっこう"),
            ("手紙", "てがみ"),
            ("食べ物", "たべもの"),
            ("キレイ", "きれい"),
            ("行って", "いって"),
        ] {
            assert!(alike(a, b, Reading::Japanese), "{a} {b}");
        }
        for (a, b) in [
            ("空気", "天気"),
            ("明日", "昨日"),
            ("犬", "ねこ"),
            ("右", "左"),
        ] {
            assert!(!alike(a, b, Reading::Japanese), "{a} {b}");
        }
    }

    #[test]
    fn the_language_is_found_from_the_text() {
        let of = |language, text: &str| Reading::of(language, &text.chars().collect::<Vec<_>>());
        assert_eq!(of(Some("japanese"), "会議室"), Reading::Japanese);
        assert_eq!(of(Some("auto"), "会議です"), Reading::Japanese);
        assert_eq!(of(None, "开会"), Reading::Chinese);
        assert_eq!(of(None, "meeting"), Reading::None);
    }
}
