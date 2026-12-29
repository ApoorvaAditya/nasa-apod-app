//! Turns one apod.nasa.gov page into an [`Apod`].
//!
//! APOD pages are hand-written HTML going back to 1995, so the parser is lenient:
//! it looks for landmarks (the first media element, the bold "Credit" label, the
//! bold "Explanation:" label) instead of relying on exact structure.

use crate::model::{Apod, MediaType};
use anyhow::{bail, Result};
use chrono::NaiveDate;
use ego_tree::NodeRef;
use scraper::{ElementRef, Html, Node, Selector};
use url::Url;

pub fn page_url(date: NaiveDate) -> String {
    format!(
        "https://apod.nasa.gov/apod/ap{}.html",
        date.format("%y%m%d")
    )
}

/// Decode raw page bytes. Newer pages are UTF-8; older ones are Windows-1252/Latin-1.
pub fn decode(bytes: &[u8]) -> String {
    match std::str::from_utf8(bytes) {
        Ok(s) => s.to_string(),
        Err(_) => encoding_rs::WINDOWS_1252.decode(bytes).0.into_owned(),
    }
}

pub fn parse_page(date: NaiveDate, html: &str) -> Result<Apod> {
    let page = page_url(date);
    let base = Url::parse(&page)?;
    let doc = Html::parse_document(html);

    let (media_type, url, hdurl, thumbnail_url) = parse_media(&doc, &base);
    let (credits, credits_html, copyrighted) = parse_credits(&doc, &base);
    let (explanation, explanation_html) = parse_explanation(&doc, &base);
    let title = parse_title(&doc);

    let Some(title) = title else {
        bail!("no title found on {page}");
    };

    let copyright = if copyrighted { credits.clone() } else { None };

    Ok(Apod {
        date,
        title,
        media_type,
        url,
        hdurl,
        thumbnail_url,
        explanation,
        explanation_html,
        credits,
        credits_html,
        copyright,
        page_url: page,
    })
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

fn absolute(base: &Url, href: &str) -> Option<String> {
    let href = href.trim();
    if href.is_empty() || href.starts_with("javascript:") {
        return None;
    }
    base.join(href).ok().map(|mut u| {
        if u.scheme() == "http" && u.host_str().is_some_and(|h| h.ends_with("nasa.gov")) {
            let _ = u.set_scheme("https");
        }
        u.to_string()
    })
}

fn is_label(el: ElementRef, needle: &str) -> bool {
    text_of(el).to_lowercase().contains(needle)
}

fn parse_title(doc: &Html) -> Option<String> {
    // The title is the first bold text that isn't one of the page's labels.
    for b in doc.select(&sel("b")) {
        let t = text_of(b);
        let lower = t.to_lowercase();
        if t.is_empty()
            || lower.contains("credit")
            || lower.starts_with("explanation")
            || lower.contains("tomorrow's picture")
        {
            continue;
        }
        return Some(t);
    }
    // Fall back to <title>, which reads "APOD: 2023 July 1 - M27: Not a Comet".
    let title = doc.select(&sel("title")).next().map(text_of)?;
    let after = title
        .split_once(" - ")
        .map(|(_, t)| t.trim())
        .unwrap_or(&title);
    (!after.is_empty()).then(|| after.to_string())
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

fn parse_media(
    doc: &Html,
    base: &Url,
) -> (MediaType, Option<String>, Option<String>, Option<String>) {
    // The first media element on the page is the picture of the day.
    for el in doc.select(&sel("img, iframe, video, embed, object")) {
        let v = el.value();
        match v.name() {
            "img" => {
                let Some(src) = v.attr("src").and_then(|s| absolute(base, s)) else {
                    continue;
                };
                let hdurl = el
                    .parent()
                    .and_then(ElementRef::wrap)
                    .filter(|p| p.value().name() == "a")
                    .and_then(|a| a.value().attr("href"))
                    .and_then(|h| absolute(base, h));
                return (MediaType::Image, Some(src.clone()), hdurl, Some(src));
            }
            "iframe" => {
                let Some(src) = v.attr("src").and_then(|s| absolute(base, s)) else {
                    continue;
                };
                let thumb = youtube_id(&src)
                    .map(|id| format!("https://img.youtube.com/vi/{id}/hqdefault.jpg"));
                let kind =
                    if src.contains("youtube") || src.contains("vimeo") || src.ends_with(".mp4") {
                        MediaType::Video
                    } else {
                        MediaType::Other
                    };
                return (kind, Some(src), None, thumb);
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
                return (MediaType::Video, src, None, poster);
            }
            _ => {
                let src = v
                    .attr("src")
                    .or_else(|| v.attr("data"))
                    .and_then(|s| absolute(base, s));
                return (MediaType::Other, src, None, None);
            }
        }
    }
    (MediaType::Other, None, None, None)
}

/// Serialize a node to HTML, making `href`/`src` absolute and dropping comments and scripts.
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

/// Collect the nodes after `label` up to (not including) the first one that `stop` says ends the section.
fn collect_after(
    label: ElementRef,
    base: &Url,
    stop: impl Fn(NodeRef<Node>) -> bool,
) -> (String, String) {
    let mut html = String::new();
    let mut text = String::new();
    for sib in label.next_siblings() {
        if stop(sib) {
            break;
        }
        write_html(sib, base, &mut html);
        write_text(sib, &mut text);
    }
    (clean(&text), clean(&html))
}

fn element_named(node: NodeRef<Node>, names: &[&str]) -> bool {
    matches!(node.value(), Node::Element(e) if names.contains(&e.name()))
}

fn parse_credits(doc: &Html, base: &Url) -> (Option<String>, Option<String>, bool) {
    let Some(label) = doc
        .select(&sel("b, strong"))
        .find(|b| is_label(*b, "credit") && !is_label(*b, "explanation"))
    else {
        return (None, None, false);
    };
    let copyrighted = is_label(label, "copyright");
    let (text, html) = collect_after(label, base, |n| {
        element_named(n, &["p", "center", "hr", "table", "h1", "h2"])
            || (element_named(n, &["b", "strong"])
                && ElementRef::wrap(n).is_some_and(|b| is_label(b, "explanation")))
    });
    let text = text.trim_start_matches(':').trim().to_string();
    let html = html.trim_start_matches(':').trim().to_string();
    if text.is_empty() {
        return (None, None, copyrighted);
    }
    (Some(text), Some(html), copyrighted)
}

fn parse_explanation(doc: &Html, base: &Url) -> (String, String) {
    let Some(label) = doc
        .select(&sel("b, strong"))
        .find(|b| text_of(*b).to_lowercase().starts_with("explanation"))
    else {
        return (String::new(), String::new());
    };
    let (text, html) = collect_after(label, base, |n| {
        element_named(n, &["p", "center", "hr", "table"])
            || (element_named(n, &["b", "strong"])
                && ElementRef::wrap(n).is_some_and(|b| {
                    let t = text_of(b).to_lowercase();
                    t.contains("tomorrow's picture") || t.contains("follow apod")
                }))
    });
    (text, html)
}
