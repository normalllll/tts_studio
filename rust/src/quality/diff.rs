//! What two sequences have in common, by the longest run they share and what
//! lies on either side of it (Ratcliff and Obershelp).

use std::{collections::HashMap, hash::Hash, ops::Range};

/// `a[a..a + length]` equals `b[b..b + length]`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub struct Block {
    pub a: usize,
    pub b: usize,
    pub length: usize,
}

/// A part of `a` that `b` has something else for; either may be empty.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Change {
    pub a: Range<usize>,
    pub b: Range<usize>,
}

/// The common runs in order.
pub fn blocks<T: Eq + Hash>(a: &[T], b: &[T]) -> Vec<Block> {
    let mut places: HashMap<&T, Vec<usize>> = HashMap::new();
    for (j, item) in b.iter().enumerate() {
        places.entry(item).or_default().push(j);
    }
    let mut found = Vec::new();
    let mut open = vec![(0..a.len(), 0..b.len())];
    while let Some((in_a, in_b)) = open.pop() {
        let mut best = Block {
            a: in_a.start,
            b: in_b.start,
            length: 0,
        };
        // Length of the common run that ends at each place in `b`.
        let mut runs: HashMap<usize, usize> = HashMap::new();
        for i in in_a.clone() {
            let mut next = HashMap::new();
            for &j in places.get(&a[i]).map_or(&[][..], Vec::as_slice) {
                if !in_b.contains(&j) {
                    continue;
                }
                let length = j.checked_sub(1).and_then(|k| runs.get(&k)).unwrap_or(&0) + 1;
                next.insert(j, length);
                if length > best.length {
                    best = Block {
                        a: i + 1 - length,
                        b: j + 1 - length,
                        length,
                    };
                }
            }
            runs = next;
        }
        if best.length > 0 {
            open.push((in_a.start..best.a, in_b.start..best.b));
            open.push((
                best.a + best.length..in_a.end,
                best.b + best.length..in_b.end,
            ));
            found.push(best);
        }
    }
    found.sort();
    found.dedup_by(|next, last| {
        let joins = last.a + last.length == next.a && last.b + last.length == next.b;
        if joins {
            last.length += next.length;
        }
        joins
    });
    found
}

/// What has to change in `a` to get `b`.
pub fn changes<T: Eq + Hash>(a: &[T], b: &[T]) -> Vec<Change> {
    let (mut i, mut j) = (0, 0);
    let end = Block {
        a: a.len(),
        b: b.len(),
        length: 0,
    };
    let mut list = Vec::new();
    for block in blocks(a, b).into_iter().chain([end]) {
        if i < block.a || j < block.b {
            list.push(Change {
                a: i..block.a,
                b: j..block.b,
            });
        }
        (i, j) = (block.a + block.length, block.b + block.length);
    }
    list
}

/// How alike the two are, from 0 to 1.
pub fn ratio<T: Eq + Hash>(a: &[T], b: &[T]) -> f64 {
    if a.is_empty() && b.is_empty() {
        return 1.0;
    }
    let common: usize = blocks(a, b).iter().map(|block| block.length).sum();
    2.0 * common as f64 / (a.len() + b.len()) as f64
}

#[cfg(test)]
mod tests {
    use super::*;

    fn chars(text: &str) -> Vec<char> {
        text.chars().collect()
    }

    #[test]
    fn finds_what_changed() {
        let change = |a: &str, b: &str| {
            let (a, b) = (chars(a), chars(b));
            changes(&a, &b)
                .iter()
                .map(|c| {
                    let text = |s: &[char]| s.iter().collect::<String>();
                    (text(&a[c.a.clone()]), text(&b[c.b.clone()]))
                })
                .collect::<Vec<_>>()
        };
        assert_eq!(change("今天下雨了", "今天雨了"), [("下".into(), "".into())]);
        assert_eq!(change("你好吗", "你好好吗"), [("".into(), "好".into())]);
        assert_eq!(change("abcd", "xbcy").len(), 2);
        assert!(change("same", "same").is_empty());
    }

    #[test]
    fn measures_likeness() {
        assert_eq!(ratio(&chars("abcd"), &chars("bcde")), 0.75);
        assert_eq!(ratio(&chars(""), &chars("")), 1.0);
        assert_eq!(ratio(&chars("ab"), &chars("cd")), 0.0);
    }
}
