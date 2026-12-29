//! Turns one APOD post from science.nasa.gov's WordPress API into an [`Apod`].
//!
//! APOD now lives at science.nasa.gov, and the old apod.nasa.gov day pages
//! redirect there. Every day, back to 1995, is a WordPress "image-article" whose
//! rendered content has the same layout:
//!
//! ```text
//! .media-detail-hero__media        the picture (img, maybe wrapped in a link to the
//!                                  full size file), a YouTube iframe, or a <video>
//! h1                               the title
//! .media-detail-hero__description  "Explanation:" ... "Tomorrow's picture:" ...
//! tr (meta table)                  Date / Credit (& Copyright) / Authors & editors
//! ```

use crate::model::{Apod, MediaType};
use anyhow::{bail, Result};
use chrono::NaiveDate;
use ego_tree::NodeRef;
use scraper::{ElementRef, Html, Node, Selector};
use serde::Deserialize;
use url::Url;

#[derive(Deserialize, Debug, Clone)]
pub struct Rendered {
    pub rendered: String,
}

/// The fields we ask the API for.
#[derive(Deserialize, Debug, Clone)]
pub struct Post {
    pub id: u64,
    /// Local publish time, e.g. "2026-12-29T00:05:00".
    pub date: String,
    pub modified: String,
    pub link: String,
    pub title: Rendered,
    pub content: Rendered,
    #[serde(default)]
    pub featured_image_url: Option<String>,
}

/// The classic apod.nasa.gov address for a day (now a redirect to science.nasa.gov).
pub fn classic_url(date: NaiveDate) -> String {
    format!(
        "https://apod.nasa.gov/apod/ap{}.html",
        date.format("%y%m%d")
    )
}

fn sel(s: &str) -> Selector {
    Selector::parse(s).expect("valid selector")
}

fn clean(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}

fn text_of(el: ElementRef) -> String {
    clean(&el.text().collect::<String>())
}

fn decode_entities(html: &str) -> String {
    let frag = Html::parse_fragment(html);
    clean(&frag.root_element().text().collect::<String>())
}

/// "APOD: 2026 December 29 – The Rings and Moons of Uranus" -> (date, title)
fn split_post_title(raw: &str) -> (Option<NaiveDate>, Option<String>) {
    let t = decode_entities(raw);
    let t = t.strip_prefix("APOD:").unwrap_or(&t).trim();
    let (head, rest) = match t.split_once(" \u{2013} ").or_else(|| t.split_once(" - ")) {
        Some((h, r)) => (h.trim(), Some(r.trim().to_string())),
        None => (t, None),
    };
    let date = NaiveDate::parse_from_str(head, "%Y %B %d").ok();
    (date, rest.filter(|r| !r.is_empty()))
}

fn absolute(base: &Url, href: &str) -> Option<String> {
    let href = href.trim();
    if href.is_empty() || href == "#" || href.starts_with("javascript:") {
        return None;
    }
    base.join(href).ok().map(|mut u| {
        if u.scheme() == "http" && u.host_str().is_some_and(|h| h.ends_with("nasa.gov")) {
            let _ = u.set_scheme("https");
        }
        u.to_string()
    })
}

/// A resized "dynamicimage" URL -> the original file under /content/dam/.
fn original_asset(src: &str) -> Option<String> {
    let mut u = Url::parse(src).ok()?;
    if u.host_str() != Some("assets.science.nasa.gov") {
        return None;
    }
    let path = u.path().to_string();
    let rest = path.strip_prefix("/dynamicimage/assets/")?;
    u.set_path(&format!("/content/dam/{rest}"));
    u.set_query(None);
    Some(u.to_string())
}

fn youtube_id(src: &str) -> Option<String> {
    let rest = src
        .split_once("youtube.com/embed/")
        .or_else(|| src.split_once("youtube-nocookie.com/embed/"))?
        .1;
    let id: String = rest
        .chars()
        .take_while(|c| c.is_ascii_alphanumeric() || *c == '-' || *c == '_')
        .collect();
    (!id.is_empty()).then_some(id)
}

struct Media {
    kind: MediaType,
    url: Option<String>,
    hdurl: Option<String>,
    thumbnail_url: Option<String>,
}

fn parse_media(doc: &Html, base: &Url, featured: Option<String>) -> Media {
    let other = Media {
        kind: MediaType::Other,
        url: None,
        hdurl: None,
        thumbnail_url: featured.clone(),
    };
    let Some(hero) = doc.select(&sel(".media-detail-hero__media")).next() else {
        return other;
    };
    let Some(el) = hero
        .select(&sel("img, iframe, video, object, embed, audio"))
        .next()
    else {
        return other;
    };
    let v = el.value();
    match v.name() {
        "img" => {
            let src = v.attr("src").and_then(|s| absolute(base, s));
            let linked = el
                .ancestors()
                .take_while(|a| a.id() != hero.id())
                .filter_map(ElementRef::wrap)
                .find(|a| a.value().name() == "a")
                .and_then(|a| a.value().attr("href"))
                .and_then(|h| absolute(base, h));
            let hdurl = linked.or_else(|| src.as_deref().and_then(original_asset));
            Media {
                kind: MediaType::Image,
                url: src.clone(),
                hdurl,
                thumbnail_url: src.or(featured),
            }
        }
        "iframe" => {
            let src = v.attr("src").and_then(|s| absolute(base, s));
            let yt = src.as_deref().and_then(youtube_id);
            let is_video = yt.is_some()
                || src
                    .as_deref()
                    .is_some_and(|s| s.contains("vimeo.com") || s.contains("youtube"));
            Media {
                kind: if is_video {
                    MediaType::Video
                } else {
                    MediaType::Other
                },
                url: src,
                hdurl: None,
                thumbnail_url: yt
                    .map(|id| format!("https://img.youtube.com/vi/{id}/hqdefault.jpg"))
                    .or(featured),
            }
        }
        "video" => {
            let src = v
                .attr("src")
                .or_else(|| {
                    el.select(&sel("source"))
                        .find_map(|s| s.value().attr("src"))
                })
                .and_then(|s| absolute(base, s));
            let poster = v.attr("poster").and_then(|p| absolute(base, p));
            Media {
                kind: MediaType::Video,
                url: src,
                hdurl: None,
                thumbnail_url: poster.or(featured),
            }
        }
        _ => Media {
            url: v
                .attr("src")
                .or_else(|| v.attr("data"))
                .and_then(|s| absolute(base, s)),
            ..other
        },
    }
}

/// Serialize a node to HTML, keeping only links' and images' useful attributes,
/// making `href`/`src` absolute and dropping scripts and comments.
fn write_html(node: NodeRef<Node>, base: &Url, out: &mut String) {
    match node.value() {
        Node::Text(t) => {
            for c in t.chars() {
                match c {
                    '&' => out.push_str("&amp;"),
                    '<' => out.push_str("&lt;"),
                    '>' => out.push_str("&gt;"),
                    _ => out.push(c),
                }
            }
        }
        Node::Element(e) => {
            let name = e.name();
            if matches!(name, "script" | "style") {
                return;
            }
            out.push('<');
            out.push_str(name);
            for (k, v) in e.attrs() {
                if !matches!(k, "href" | "src" | "alt" | "title") {
                    continue;
                }
                let v = if matches!(k, "href" | "src") {
                    absolute(base, v).unwrap_or_else(|| v.to_string())
                } else {
                    v.to_string()
                };
                out.push(' ');
                out.push_str(k);
                out.push_str("=\"");
                out.push_str(&v.replace('&', "&amp;").replace('"', "&quot;"));
                out.push('"');
            }
            out.push('>');
            if matches!(name, "br" | "img" | "hr" | "wbr") {
                return;
            }
            for child in node.children() {
                write_html(child, base, out);
            }
            out.push_str("</");
            out.push_str(name);
            out.push('>');
        }
        _ => {}
    }
}

fn write_text(node: NodeRef<Node>, out: &mut String) {
    match node.value() {
        Node::Text(t) => out.push_str(t),
        Node::Element(e) if matches!(e.name(), "script" | "style") => {}
        Node::Element(e) if e.name() == "br" => out.push(' '),
        Node::Element(_) => {
            for child in node.children() {
                write_text(child, out);
            }
        }
        _ => {}
    }
}

fn trim_br(html: &str) -> String {
    let mut h = html.trim();
    loop {
        let before = h;
        h = h.trim_end_matches("<br>").trim();
        h = h.trim_start_matches("<br>").trim();
        if h == before {
            return h.to_string();
        }
    }
}

/// Old APOD pages put a line break between a link and the punctuation after it, which
/// shows up as "for yourself ." Drop a space before closing punctuation and after an
/// opening bracket, outside of tags.
fn tidy_punctuation(s: &str) -> String {
    let chars: Vec<char> = s.chars().collect();
    let mut out = String::with_capacity(s.len());
    let mut in_tag = false;
    for (i, &c) in chars.iter().enumerate() {
        match c {
            '<' => in_tag = true,
            '>' => in_tag = false,
            _ => {}
        }
        if c == ' ' && !in_tag {
            // Look past any closing tags for the next visible character.
            let mut j = i + 1;
            while j < chars.len() && chars[j] == '<' && chars.get(j + 1) == Some(&'/') {
                while j < chars.len() && chars[j] != '>' {
                    j += 1;
                }
                j += 1;
            }
            let next = chars.get(j).copied();
            let prev = out.chars().last();
            let next_is_closing = matches!(next, Some(',' | '.' | ';' | ':' | '!' | '?' | ')'))
                && !matches!(chars.get(j + 1), Some('.'));
            if next_is_closing || matches!(prev, Some('(')) {
                continue;
            }
        }
        out.push(c);
    }
    out
}

fn serialize<'a>(nodes: impl Iterator<Item = NodeRef<'a, Node>>, base: &Url) -> (String, String) {
    let mut html = String::new();
    let mut text = String::new();
    for n in nodes {
        write_html(n, base, &mut html);
        write_text(n, &mut text);
    }
    (
        tidy_punctuation(&clean(&text)),
        tidy_punctuation(&trim_br(&clean(&html))),
    )
}

fn bold_text(n: NodeRef<Node>) -> Option<String> {
    let el = ElementRef::wrap(n)?;
    matches!(el.value().name(), "strong" | "b").then(|| text_of(el).to_lowercase())
}

fn parse_explanation(doc: &Html, base: &Url) -> (String, String) {
    let Some(desc) = doc.select(&sel(".media-detail-hero__description")).next() else {
        return (String::new(), String::new());
    };
    let children: Vec<_> = desc.children().collect();
    let start = children
        .iter()
        .position(|n| bold_text(*n).is_some_and(|t| t.starts_with("explanation")))
        .map(|i| i + 1)
        .unwrap_or(0);
    let end = children
        .iter()
        .skip(start)
        .position(|n| bold_text(*n).is_some_and(|t| t.contains("tomorrow")))
        .map(|i| i + start)
        .unwrap_or(children.len());
    serialize(children[start..end].iter().copied(), base)
}

struct Credits {
    text: Option<String>,
    html: Option<String>,
    copyrighted: bool,
}

fn parse_credits(doc: &Html, base: &Url) -> Credits {
    for row in doc.select(&sel("tr")) {
        let Some(th) = row.select(&sel("th")).next() else {
            continue;
        };
        let label = text_of(th).to_lowercase();
        if !label.contains("credit") {
            continue;
        }
        let Some(td) = row.select(&sel("td")).next() else {
            continue;
        };
        let (text, html) = serialize(td.children(), base);
        if text.is_empty() {
            continue;
        }
        return Credits {
            copyrighted: label.contains("copyright"),
            text: Some(text),
            html: Some(html),
        };
    }
    Credits {
        text: None,
        html: None,
        copyrighted: false,
    }
}

pub fn parse_post(post: &Post) -> Result<Apod> {
    let (title_date, title_rest) = split_post_title(&post.title.rendered);
    let date = match title_date.or_else(|| post.date.get(..10).and_then(|d| d.parse().ok())) {
        Some(d) => d,
        None => bail!("post {}: no date in {:?}", post.id, post.date),
    };
    let base = Url::parse(&post.link)?;
    let doc = Html::parse_fragment(&post.content.rendered);

    let title = doc
        .select(&sel("h1"))
        .map(text_of)
        .find(|t| !t.is_empty())
        .or(title_rest);
    let Some(title) = title else {
        bail!("post {} ({date}): no title", post.id);
    };

    // Very old days without their own picture get a generic placeholder; skip it.
    let featured = post
        .featured_image_url
        .clone()
        .filter(|u| u.starts_with("http") && !u.contains("news-thumbnail"));
    let media = parse_media(&doc, &base, featured);
    let (explanation, explanation_html) = parse_explanation(&doc, &base);
    let credits = parse_credits(&doc, &base);
    let copyright = if credits.copyrighted {
        credits.text.clone()
    } else {
        None
    };

    Ok(Apod {
        date,
        title,
        media_type: media.kind,
        url: media.url,
        hdurl: media.hdurl,
        thumbnail_url: media.thumbnail_url,
        explanation,
        explanation_html,
        credits: credits.text,
        credits_html: credits.html,
        copyright,
        page_url: post.link.clone(),
        apod_url: classic_url(date),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn load(name: &str) -> Apod {
        let path = format!("{}/tests/fixtures/{name}.json", env!("CARGO_MANIFEST_DIR"));
        let post: Post = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
        parse_post(&post).unwrap()
    }

    #[test]
    fn rollover_image() {
        let a = load("rollover");
        assert_eq!(a.date.to_string(), "2026-12-29");
        assert_eq!(a.title, "The Rings and Moons of Uranus");
        assert_eq!(a.media_type, MediaType::Image);
        assert_eq!(
            a.url.as_deref(),
            Some("https://assets.science.nasa.gov/dynamicimage/assets/science/cds/apod/apod/2026/december/uranus.jpg?w=1280&h=925&fit=clip")
        );
        assert_eq!(
            a.hdurl.as_deref(),
            Some("https://assets.science.nasa.gov/content/dam/science/cds/apod/apod/2026/december/uranus.jpg")
        );
        assert_eq!(a.credits.as_deref(), Some("NASA, ESA, CSA, STScI"));
        assert_eq!(a.copyright, None);
        assert!(
            a.explanation.starts_with("“O, swear not by the moon"),
            "{}",
            a.explanation
        );
        assert!(
            a.explanation.ends_with("swear your love by the moon?"),
            "{}",
            a.explanation
        );
        assert!(!a.explanation_html.contains("Tomorrow"));
        assert!(!a.explanation_html.ends_with("<br>"));
        assert!(a
            .explanation_html
            .contains("<a href=\"https://science.nasa.gov/mission/webb/\">"));
        assert_eq!(a.apod_url, "https://apod.nasa.gov/apod/ap261229.html");
    }

    #[test]
    fn oldest_day() {
        let a = load("oldest");
        assert_eq!(a.date.to_string(), "1995-06-16");
        assert_eq!(a.title, "Neutron Star Earth");
        assert_eq!(a.media_type, MediaType::Image);
        assert_eq!(
            a.hdurl.as_deref(),
            Some("https://assets.science.nasa.gov/content/dam/science/cds/apod/apod/1995/june/e_lens.gif")
        );
        assert_eq!(a.credits, None);
        assert!(a.explanation.starts_with("If the Earth could somehow"));
        assert!(a.explanation.contains("light is pulled around by gravity"));
    }

    #[test]
    fn linked_image_with_copyright() {
        let a = load("linked");
        assert_eq!(a.date.to_string(), "2026-12-28");
        assert_eq!(
            a.hdurl.as_deref(),
            Some("https://assets.science.nasa.gov/content/dam/science/cds/apod/apod/2026/december/MoonHalo_Mckean_5612.jpg")
        );
        assert_eq!(a.copyright.as_deref(), Some("Matt McKean"));
        assert_eq!(a.explanation, "A ring around the Moon.");
    }

    #[test]
    fn youtube_video() {
        let a = load("youtube");
        assert_eq!(a.date.to_string(), "2026-12-22");
        assert_eq!(a.media_type, MediaType::Video);
        assert_eq!(
            a.url.as_deref(),
            Some("https://www.youtube.com/embed/_3pqiS2mtrI?feature=oembed")
        );
        assert_eq!(
            a.thumbnail_url.as_deref(),
            Some("https://img.youtube.com/vi/_3pqiS2mtrI/hqdefault.jpg")
        );
        assert_eq!(a.copyright.as_deref(), Some("ESA, Gaia & DPAC"));
        assert!(a
            .explanation_html
            .contains("href=\"https://science.nasa.gov/apod/x/\""));
    }

    #[test]
    fn mp4_video() {
        let a = load("mp4");
        assert_eq!(a.media_type, MediaType::Video);
        assert_eq!(
            a.url.as_deref(),
            Some("https://assets.science.nasa.gov/content/dam/science/cds/apod/apod/2026/december/aurora_variable_planetary_transits_offset_4K.mp4")
        );
        assert!(a
            .thumbnail_url
            .unwrap()
            .contains("aurora_variable_planetary_transits_offset_4K.jpg"));
        assert_eq!(a.credits.as_deref(), Some("ESA/Gaia/DPAC"));
    }

    #[test]
    fn punctuation_after_links() {
        assert_eq!(
            tidy_punctuation("see it for yourself . Next chance ( maybe ) is …"),
            "see it for yourself. Next chance (maybe) is …"
        );
        assert_eq!(
            tidy_punctuation(r#"a <a href="x">neutron star </a>, it"#),
            r#"a <a href="x">neutron star</a>, it"#
        );
        assert_eq!(tidy_punctuation("wait ... really"), "wait ... really");
    }

    #[test]
    fn title_split() {
        let (d, t) =
            split_post_title("APOD: 2026 August 31 \u{2013} Launch of the Roman Space Telescope");
        assert_eq!(d.unwrap().to_string(), "2026-08-31");
        assert_eq!(t.as_deref(), Some("Launch of the Roman Space Telescope"));
    }
}
