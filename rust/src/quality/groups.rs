//! What only shows beside other recordings: a take that stands out among
//! those of its role, and a run of takes that gets faster or less intelligible.

use super::{metrics::median, Finding, Row};
use std::collections::HashMap;

/// Compares only actual neighbours that continue each other. A new scene, a
/// gap or a different version starts anew.
pub fn continuity(rows: &mut [Row]) {
    let mut start = 0;
    let mut misheard = 0;
    for i in 0..rows.len() {
        let follows = i > start
            && rows[i].continued
            && rows[i].number.is_some()
            && rows[i].number == rows[i - 1].number.map(|number| number + 1);
        if !follows {
            start = i;
            misheard = 0;
        }
        if let Some(likeness) = rows[i].likeness {
            misheard = if likeness < 0.9 { misheard + 1 } else { 0 };
            if misheard >= 2 {
                rows[i].issue("consecutive ASR mismatches");
            }
        }
        if i - start >= 3 {
            let speeds = |rows: &[Row]| {
                let usable = |row: &Row| row.measures.seconds >= 1.0 && row.speed > 0.0;
                rows.iter()
                    .all(usable)
                    .then(|| [rows[0].speed, rows[1].speed])
            };
            let early = speeds(&rows[start..start + 2]);
            let late = speeds(&rows[i - 1..=i]);
            if let (Some([a, b]), Some([c, d])) = (early, late) {
                if c.min(d) > 1.35 * (a + b) / 2.0 {
                    rows[i].issue("accelerating");
                }
            }
        }
    }
}

/// Compares each recording with the median of its role, language and style.
pub fn outliers(rows: &mut [Row]) {
    let mut groups: HashMap<String, Vec<usize>> = HashMap::new();
    for (i, row) in rows.iter().enumerate() {
        groups.entry(row.group.clone()).or_default().push(i);
    }
    for group in groups.into_values() {
        let of = |value: fn(&Row) -> f64| {
            median(&group.iter().map(|&i| value(&rows[i])).collect::<Vec<_>>())
        };
        let (db, speed) = (of(|row| row.measures.db), of(|row| row.speed));
        let (f0, span) = (of(|row| row.measures.f0), of(|row| row.measures.span));
        for &i in &group {
            let row = &mut rows[i];
            let measures = &row.measures;
            let mut issues = Vec::new();
            let mut notes = Vec::new();
            if group.len() >= 3 {
                let pitched = f0 > 0.0 && measures.f0 > 0.0;
                if (measures.db - db).abs() > 7.0 {
                    issues.push("level");
                }
                if speed > 0.0 && row.speed > 0.0 && (row.speed / speed - 1.0).abs() > 0.45 {
                    issues.push("tempo");
                }
                if pitched && (measures.f0 / f0).log2().abs() > 0.45 {
                    notes.push("pitch");
                }
                if pitched && measures.f0 > 1.35 * f0 && measures.db > db + 4.0 {
                    issues.push("shout?");
                }
                if measures.f0 > 0.0 && measures.span < span * 0.45 && measures.seconds >= 2.0 {
                    notes.push("narrow pitch range");
                }
            }
            let compared = |kind: &str| {
                let (value, median, unit) = match kind {
                    "level" => (measures.db, db, "dB"),
                    "tempo" => (row.speed, speed, "/s"),
                    "pitch" => (measures.f0, f0, "Hz"),
                    "narrow pitch range" => (measures.span, span, "st"),
                    _ => return None,
                };
                Some(format!("{value:.1} / {median:.1} {unit}"))
            };
            issues
                .iter()
                .for_each(|issue| row.issues.push((*issue).to_owned()));
            // What concerns the whole recording has no time. The issues keep
            // the form that projects saved before findings existed use.
            let whole: Vec<Finding> = row
                .issues
                .iter()
                .filter(|issue| {
                    !["≈", "silence ", "clip ", "tail "]
                        .iter()
                        .any(|timed| issue.starts_with(timed))
                })
                .map(|issue| (issue.as_str(), false))
                .chain(notes.into_iter().map(|note| (note, true)))
                .map(|(kind, note)| Finding {
                    kind: kind.to_owned(),
                    detail: compared(kind),
                    note: Some(note),
                    ..Default::default()
                })
                .collect();
            row.findings.extend(whole);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::quality::metrics::Measures;

    fn row(group: &str) -> Row {
        Row {
            group: group.into(),
            speed: 4.0,
            measures: Measures {
                seconds: 3.0,
                db: -18.0,
                f0: 160.0,
                span: 6.0,
                ..Default::default()
            },
            ..Default::default()
        }
    }

    #[test]
    fn continuity_follows_neighbours_not_roles() {
        let mut rows: Vec<Row> = (0..5)
            .map(|i| Row {
                number: Some(i),
                continued: i != 0 && i != 4,
                likeness: Some(if i >= 2 { 0.3 } else { 1.0 }),
                speed: if i < 2 { 4.0 } else { 6.0 },
                ..row("")
            })
            .collect();
        continuity(&mut rows);
        assert!(rows[2].issues.is_empty());
        assert_eq!(
            rows[3].issues,
            ["consecutive ASR mismatches", "accelerating"]
        );
        assert!(rows[4].issues.is_empty());
    }

    #[test]
    fn a_style_is_only_compared_with_itself() {
        let mut rows: Vec<Row> = ["a", "a", "a", "quiet", "b"].map(row).into();
        rows[2].measures.f0 = 400.0;
        rows[3].measures.db = -30.0;
        rows.push(Row {
            measures: Measures {
                db: -30.0,
                ..row("a").measures
            },
            ..row("a")
        });
        outliers(&mut rows);
        // An expressive pitch alone is no defect.
        assert!(rows[2].issues.is_empty());
        assert_eq!(rows[2].findings[0].kind, "pitch");
        assert_eq!(rows[2].findings[0].note, Some(true));
        assert!(rows[..5].iter().all(|row| row.issues.is_empty()));
        assert_eq!(rows[5].issues, ["level"]);
        assert_eq!(
            rows[5].findings[0].detail.as_deref(),
            Some("-30.0 / -18.0 dB")
        );
    }
}
