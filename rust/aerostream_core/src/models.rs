//! Serde schemas shared with Dart (SkyStream Gen-2 contract).

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct PluginManifest {
    #[serde(rename = "packageName")]
    pub package_name: String,
    pub name: String,
    pub version: i64,
    #[serde(rename = "baseUrl", default)]
    pub base_url: String,
    #[serde(default)]
    pub description: String,
    #[serde(default)]
    pub authors: Vec<String>,
    #[serde(default)]
    pub languages: Vec<String>,
    #[serde(default)]
    pub categories: Vec<String>,
    #[serde(default)]
    pub domains: Vec<PluginDomain>,
    #[serde(default)]
    pub providers: Vec<PluginProvider>,
    #[serde(default)]
    pub icon_url: Option<String>,
    /// Download URL of the `.sky` file (present in `plugins.json` listings).
    #[serde(default)]
    pub url: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct PluginDomain {
    pub name: String,
    pub url: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct PluginProvider {
    pub id: String,
    pub name: String,
    #[serde(rename = "baseUrl", default)]
    pub base_url: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct RepoManifest {
    pub name: String,
    #[serde(rename = "packageName", default)]
    pub package_name: String,
    #[serde(default)]
    pub description: String,
    #[serde(rename = "manifestVersion", default)]
    pub manifest_version: i64,
    #[serde(rename = "pluginLists", default)]
    pub plugin_lists: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct MultimediaItem {
    pub title: String,
    pub url: String,
    #[serde(rename = "posterUrl", default)]
    pub poster_url: String,
    #[serde(rename = "type", default)]
    pub item_type: String,
    #[serde(rename = "bannerUrl", default)]
    pub banner_url: String,
    #[serde(rename = "logoUrl", default)]
    pub logo_url: String,
    #[serde(default)]
    pub description: String,
    #[serde(default)]
    pub episodes: Vec<Episode>,
    #[serde(default)]
    pub headers: std::collections::HashMap<String, String>,
    #[serde(default)]
    pub year: i64,
    #[serde(default)]
    pub score: f64,
    #[serde(default)]
    pub duration: i64,
    #[serde(default)]
    pub status: String,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(rename = "contentRating", default)]
    pub content_rating: String,
    #[serde(default)]
    pub cast: Vec<Actor>,
    #[serde(default)]
    pub trailers: Vec<Trailer>,
    #[serde(default)]
    pub recommendations: Vec<MultimediaItem>,
    #[serde(rename = "playbackPolicy", default)]
    pub playback_policy: String,
    #[serde(rename = "isAdult", default)]
    pub is_adult: bool,
    #[serde(rename = "syncData", default)]
    pub sync_data: std::collections::HashMap<String, String>,
    #[serde(default)]
    pub streams: Vec<StreamResult>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct Episode {
    pub name: String,
    pub url: String,
    #[serde(default)]
    pub season: i64,
    #[serde(default)]
    pub episode: i64,
    #[serde(default)]
    pub description: String,
    #[serde(rename = "posterUrl", default)]
    pub poster_url: String,
    #[serde(default)]
    pub headers: std::collections::HashMap<String, String>,
    #[serde(default)]
    pub rating: f64,
    #[serde(default)]
    pub runtime: i64,
    #[serde(rename = "airDate", default)]
    pub air_date: String,
    #[serde(rename = "dubStatus", default)]
    pub dub_status: String,
    #[serde(rename = "playbackPolicy", default)]
    pub playback_policy: String,
    #[serde(default)]
    pub streams: Vec<StreamResult>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct StreamResult {
    pub url: String,
    #[serde(default)]
    pub source: String,
    #[serde(default)]
    pub quality: String,
    #[serde(default)]
    pub headers: std::collections::HashMap<String, String>,
    #[serde(default)]
    pub subtitles: Vec<Subtitle>,
    #[serde(rename = "drmKid", default)]
    pub drm_kid: String,
    #[serde(rename = "drmKey", default)]
    pub drm_key: String,
    #[serde(rename = "licenseUrl", default)]
    pub license_url: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct Subtitle {
    pub url: String,
    #[serde(default)]
    pub label: String,
    #[serde(default)]
    pub lang: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct Actor {
    pub name: String,
    #[serde(default)]
    pub image: String,
    #[serde(default)]
    pub role: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct Trailer {
    pub url: String,
    #[serde(default)]
    pub headers: std::collections::HashMap<String, String>,
}

/// Result envelope returned by every plugin function.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PluginResult {
    pub success: bool,
    pub data: Option<serde_json::Value>,
    #[serde(rename = "errorCode", default)]
    pub error_code: String,
    #[serde(default)]
    pub message: String,
}

impl PluginResult {
    pub fn ok(data: serde_json::Value) -> Self {
        Self { success: true, data: Some(data), error_code: String::new(), message: String::new() }
    }
    pub fn err(code: &str, message: &str) -> Self {
        Self { success: false, data: None, error_code: code.to_string(), message: message.to_string() }
    }
}
