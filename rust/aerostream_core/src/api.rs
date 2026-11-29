//! flutter_rust_bridge API surface (called from Dart).

use std::collections::HashMap;

use crate::crypto;
use crate::html;
use crate::http;
use crate::m3u8;
use crate::http::HttpResponse;
use crate::m3u8::HlsMaster;
use crate::models::{PluginResult, RepoManifest};
use crate::plugin_engine;

/// Core version string.
pub fn core_version() -> String {
    plugin_engine::version()
}

/// Bridge capabilities as JSON.
pub fn bridge_info() -> String {
    plugin_engine::bridge_info().to_string()
}

/// Fetch a URL (used by the app for repo manifests / plugin lists).
pub async fn fetch_url(url: String, headers: HashMap<String, String>) -> HttpResponse {
    http::http_get(&url, &headers).await
}

/// Parse an M3U8 playlist.
pub fn parse_hls(playlist_url: String, content: String) -> HlsMaster {
    m3u8::parse_m3u8(&playlist_url, &content)
}

/// Parse a repo.json document.
pub fn parse_repo(json: String) -> Result<RepoManifest, String> {
    serde_json::from_str(&json).map_err(|e| e.to_string())
}

/// AES-256-CBC decrypt (base64 in/out).
pub fn decrypt_aes(data_b64: String, key_b64: String, iv_b64: String) -> String {
    crypto::decrypt_aes_cbc(&data_b64, &key_b64, &iv_b64)
}

/// PBKDF2-HMAC-SHA256 (base64 out).
pub fn pbkdf2_key(password: String, salt_b64: String, iterations: u32, key_length: usize) -> String {
    crypto::pbkdf2(&password, &salt_b64, iterations, key_length)
}

/// `parse_html` bridge.
pub fn parse_html_bridge(html: String, selector: String, attr: Option<String>) -> Vec<crate::html::HtmlMatch> {
    html::parse_html(&html, &selector, attr.as_deref())
}

/// Run one plugin function inside a fresh host built from `.sky` bytes.
/// Returns the plugin's `{ success, data }` envelope as JSON.
pub fn run_plugin_function(sky_bytes: Vec<u8>, function: String, arg: Option<String>) -> PluginResult {
    match plugin_engine::host_from_sky(&sky_bytes) {
        Ok(host) => host.call(&function, arg.as_deref()),
        Err(e) => PluginResult::err("LOAD", &e),
    }
}
