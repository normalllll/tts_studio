//! Where captions that are spoken in one recording can be split.

use super::{
    compare::{Clock, Word},
    diff::blocks,
    metrics::{percentile, power, runs},
    rounded,
    text::{normalized, Aliases},
};
use serde::Serialize;

/// Sample rate of the sound the boundaries are looked for in.
pub const RATE: u32 = 16_000;
/// Samples of 10 ms.
const BIN: usize = 160;

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Cuts {
    pub cuts: Vec<f64>,
    /// Whether every boundary is certain enough to use without listening.
    pub safe: bool,
    pub method: &'static str,
    pub captions: Vec<String>,
}

/// The boundaries of `captions` in an alignment of their own text. None when
/// a caption has no words of its own there.
pub fn boundaries(captions: &[String], words: &[Word]) -> Option<Vec<f64>> {
    let mut place = 0;
    let mut rest = captions.first()?.as_str();
    let mut parts: Vec<Vec<&Word>> = vec![Vec::new(); captions.len()];
    for word in words {
        let mut text = word.word.trim();
        // A word may go on in the next caption when nothing separates them.
        while !text.is_empty() {
            if let Some(at) = rest.find(text) {
                rest = &rest[at + text.len()..];
                parts[place].push(word);
                break;
            }
            let shared = text
                .char_indices()
                .map(|(i, _)| i)
                .rfind(|&i| i > 0 && rest.ends_with(&text[..i]));
            place += 1;
            let next = captions.get(place)?;
            if let Some(i) = shared {
                parts[place - 1].push(word);
                text = &text[i..];
            }
            rest = next;
        }
    }
    parts
        .windows(2)
        .map(|pair| Some((pair[0].last()?.end + pair[1].first()?.start) / 2.0))
        .collect()
}

/// The quiet stretches, in bins. Brief low-level sounds inside an otherwise
/// quiet gap do not end it.
fn gaps(levels: &[f64], quiet: &[bool]) -> Vec<(usize, usize)> {
    let mut gaps: Vec<(usize, usize)> = Vec::new();
    for (start, end) in runs(quiet.iter().copied()) {
        if end - start < 4 {
            continue;
        }
        if let Some(last) = gaps.last_mut() {
            let between = &levels[last.1..start];
            if between.len() <= 4 && between.iter().all(|&level| level < 0.018) {
                last.1 = end;
                continue;
            }
        }
        gaps.push((start, end));
    }
    gaps
}

/// Accepts only text anchors in order that a quiet moment confirms. `script`
/// has the boundaries in an alignment of the script, `clock` the times of
/// what was heard.
pub fn find(
    samples: &[f32],
    captions: &[String],
    transcript: &str,
    aliases: &Aliases,
    clock: &Clock,
    script: Option<&[f64]>,
) -> Option<Cuts> {
    let words: Vec<_> = captions.iter().map(|c| normalized(c, aliases)).collect();
    let expected = words.concat();
    let heard = normalized(transcript, aliases);
    if captions.len() < 2 || words.iter().any(Vec::is_empty) || heard.is_empty() {
        return None;
    }
    let matching = blocks(&expected, &heard);
    let mut places = vec![None; expected.len()];
    for block in &matching {
        for i in 0..block.length {
            places[block.a + i] = Some(block.b + i);
        }
    }
    let seconds = samples.len() as f64 / f64::from(RATE);
    let levels: Vec<f64> = samples
        .as_chunks::<BIN>()
        .0
        .iter()
        .map(|bin| power(bin).sqrt())
        .collect();
    if levels.len() < 10 {
        return None;
    }
    let floor = (percentile(&levels, 95.0) * 0.065).clamp(0.001, 0.012);
    let quiet: Vec<bool> = levels.iter().map(|&level| level < floor).collect();
    let gaps = gaps(&levels, &quiet);

    let common: usize = matching.iter().map(|block| block.length).sum();
    let mut safe = 2.0 * common as f64 / (expected.len() + heard.len()) as f64 >= 0.82;
    // A missing short caption can hide inside a high global score.
    let mut start = 0;
    for word in &words {
        let found = places[start..start + word.len()].iter().flatten().count();
        safe &= found as f64 >= 0.7 * word.len() as f64;
        start += word.len();
    }

    let at = |i: usize| clock.get(i).copied().flatten();
    let mut cuts: Vec<f64> = Vec::new();
    let mut end = 0;
    for (index, word) in words[..words.len() - 1].iter().enumerate() {
        end += word.len();
        let sides = places[end - 1]
            .zip(places[end])
            .filter(|(left, right)| *right == left + 1)
            .and_then(|(left, right)| at(left).zip(at(right)));
        let anchor = sides.map(|(left, right)| (left.1 + right.0) / 2.0);
        let mut hint = match script {
            Some(points) => *points.get(index)?,
            None => anchor?,
        };
        if !(0.0 < hint && hint < seconds) {
            return None;
        }
        safe &= anchor.is_some_and(|anchor| (hint - anchor).abs() <= 0.55);
        safe &= script.is_some() || sides.is_some_and(|(left, right)| left.1 <= right.0 + 0.1);
        let nearest = gaps
            .iter()
            .filter(|(start, end)| *start > 0 && *end < levels.len())
            .filter_map(|&(start, end)| {
                let distance = (start as f64 / 100.0 - hint)
                    .max(hint - end as f64 / 100.0)
                    .max(0.0);
                let length = (end - start) as f64;
                (distance <= 0.19).then_some((distance - (length / 350.0).min(0.1), start, end))
            })
            .min_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)));
        if let Some((_, start, end)) = nearest {
            // Keep the cut off a short transient even in a merged gap.
            let middle = (start + end) / 2;
            let bin = (start + 1..end - 1)
                .filter(|&bin| quiet[bin])
                .min_by_key(|bin| bin.abs_diff(middle))?;
            hint = bin as f64 / 100.0;
            safe &= quiet[bin - 1..bin + 2].iter().all(|&quiet| quiet);
        } else {
            safe = false;
        }
        if hint <= cuts.last().unwrap_or(&0.0) + 0.08 || hint >= seconds - 0.08 {
            return None;
        }
        cuts.push(rounded(hint, 3));
    }
    Some(Cuts {
        cuts,
        safe,
        method: if script.is_some() { "script" } else { "words" },
        captions: captions.to_vec(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::quality::compare;

    const HEARD: &str = "你好。再见。";

    fn word(word: &str, start: f64, end: f64) -> Word {
        Word {
            word: word.into(),
            start,
            end,
        }
    }

    fn captions(list: &[&str]) -> Vec<String> {
        list.iter().map(|&text| text.to_owned()).collect()
    }

    /// Two seconds of sound with a pause from 1.2 to 1.4.
    fn samples() -> Vec<f32> {
        let mut samples = vec![0.1; 32_000];
        samples[19_200..22_400].fill(0.0);
        samples
    }

    fn times() -> Clock {
        let words = [word("你好。", 0.0, 1.2), word("再见。", 1.4, 2.0)];
        compare::clock(HEARD, &words, 2.0, &Aliases::default())
    }

    fn plan(
        samples: &[f32],
        parts: &[&str],
        clock: &Clock,
        script: Option<&[f64]>,
    ) -> Option<Cuts> {
        let aliases = Aliases::default();
        find(samples, &captions(parts), HEARD, &aliases, clock, script)
    }

    #[test]
    fn boundaries_snap_to_the_pause() {
        for script in [Some(&[1.18][..]), None] {
            let plan = plan(&samples(), &["你好。", "再见。"], &times(), script).unwrap();
            assert_eq!(plan.cuts, [1.3]);
            assert!(plan.safe);
        }
    }

    #[test]
    fn uncertain_matches_are_not_safe() {
        let parts = ["你好。", "再见。"];
        let safe = |plan: Option<Cuts>| plan.is_some_and(|plan| plan.safe);
        assert!(!safe(plan(&samples(), &parts, &times(), Some(&[0.25]))));
        let loud = vec![0.1; 32_000];
        assert!(!safe(plan(&loud, &parts, &times(), Some(&[1.3]))));
        let unknown = vec![None; 4];
        assert!(plan(&loud, &parts, &unknown, None).is_none());
        assert!(!safe(plan(&loud, &parts, &unknown, Some(&[1.3]))));
        let others = ["完全不同。", "不一致。"];
        assert!(!safe(plan(&samples(), &others, &times(), Some(&[1.3]))));
    }

    #[test]
    fn a_short_missing_caption_cannot_hide_in_a_long_take() {
        let clock = [vec![Some((0.0, 1.2)); 13], vec![Some((1.4, 2.0)); 12]].concat();
        let plan = find(
            &samples(),
            &captions(&["firstsentence", "no", "lastsentence"]),
            "firstsentencelastsentence",
            &Aliases::default(),
            &clock,
            Some(&[1.2, 1.4]),
        );
        assert!(!plan.is_some_and(|plan| plan.safe));
    }

    #[test]
    fn boundaries_come_from_the_words_beside_them() {
        let words = [
            word("Hello", 0.0, 0.4),
            word("there", 0.5, 0.9),
            word("How", 1.3, 1.5),
            word("are", 1.5, 1.6),
        ];
        let parts = captions(&["Hello, there. ", "How are"]);
        let found = boundaries(&parts, &words).unwrap();
        assert!((found[0] - 1.1).abs() < 1e-9);
        // The numbers of a script are spoken as one word.
        let parts = captions(&["有二", "万元。"]);
        let words = [
            word("有", 0.0, 0.2),
            word("二万", 0.2, 0.6),
            word("元", 0.6, 0.9),
        ];
        assert_eq!(boundaries(&parts, &words).unwrap().len(), 1);
        assert_eq!(boundaries(&captions(&["甲", "乙"]), &words), None);
        assert_eq!(boundaries(&captions(&["有", "…", "元"]), &words), None);
    }
}
