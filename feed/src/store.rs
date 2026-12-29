//! Reading and writing the static feed on disk.
//!
//! Layout of the data directory (the `apod-data` branch):
//!
//! ```text
//! raw/apYYMMDD.html         the page as downloaded, so the feed can be rebuilt without re-scraping
//! state/missing.json        days that had no page, with when we last checked
//! v1/index.json             entry point: counts, latest date, list of years, missing days
//! v1/latest.json            the newest entry, in full
//! v1/apod/YYYY-MM-DD.json   one full entry per day
//! v1/years/YYYY.json        small rows (date, title, media type, thumbnail) for one year, newest first
//! ```
//!
//! Only `v1/` is published to GitHub Pages.

use crate::model::{first_date, Apod, Index, Summary, YearRef, SCHEMA_VERSION};
use anyhow::{Context, Result};
use chrono::{NaiveDate, Utc};
use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

pub struct Store {
    data: PathBuf,
    root: PathBuf,
}

impl Store {
    pub fn new(data: impl Into<PathBuf>) -> Result<Self> {
        let data = data.into();
        let root = data.join("v1");
        for dir in [
            root.join("apod"),
            root.join("years"),
            data.join("raw"),
            data.join("state"),
        ] {
            fs::create_dir_all(dir)?;
        }
        Ok(Store { data, root })
    }

    fn day_path(&self, date: NaiveDate) -> PathBuf {
        self.root.join("apod").join(format!("{date}.json"))
    }

    fn raw_path(&self, date: NaiveDate) -> PathBuf {
        self.data
            .join("raw")
            .join(format!("ap{}.html", date.format("%y%m%d")))
    }

    pub fn has_raw(&self, date: NaiveDate) -> bool {
        self.raw_path(date).exists()
    }

    pub fn write_raw(&self, date: NaiveDate, bytes: &[u8]) -> Result<()> {
        let p = self.raw_path(date);
        let tmp = p.with_extension("html.tmp");
        fs::write(&tmp, bytes)?;
        fs::rename(&tmp, p)?;
        Ok(())
    }

    /// Every downloaded page, oldest first.
    pub fn raw_pages(&self) -> Result<Vec<(NaiveDate, PathBuf)>> {
        let mut out = Vec::new();
        for entry in fs::read_dir(self.data.join("raw"))? {
            let path = entry?.path();
            let name = path
                .file_name()
                .and_then(|n| n.to_str())
                .unwrap_or_default();
            let Some(stamp) = name
                .strip_prefix("ap")
                .and_then(|n| n.strip_suffix(".html"))
            else {
                continue;
            };
            if let Ok(d) = NaiveDate::parse_from_str(stamp, "%y%m%d") {
                out.push((d, path));
            }
        }
        out.sort();
        Ok(out)
    }

    /// Remove per-day files that no longer have a raw page behind them.
    pub fn prune_days(&self, keep: &std::collections::BTreeSet<NaiveDate>) -> Result<()> {
        for entry in fs::read_dir(self.root.join("apod"))? {
            let path = entry?.path();
            let stem = path
                .file_stem()
                .and_then(|n| n.to_str())
                .unwrap_or_default();
            if let Ok(d) = stem.parse::<NaiveDate>() {
                if !keep.contains(&d) {
                    fs::remove_file(&path)?;
                }
            }
        }
        Ok(())
    }

    pub fn write_day(&self, apod: &Apod) -> Result<()> {
        write_json(&self.day_path(apod.date), apod)
    }

    pub fn missing(&self) -> Result<BTreeMap<NaiveDate, NaiveDate>> {
        let p = self.data.join("state/missing.json");
        if !p.exists() {
            return Ok(BTreeMap::new());
        }
        Ok(serde_json::from_str(&fs::read_to_string(&p)?)?)
    }

    pub fn write_missing(&self, m: &BTreeMap<NaiveDate, NaiveDate>) -> Result<()> {
        write_json(&self.data.join("state/missing.json"), m)
    }

    pub fn all_days(&self) -> Result<Vec<Apod>> {
        let mut out = Vec::new();
        for entry in fs::read_dir(self.root.join("apod"))? {
            let path = entry?.path();
            if path.extension().is_some_and(|e| e == "json") {
                let s = fs::read_to_string(&path)?;
                let a: Apod = serde_json::from_str(&s)
                    .with_context(|| format!("reading {}", path.display()))?;
                out.push(a);
            }
        }
        out.sort_by_key(|a| a.date);
        Ok(out)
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
        // Drop year files left over from a previous build.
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
        let missing_dates = self
            .missing()?
            .into_keys()
            .filter(|d| latest_date.is_some_and(|l| *d < l))
            .collect();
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
