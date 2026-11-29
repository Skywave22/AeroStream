//! AeroStream Rust core.
//!
//! Provides the QuickJS plugin host plus HTTP / HTML / crypto / M3U8
//! helpers to the Flutter UI through flutter_rust_bridge.

pub mod api;
pub mod crypto;
pub mod html;
pub mod http;
pub mod m3u8;
pub mod models;
pub mod plugin_engine;

use flutter_rust_bridge::for_generated_bindings;

#[allow(non_snake_case)]
#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    for_generated_bindings!();
}
