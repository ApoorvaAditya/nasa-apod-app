mod model;
mod parse;
mod store;

use anyhow::{bail, Context, Result};
use chrono::{Duration as Days, FixedOffset, NaiveDate, Utc};
use clap::{Parser, Subcommand};
use futures::stream::{self, StreamExt};
use std::path::PathBuf;
use std::time::{Duration, Instant};
use store::Store;

const USER_AGENT: &str = concat!(
    "apod-feed/",
    env!("CARGO_PKG_VERSION"),
    " (static mirror for a personal app; +https://github.com/ApoorvaAditya/nasa-apod-app)"
);

#[derive(Parser)]
#[command(about = "Builds a static JSON feed of NASA's Astronomy Picture of the Day")]
struct Cli {
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Download pages that are not in the data directory yet, then build the feed.
    Update {
        /// Data directory (the apod-data branch). The feed is written to its v1/ folder.
        #[arg(long, default_value = "site")]
        data: PathBuf,
        /// Requests in flight at once. Keep this small: apod.nasa.gov is a small site.
        #[arg(long, default_value_t = 2)]
        concurrency: usize,
        /// Pause after each request, per worker, in milliseconds.
        #[arg(long, default_value_t = 750)]
        delay_ms: u64,
        /// Stop starting new requests after this many minutes (progress is saved as it goes).
        #[arg(long, default_value_t = 300)]
        time_budget_mins: u64,
        /// Most pages to request in one run.
        #[arg(long, default_value_t = 20_000)]
        max_requests: usize,
        /// Download the newest N days again even if we have them, to pick up same-day fixes.
        #[arg(long, default_value_t = 2)]
        refresh_days: i64,
        /// Only consider days from this date on (handy for testing).
        #[arg(long)]
        since: Option<NaiveDate>,
        /// Only consider days up to this date.
        #[arg(long)]
        until: Option<NaiveDate>,
    },
    /// Parse every downloaded page and rebuild the whole feed (no network).
    Build {
        #[arg(long, default_value = "site")]
        data: PathBuf,
    },
    /// Fetch and print one day without saving it.
    Fetch { date: NaiveDate },
    /// Parse a saved page from disk and print the result.
    ParseFile { date: NaiveDate, path: PathBuf },
}

enum Outcome {
    Page(Vec<u8>),
    Missing,
}

/// "Today" for APOD, which changes over at midnight US Eastern. UTC-5 is close enough
/// (an hour late in summer, which is the safe side).
fn apod_today() -> NaiveDate {
    Utc::now()
        .with_timezone(&FixedOffset::west_opt(5 * 3600).unwrap())
        .date_naive()
}

fn client() -> Result<reqwest::Client> {
    Ok(reqwest::Client::builder()
        .user_agent(USER_AGENT)
        .timeout(Duration::from_secs(40))
        .gzip(true)
        .build()?)
}

async fn fetch_day(client: &reqwest::Client, date: NaiveDate) -> Result<Outcome> {
    let url = parse::page_url(date);
    let mut wait = Duration::from_secs(5);
    for attempt in 1..=4 {
        match client.get(&url).send().await {
            Ok(resp) if resp.status() == reqwest::StatusCode::NOT_FOUND => {
                return Ok(Outcome::Missing)
            }
            Ok(resp) if resp.status().is_success() => {
                return Ok(Outcome::Page(resp.bytes().await?.to_vec()));
            }
            Ok(resp) => {
                let status = resp.status();
                if !(status.is_server_error() || status == reqwest::StatusCode::TOO_MANY_REQUESTS) {
                    bail!("{url}: HTTP {status}");
                }
                eprintln!("{url}: HTTP {status}, attempt {attempt}");
            }
            Err(e) => eprintln!("{url}: {e}, attempt {attempt}"),
        }
        tokio::time::sleep(wait).await;
        wait *= 3;
    }
    bail!("{url}: gave up after retries")
}

struct UpdateArgs {
    data: PathBuf,
    concurrency: usize,
    delay_ms: u64,
    time_budget_mins: u64,
    max_requests: usize,
    refresh_days: i64,
    since: Option<NaiveDate>,
    until: Option<NaiveDate>,
}

async fn update(a: UpdateArgs) -> Result<()> {
    let store = Store::new(&a.data)?;
    let mut missing = store.missing()?;
    let today = apod_today();
    let start = a
        .since
        .unwrap_or_else(model::first_date)
        .max(model::first_date());
    let end = a.until.unwrap_or(today).min(today);
    let refresh_from = today - Days::days(a.refresh_days.max(0));
    let recheck_missing_from = today - Days::days(7);

    // Newest first, so a daily run always gets today before working on the backlog.
    let mut todo = Vec::new();
    let mut d = end;
    while d >= start {
        let known_missing = missing.contains_key(&d) && d < recheck_missing_from;
        if (!store.has_raw(d) && !known_missing) || d > refresh_from {
            todo.push(d);
        }
        d -= Days::days(1);
    }
    todo.truncate(a.max_requests);
    eprintln!("{} days to fetch ({start}..={end})", todo.len());

    let client = client()?;
    let deadline = Instant::now() + Duration::from_secs(a.time_budget_mins * 60);
    let delay = Duration::from_millis(a.delay_ms);
    let (mut saved, mut gone, mut failed) = (0usize, 0usize, 0usize);

    let mut results = stream::iter(todo)
        .take_while(|_| futures::future::ready(Instant::now() < deadline))
        .map(|date| {
            let client = &client;
            async move {
                let r = fetch_day(client, date).await;
                tokio::time::sleep(delay).await;
                (date, r)
            }
        })
        .buffer_unordered(a.concurrency.max(1));

    while let Some((date, r)) = results.next().await {
        match r {
            Ok(Outcome::Page(bytes)) => {
                store.write_raw(date, &bytes)?;
                missing.remove(&date);
                saved += 1;
            }
            Ok(Outcome::Missing) => {
                missing.insert(date, today);
                gone += 1;
            }
            Err(e) => {
                eprintln!("{date}: {e:#}");
                failed += 1;
            }
        }
        if (saved + gone + failed) % 250 == 0 {
            store.write_missing(&missing)?;
            eprintln!("progress: {saved} downloaded, {gone} no page, {failed} failed");
        }
    }
    drop(results);
    store.write_missing(&missing)?;
    eprintln!("download done: {saved} downloaded, {gone} no page, {failed} failed");
    build(&store)?;
    // A day or two failing is normal (a slow server). Many failing means something is wrong.
    if failed > 25 && failed * 10 > saved {
        bail!("{failed} days failed to download");
    }
    Ok(())
}

fn build(store: &Store) -> Result<()> {
    let pages = store.raw_pages()?;
    let mut kept = std::collections::BTreeSet::new();
    let mut failed = Vec::new();
    for (date, path) in &pages {
        let bytes = std::fs::read(path)?;
        match parse::parse_page(*date, &parse::decode(&bytes)) {
            Ok(apod) => {
                store.write_day(&apod)?;
                kept.insert(*date);
            }
            Err(e) => {
                eprintln!("{date}: {e:#}");
                failed.push(*date);
            }
        }
    }
    store.prune_days(&kept)?;
    let index = store.rebuild_indexes()?;
    eprintln!(
        "feed built: {} days, latest {:?}, {} pages failed to parse",
        index.count,
        index.latest_date,
        failed.len()
    );
    if failed.len() > 50 {
        bail!(
            "{} pages failed to parse, which looks like a parser bug",
            failed.len()
        );
    }
    Ok(())
}

#[tokio::main]
async fn main() -> Result<()> {
    match Cli::parse().cmd {
        Cmd::Update {
            data,
            concurrency,
            delay_ms,
            time_budget_mins,
            max_requests,
            refresh_days,
            since,
            until,
        } => {
            update(UpdateArgs {
                data,
                concurrency,
                delay_ms,
                time_budget_mins,
                max_requests,
                refresh_days,
                since,
                until,
            })
            .await
        }
        Cmd::Build { data } => build(&Store::new(&data)?),
        Cmd::Fetch { date } => match fetch_day(&client()?, date).await? {
            Outcome::Page(bytes) => {
                let a = parse::parse_page(date, &parse::decode(&bytes))?;
                println!("{}", serde_json::to_string_pretty(&a)?);
                Ok(())
            }
            Outcome::Missing => bail!("no APOD page for {date}"),
        },
        Cmd::ParseFile { date, path } => {
            let bytes = std::fs::read(&path).with_context(|| path.display().to_string())?;
            let a = parse::parse_page(date, &parse::decode(&bytes))?;
            println!("{}", serde_json::to_string_pretty(&a)?);
            Ok(())
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use model::MediaType;

    fn date(s: &str) -> NaiveDate {
        s.parse().unwrap()
    }

    #[test]
    fn modern_image_page() {
        let html = include_str!("../tests/fixtures/image.html");
        let a = parse::parse_page(date("2023-07-01"), html).unwrap();
        assert_eq!(a.title, "M27: Not a Comet");
        assert_eq!(a.media_type, MediaType::Image);
        assert_eq!(
            a.url.as_deref(),
            Some("https://apod.nasa.gov/apod/image/2307/M27_Mazlin_960.jpg")
        );
        assert_eq!(
            a.hdurl.as_deref(),
            Some("https://apod.nasa.gov/apod/image/2307/M27_Mazlin_2000.jpg")
        );
        assert_eq!(a.credits.as_deref(), Some("Mark Mazlin"));
        assert_eq!(a.copyright.as_deref(), Some("Mark Mazlin"));
        assert!(
            a.explanation.starts_with("While hunting for comets"),
            "{}",
            a.explanation
        );
        assert!(
            a.explanation.ends_with("Dumbbell Nebula."),
            "{}",
            a.explanation
        );
        assert!(!a.explanation.contains("Tomorrow"));
        assert!(a
            .explanation_html
            .contains("href=\"https://apod.nasa.gov/apod/ap220928.html\""));
        assert_eq!(a.page_url, "https://apod.nasa.gov/apod/ap230701.html");
    }

    #[test]
    fn youtube_page() {
        let html = include_str!("../tests/fixtures/video.html");
        let a = parse::parse_page(date("2023-06-20"), html).unwrap();
        assert_eq!(a.title, "Moon Shadow over Earth");
        assert_eq!(a.media_type, MediaType::Video);
        assert_eq!(
            a.url.as_deref(),
            Some("https://www.youtube.com/embed/abc_DEF-123?rel=0")
        );
        assert_eq!(
            a.thumbnail_url.as_deref(),
            Some("https://img.youtube.com/vi/abc_DEF-123/hqdefault.jpg")
        );
        assert_eq!(a.copyright, None);
        assert_eq!(a.credits.as_deref(), Some("NASA, JAXA"));
    }

    #[test]
    fn old_latin1_page() {
        let bytes = include_bytes!("../tests/fixtures/old_latin1.html");
        let a = parse::parse_page(date("1995-06-20"), &parse::decode(bytes)).unwrap();
        assert_eq!(a.title, "Pleiades Star Cluster");
        assert_eq!(a.media_type, MediaType::Image);
        assert_eq!(
            a.hdurl.as_deref(),
            Some("https://apod.nasa.gov/apod/image/pleiades2.gif")
        );
        assert!(a.explanation.contains("Ångström"), "{}", a.explanation);
    }
}
