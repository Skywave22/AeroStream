//! flutter_rust_bridge API surface (called from Dart).
//!
//! All functions return JSON strings so the Dart side stays stable across
//! codegen runs. The generated Dart bindings mirror these signatures 1:1.

use std::collections::HashMap;

use crate::crypto;
use crate::html;
use crate::http;
use crate::m3u8;
use crate::plugin_engine;

/// FRB entrypoint — runs when Dart calls `RustLib.init()`.
#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Core version string.
pub fn core_version() -> String {
    plugin_engine::version()
}

/// Bridge capabilities as JSON.
pub fn bridge_info() -> String {
    plugin_engine::bridge_info().to_string()
}

/// Fetch a URL (used by the app for repo manifests / plugin lists).
/// Returns the HttpResponse as JSON.
pub async fn fetch_url(url: String, headers: HashMap<String, String>) -> String {
    let resp = http::http_get(&url, &headers).await;
    serde_json::to_string(&resp).unwrap_or_else(|_| "{}".to_string())
}

/// Parse an M3U8 playlist. Returns HlsMaster as JSON.
pub fn parse_hls(playlist_url: String, content: String) -> String {
    let master = m3u8::parse_m3u8(&playlist_url, &content);
    serde_json::to_string(&master).unwrap_or_else(|_| "{}".to_string())
}

/// Parse a repo.json document. Returns RepoManifest as JSON.
pub fn parse_repo(json: String) -> String {
    match serde_json::from_str::<crate::models::RepoManifest>(&json) {
        Ok(repo) => serde_json::to_string(&repo).unwrap_or_else(|_| "{}".to_string()),
        Err(e) => format!("{{\"error\":\"{}\"}}", e),
    }
}

/// AES-256-CBC decrypt (base64 in/out).
pub fn decrypt_aes(data_b64: String, key_b64: String, iv_b64: String) -> String {
    crypto::decrypt_aes_cbc(&data_b64, &key_b64, &iv_b64)
}

/// PBKDF2-HMAC-SHA256 (base64 out).
pub fn pbkdf2_key(password: String, salt_b64: String, iterations: u32, key_length: usize) -> String {
    crypto::pbkdf2(&password, &salt_b64, iterations, key_length)
}

/// `parse_html` bridge. Returns HtmlMatch[] as JSON.
pub fn parse_html_bridge(html: String, selector: String, attr: Option<String>) -> String {
    let matches = html::parse_html(&html, &selector, attr.as_deref());
    serde_json::to_string(&matches).unwrap_or_else(|_| "[]".to_string())
}

/// Run one plugin function inside a fresh host built from `.sky` bytes.
/// Returns the plugin's `{ success, data }` envelope as JSON.
pub fn run_plugin_function(sky_bytes: Vec<u8>, function: String, arg: Option<String>) -> String {
    let result = match plugin_engine::host_from_sky(&sky_bytes) {
        Ok(host) => host.call(&function, arg.as_deref()),
        Err(e) => crate::models::PluginResult::err("LOAD", &e),
    };
    serde_json::to_string(&result).unwrap_or_else(|_| "{\"success\":false}".to_string())
}
