mod model;
mod parse;
mod store;

use anyhow::{bail, Context, Result};
use chrono::{Duration as Days, NaiveDate, Utc};
use clap::{Parser, Subcommand};
use parse::Post;
use std::collections::{BTreeMap, BTreeSet};
use std::path::PathBuf;
use std::time::Duration;
use store::Store;

const USER_AGENT: &str = concat!(
    "apod-feed/",
    env!("CARGO_PKG_VERSION"),
    " (static mirror for a personal app; +https://github.com/ApoorvaAditya/nasa-apod-app)"
);

/// APOD's posts on science.nasa.gov: the "image-article" type in the APOD category.
const API: &str = "https://science.nasa.gov/wp-json/wp/v2/image-article";
const APOD_CATEGORY: u32 = 22766;
const FIELDS: &str = "id,date,modified,link,title,content,featured_image_url";
const PER_PAGE: usize = 100;

#[derive(Parser)]
#[command(about = "Builds a static JSON feed of NASA's Astronomy Picture of the Day")]
struct Cli {
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Fetch new and changed days from science.nasa.gov and rebuild the indexes.
    /// Does a full sync of the whole archive when the feed is empty or with --full.
    Update {
        /// Data directory (the apod-data branch). The feed is written to its v1/ folder.
        #[arg(long, default_value = "site")]
        data: PathBuf,
        /// Re-download the whole archive (about 116 requests), rewriting every day.
        #[arg(long)]
        full: bool,
        /// For a normal run, pick up posts changed in the last N days.
        #[arg(long, default_value_t = 4)]
        lookback_days: i64,
        /// Pause between requests, in milliseconds.
        #[arg(long, default_value_t = 1500)]
        delay_ms: u64,
    },
    /// Rebuild index.json, latest.json and years/*.json from the per-day files.
    Index {
        #[arg(long, default_value = "site")]
        data: PathBuf,
    },
    /// Fetch and print the posts for a range of days, without saving.
    Show {
        from: NaiveDate,
        #[arg(default_value = None)]
        to: Option<NaiveDate>,
    },
}

fn client() -> Result<reqwest::Client> {
    Ok(reqwest::Client::builder()
        .user_agent(USER_AGENT)
        .timeout(Duration::from_secs(90))
        .gzip(true)
        .build()?)
}

struct Page {
    posts: Vec<Post>,
    total_pages: Option<usize>,
}

async fn get_page(client: &reqwest::Client, query: &[(&str, String)], page: usize) -> Result<Page> {
    let mut params: Vec<(&str, String)> = vec![
        ("categories", APOD_CATEGORY.to_string()),
        ("per_page", PER_PAGE.to_string()),
        ("page", page.to_string()),
        ("_fields", FIELDS.to_string()),
    ];
    params.extend(query.iter().cloned());
    let mut wait = Duration::from_secs(10);
    for attempt in 1..=5 {
        match client.get(API).query(&params).send().await {
            Ok(resp) if resp.status().is_success() => {
                let total_pages = resp
                    .headers()
                    .get("x-wp-totalpages")
                    .and_then(|v| v.to_str().ok())
                    .and_then(|v| v.parse().ok());
                let posts: Vec<Post> = resp.json().await.context("decoding API response")?;
                return Ok(Page { posts, total_pages });
            }
            // WordPress answers 400 for a page past the end.
            Ok(resp) if resp.status() == reqwest::StatusCode::BAD_REQUEST && page > 1 => {
                return Ok(Page {
                    posts: Vec::new(),
                    total_pages: None,
                });
            }
            Ok(resp) => {
                let status = resp.status();
                if !(status.is_server_error() || status == reqwest::StatusCode::TOO_MANY_REQUESTS) {
                    bail!("page {page}: HTTP {status}");
                }
                eprintln!("page {page}: HTTP {status}, attempt {attempt}");
            }
            Err(e) => eprintln!("page {page}: {e}, attempt {attempt}"),
        }
        tokio::time::sleep(wait).await;
        wait *= 2;
    }
    bail!("page {page}: gave up after retries")
}

/// Fetch every page of a query, oldest first, pausing between requests.
async fn get_all(query: Vec<(&str, String)>, delay: Duration) -> Result<Vec<Post>> {
    let client = client()?;
    let mut all = Vec::new();
    let mut page = 1;
    loop {
        let p = get_page(&client, &query, page).await?;
        let n = p.posts.len();
        all.extend(p.posts);
        if let Some(total) = p.total_pages {
            if page == 1 || page % 10 == 0 {
                eprintln!("page {page} of {total}: {} posts so far", all.len());
            }
            if page >= total {
                break;
            }
        }
        if n < PER_PAGE {
            break;
        }
        page += 1;
        tokio::time::sleep(delay).await;
    }
    Ok(all)
}

/// Parse posts into one entry per day. When two posts claim the same day, the most
/// recently modified wins.
fn to_days(posts: &[Post]) -> (BTreeMap<NaiveDate, model::Apod>, usize) {
    let mut best: BTreeMap<NaiveDate, (String, model::Apod)> = BTreeMap::new();
    let mut failed = 0;
    for post in posts {
        match parse::parse_post(post) {
            Ok(apod) => {
                let keep = best
                    .get(&apod.date)
                    .is_none_or(|(modified, _)| post.modified > *modified);
                if keep {
                    best.insert(apod.date, (post.modified.clone(), apod));
                }
            }
            Err(e) => {
                eprintln!("{} ({}): {e:#}", post.link, post.id);
                failed += 1;
            }
        }
    }
    (best.into_iter().map(|(d, (_, a))| (d, a)).collect(), failed)
}

async fn update(data: PathBuf, full: bool, lookback_days: i64, delay_ms: u64) -> Result<()> {
    let store = Store::new(&data)?;
    let delay = Duration::from_millis(delay_ms);
    let full = full || store.is_empty()?;

    let posts = if full {
        eprintln!("full sync of the archive");
        get_all(
            vec![("orderby", "date".into()), ("order", "asc".into())],
            delay,
        )
        .await?
    } else {
        let since = (Utc::now() - Days::days(lookback_days.max(1)))
            .format("%Y-%m-%dT%H:%M:%S")
            .to_string();
        eprintln!("posts changed since {since}");
        get_all(
            vec![
                ("modified_after", since),
                ("orderby", "modified".into()),
                ("order", "asc".into()),
            ],
            delay,
        )
        .await?
    };

    let (days, failed) = to_days(&posts);
    for apod in days.values() {
        store.write_day(apod)?;
    }
    if full {
        // Only prune when the sync looks complete, so a short API answer can't wipe the feed.
        let keep: BTreeSet<NaiveDate> = days.keys().copied().collect();
        if keep.len() > 11_000 {
            let removed = store.prune(&keep)?;
            if removed > 0 {
                eprintln!("removed {removed} days that are no longer on the site");
            }
        }
    }
    let index = store.rebuild_indexes()?;
    eprintln!(
        "{} posts fetched, {} days written, {failed} failed to parse; feed has {} days, latest {:?}, {} missing",
        posts.len(),
        days.len(),
        index.count,
        index.latest_date,
        index.missing_dates.len()
    );
    if failed > 25 {
        bail!("{failed} posts failed to parse, which looks like the page layout changed");
    }
    Ok(())
}

#[tokio::main]
async fn main() -> Result<()> {
    match Cli::parse().cmd {
        Cmd::Update {
            data,
            full,
            lookback_days,
            delay_ms,
        } => update(data, full, lookback_days, delay_ms).await,
        Cmd::Index { data } => {
            let index = Store::new(&data)?.rebuild_indexes()?;
            println!("{}", serde_json::to_string_pretty(&index)?);
            Ok(())
        }
        Cmd::Show { from, to } => {
            let to = to.unwrap_or(from);
            let posts = get_all(
                vec![
                    ("after", format!("{}T00:00:00", from - Days::days(1))),
                    ("before", format!("{}T23:59:59", to + Days::days(1))),
                    ("order", "asc".into()),
                ],
                Duration::from_millis(1500),
            )
            .await?;
            let (days, _) = to_days(&posts);
            for apod in days.values().filter(|a| a.date >= from && a.date <= to) {
                println!("{}", serde_json::to_string_pretty(apod)?);
            }
            Ok(())
        }
    }
}
