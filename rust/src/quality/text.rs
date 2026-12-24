//! Text as it is compared: without punctuation, case or ways of writing a
//! number.

use serde_json::{Map, Value};
use unicode_normalization::UnicodeNormalization;

/// Words of the script and how they are read, longest first.
#[derive(Debug, Default)]
pub struct Aliases(Vec<(String, String)>);

impl Aliases {
    pub fn new(readings: &Map<String, Value>) -> Self {
        let mut list: Vec<_> = readings
            .iter()
            .filter_map(|(word, reading)| Some((fold(word), fold(reading.as_str()?))))
            .filter(|(word, _)| !word.is_empty())
            .collect();
        list.sort_by_key(|(word, _)| std::cmp::Reverse(word.len()));
        Self(list)
    }
}

fn fold(text: &str) -> String {
    text.nfkc()
        .flat_map(char::to_lowercase)
        .fold(String::new(), |mut folded, c| {
            match c {
                'ß' => folded.push_str("ss"),
                'ς' => folded.push('σ'),
                _ => folded.push(c),
            }
            folded
        })
}

/// The letters and digits of `text`, with every number in digits.
pub fn normalized(text: &str, aliases: &Aliases) -> Vec<char> {
    let mut text = fold(text);
    for (word, reading) in &aliases.0 {
        text = text.replace(word, reading);
    }
    let text = text.replace("赫兹", "hz").replace("赫茲", "hz");
    let chars: Vec<char> = text.chars().collect();
    let mut output = Vec::with_capacity(chars.len());
    let mut i = 0;
    while i < chars.len() {
        let run = chars[i..]
            .iter()
            .take_while(|&&c| digit(c).is_some() || unit(c).is_some())
            .count();
        if run > 0 {
            output.extend(number(&chars[i..i + run]));
            i += run;
            continue;
        }
        let c = chars[i];
        let decimal = c == '.'
            && i > 0
            && chars[i - 1].is_numeric()
            && chars.get(i + 1).is_some_and(|next| next.is_numeric());
        if decimal {
            output.push('点');
        } else if c.is_alphanumeric() {
            output.push(c);
        }
        i += 1;
    }
    output
}

fn digit(c: char) -> Option<u128> {
    if c == '两' {
        return Some(2);
    }
    let value = "零一二三四五六七八九".chars().position(|d| d == c);
    value.or((c == '〇').then_some(0)).map(|v| v as u128)
}

fn unit(c: char) -> Option<u128> {
    Some(match c {
        '十' => 10,
        '百' => 100,
        '千' => 1000,
        '万' => 10_000,
        '亿' => 100_000_000,
        _ => return None,
    })
}

/// A number in Chinese numerals as digits. Numerals without units are read
/// one by one.
fn number(run: &[char]) -> Vec<char> {
    if run.iter().all(|&c| digit(c).is_some()) {
        return run
            .iter()
            .filter_map(|&c| char::from_digit(digit(c)? as u32, 10))
            .collect();
    }
    let value = || {
        let (mut total, mut section, mut number) = (0u128, 0u128, 0u128);
        for &c in run {
            if let Some(value) = digit(c) {
                number = number.checked_mul(10)?.checked_add(value)?;
                continue;
            }
            let unit = unit(c)?;
            if unit < 10_000 {
                section = section.checked_add(number.max(1).checked_mul(unit)?)?;
                number = 0;
            } else {
                let count = section.checked_add(number)?.max(1);
                total = total.checked_add(count.checked_mul(unit)?)?;
                (section, number) = (0, 0);
            }
        }
        total.checked_add(section)?.checked_add(number)
    };
    // A run too long to be one number stays as it is written.
    value().map_or_else(|| run.to_vec(), |n| n.to_string().chars().collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn plain(text: &str) -> String {
        normalized(text, &Aliases::default()).into_iter().collect()
    }

    #[test]
    fn numbers_have_one_spelling() {
        assert_eq!(plain("二万四千赫兹"), "24000hz");
        assert_eq!(plain("24000 Hz"), "24000hz");
        assert_eq!(plain("二十四点五Hz"), plain("24.5赫兹"));
        assert_eq!(plain("一亿零三十"), "100000030");
        assert_eq!(plain("二〇二六年，十月"), "2026年10月");
        assert_eq!(plain("两百"), "200");
        assert_eq!(plain(&"九".repeat(60)), "9".repeat(60));
        let long = format!("{}十", "九".repeat(60));
        assert_eq!(plain(&long), long);
    }

    #[test]
    fn width_case_and_punctuation_do_not_count() {
        assert_eq!(plain("Ｈｅｌｌｏ, It's Straße."), "helloitsstrasse");
        assert_eq!(plain("「はい」、ｶﾞｷﾞ…"), "はいガギ");
    }

    #[test]
    fn aliases_give_the_reading_and_longer_words_win() {
        let readings = json!({"TTS": "提提艾斯", "TTS Studio": "配音软件"});
        let aliases = Aliases::new(readings.as_object().unwrap());
        let read = |text| normalized(text, &aliases).into_iter().collect::<String>();
        assert_eq!(read("tts"), "提提艾斯");
        assert_eq!(read("用TTS studio。"), "用配音软件");
    }
}
