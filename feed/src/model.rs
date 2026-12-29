use chrono::NaiveDate;
use serde::{Deserialize, Serialize};

/// Bumped whenever the shape of the published JSON changes in a way the app must know about.
pub const SCHEMA_VERSION: u32 = 1;

/// The first day APOD was published.
pub fn first_date() -> NaiveDate {
    NaiveDate::from_ymd_opt(1995, 6, 16).expect("valid date")
}

#[derive(Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum MediaType {
    Image,
    Video,
    /// Interactive pages, flash, audio, or anything we could not classify.
    Other,
}

/// One day's entry, written to `apod/YYYY-MM-DD.json`.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Apod {
    pub date: NaiveDate,
    pub title: String,
    pub media_type: MediaType,
    /// The image shown on the page, or the video's source (YouTube/Vimeo embed, mp4, ...).
    pub url: Option<String>,
    /// The full resolution image the picture links to, when there is one.
    pub hdurl: Option<String>,
    /// A still to show in lists: the image itself, a video poster, or a YouTube thumbnail.
    pub thumbnail_url: Option<String>,
    pub explanation: String,
    /// The explanation with its links kept, made absolute.
    pub explanation_html: String,
    pub credits: Option<String>,
    pub credits_html: Option<String>,
    /// Who holds the copyright, when the page says the picture is copyrighted.
    /// `None` usually means public domain (often NASA), but check the page to be sure.
    pub copyright: Option<String>,
    /// This day's page on science.nasa.gov.
    pub page_url: String,
    /// The classic apod.nasa.gov address for this day (redirects to `page_url`).
    pub apod_url: String,
}

/// A small row used in the per-year lists, enough for a grid of pictures.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct Summary {
    pub date: NaiveDate,
    pub title: String,
    pub media_type: MediaType,
    pub thumbnail_url: Option<String>,
}

impl From<&Apod> for Summary {
    fn from(a: &Apod) -> Self {
        Summary {
            date: a.date,
            title: a.title.clone(),
            media_type: a.media_type,
            thumbnail_url: a.thumbnail_url.clone(),
        }
    }
}

#[derive(Serialize, Deserialize, Clone, Debug)]
pub struct YearRef {
    pub year: i32,
    pub count: usize,
    pub path: String,
}

/// `index.json`: the entry point for clients.
#[derive(Serialize, Deserialize, Clone, Debug)]
pub struct Index {
    pub schema_version: u32,
    pub generated_at: String,
    pub first_date: NaiveDate,
    pub latest_date: Option<NaiveDate>,
    pub count: usize,
    /// Path templates relative to this file.
    pub day_path: String,
    pub latest_path: String,
    pub years: Vec<YearRef>,
    /// Days between first_date and latest_date that have no APOD page.
    pub missing_dates: Vec<NaiveDate>,
}
