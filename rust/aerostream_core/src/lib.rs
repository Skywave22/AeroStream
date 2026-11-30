// AeroStream Rust core.
//
// Provides the QuickJS plugin host plus HTTP / HTML / crypto / M3U8
// helpers to the Flutter UI through flutter_rust_bridge.
//
// NOTE: use `//`, not `//!` — flutter_rust_bridge codegen PREPENDS
// a generated module declaration to this file, which would turn inner doc comments
// into E0753 errors ("inner doc comment in invalid context").

pub mod api;
pub mod crypto;
pub mod html;
pub mod http;
pub mod m3u8;
pub mod models;
pub mod plugin_engine;
