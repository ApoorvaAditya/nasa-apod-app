//! Reading and writing the static feed on disk.
//!
//! Layout of the data directory (the `apod-data` branch); `v1/` is what GitHub Pages serves:
//!
//! ```text
//! v1/index.json             entry point: counts, latest date, list of years, missing days
//! v1/latest.json            the newest entry, in full
//! v1/apod/YYYY-MM-DD.json   one full entry per day
//! v1/years/YYYY.json        small rows (date, title, media type, thumbnail) for one year, newest first
//! ```

use crate::model::{first_date, Apod, Index, Summary, YearRef, SCHEMA_VERSION};
use anyhow::{Context, Result};
use chrono::{NaiveDate, Utc};
use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Path, PathBuf};

pub struct Store {
    root: PathBuf,
}

impl Store {
    pub fn new(data: impl AsRef<Path>) -> Result<Self> {
        let root = data.as_ref().join("v1");
        fs::create_dir_all(root.join("apod"))?;
        fs::create_dir_all(root.join("years"))?;
        Ok(Store { root })
    }

    fn day_path(&self, date: NaiveDate) -> PathBuf {
        self.root.join("apod").join(format!("{date}.json"))
    }

    /// The newest day we have, from the file names alone.
    pub fn latest_date(&self) -> Result<Option<NaiveDate>> {
        Ok(self.day_files()?.last().map(|(d, _)| *d))
    }

    pub fn write_day(&self, apod: &Apod) -> Result<()> {
        write_json(&self.day_path(apod.date), apod)
    }

    fn day_files(&self) -> Result<Vec<(NaiveDate, PathBuf)>> {
        let mut out = Vec::new();
        for entry in fs::read_dir(self.root.join("apod"))? {
            let path = entry?.path();
            let stem = path
                .file_stem()
                .and_then(|n| n.to_str())
                .unwrap_or_default();
            if path.extension().is_some_and(|e| e == "json") {
                if let Ok(d) = stem.parse::<NaiveDate>() {
                    out.push((d, path));
                }
            }
        }
        out.sort();
        Ok(out)
    }

    /// Remove days that are not in `keep` (used after a full sync, for posts that were deleted).
    pub fn prune(&self, keep: &BTreeSet<NaiveDate>) -> Result<usize> {
        let mut removed = 0;
        for (d, path) in self.day_files()? {
            if !keep.contains(&d) {
                fs::remove_file(path)?;
                removed += 1;
            }
        }
        Ok(removed)
    }

    pub fn all_days(&self) -> Result<Vec<Apod>> {
        self.day_files()?
            .into_iter()
            .map(|(_, path)| {
                let s = fs::read_to_string(&path)?;
                serde_json::from_str(&s).with_context(|| format!("reading {}", path.display()))
            })
            .collect()
    }

    /// Rebuild `index.json`, `latest.json` and `years/*.json` from the per-day files.
    pub fn rebuild_indexes(&self) -> Result<Index> {
        let days = self.all_days()?;
        let mut by_year: BTreeMap<i32, Vec<Summary>> = BTreeMap::new();
        for a in &days {
            by_year
                .entry(a.date.format("%Y").to_string().parse()?)
                .or_default()
                .push(a.into());
        }
        for entry in fs::read_dir(self.root.join("years"))? {
            fs::remove_file(entry?.path())?;
        }
        let mut years = Vec::new();
        for (year, mut rows) in by_year.into_iter().rev() {
            rows.sort_by_key(|r| std::cmp::Reverse(r.date));
            let path = format!("years/{year}.json");
            write_json(&self.root.join(&path), &rows)?;
            years.push(YearRef {
                year,
                count: rows.len(),
                path,
            });
        }
        let latest = days.last();
        if let Some(l) = latest {
            write_json(&self.root.join("latest.json"), l)?;
        }
        let latest_date = latest.map(|l| l.date);
        let have: BTreeSet<NaiveDate> = days.iter().map(|a| a.date).collect();
        let missing_dates = match latest_date {
            Some(end) => first_date()
                .iter_days()
                .take_while(|d| *d <= end)
                .filter(|d| !have.contains(d))
                .collect(),
            None => Vec::new(),
        };
        let index = Index {
            schema_version: SCHEMA_VERSION,
            generated_at: Utc::now().to_rfc3339_opts(chrono::SecondsFormat::Secs, true),
            first_date: first_date(),
            latest_date,
            count: days.len(),
            day_path: "apod/{date}.json".into(),
            latest_path: "latest.json".into(),
            years,
            missing_dates,
        };
        write_json(&self.root.join("index.json"), &index)?;
        Ok(index)
    }
}

fn write_json<T: serde::Serialize>(path: &Path, value: &T) -> Result<()> {
    let tmp = path.with_extension("json.tmp");
    fs::write(&tmp, serde_json::to_vec(value)?)?;
    fs::rename(&tmp, path)?;
    Ok(())
}
