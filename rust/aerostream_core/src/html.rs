//! HTML helpers for plugins (`parse_html` bridge).

use scraper::{Html, Selector};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct HtmlMatch {
    pub text: String,
    pub html: String,
    pub attr: String,
}

/// Parse `html` with a CSS `selector`, optionally extracting `attr`.
pub fn parse_html(html: &str, selector: &str, attr: Option<&str>) -> Vec<HtmlMatch> {
    let document = Html::parse_document(html);
    let Ok(sel) = Selector::parse(selector) else {
        return Vec::new();
    };
    document
        .select(&sel)
        .map(|el| HtmlMatch {
            text: el.text().collect::<Vec<_>>().join(" ").trim().to_string(),
            html: el.inner_html(),
            attr: attr.and_then(|a| el.value().attr(a)).unwrap_or("").to_string(),
        })
        .collect()
}
