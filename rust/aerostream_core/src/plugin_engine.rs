//! QuickJS plugin host — SkyStream Gen-2 compatible JS bridge.
//!
//! Each plugin runs in its own QuickJS context with the bridge globals
//! (`manifest`, `http_get`, `parse_html`, `crypto`, …) and the data classes
//! (`MultimediaItem`, `Episode`, `StreamResult`, …). Plugin functions are
//! invoked by name and their `{ success, data }` envelope is returned as JSON.

use rquickjs::{Context, Function, Runtime, Value};
use serde_json::{json, Value as JsonValue};

use crate::models::{PluginManifest, PluginResult};

const BRIDGE_JS: &str = r#"
(function () {
  function assign(target, data) { Object.assign(target, data || {}); return target; }
  globalThis.Actor = class Actor { constructor(d) { assign(this, d); } };
  globalThis.Trailer = class Trailer { constructor(d) { assign(this, d); } };
  globalThis.NextAiring = class NextAiring { constructor(d) { assign(this, d); } };
  globalThis.MultimediaItem = class MultimediaItem {
    constructor(d) { assign(this, Object.assign({
      type: 'movie', status: 'ongoing', playbackPolicy: 'none',
      isAdult: false, streams: [], syncData: {}, cast: [], trailers: [],
      recommendations: [], tags: [], episodes: []
    }, d)); }
  };
  globalThis.Episode = class Episode {
    constructor(d) { assign(this, Object.assign({
      season: 0, episode: 0, dubStatus: 'none', playbackPolicy: 'none', streams: []
    }, d)); }
  };
  globalThis.StreamResult = class StreamResult {
    constructor(d) { d = d || {}; assign(this, {
      url: d.url, source: d.source || 'Auto', quality: d.quality,
      headers: d.headers || {}, subtitles: d.subtitles || [],
      drmKid: d.drmKid || '', drmKey: d.drmKey || '', licenseUrl: d.licenseUrl || ''
    }); }
  };
  globalThis.btoa = function (s) { return __aero_btoa(s); };
  globalThis.atob = function (s) { return __aero_atob(s); };
})();
"#;

/// A loaded plugin: manifest + JS source + runtime handle.
pub struct PluginHost {
    pub manifest: PluginManifest,
    runtime: Runtime,
    context: Context,
}

impl PluginHost {
    /// Create a host for `js_source` with `manifest` injected as `manifest`.
    pub fn new(manifest: PluginManifest, js_source: &str) -> Result<Self, String> {
        let runtime = Runtime::new().map_err(|e| e.to_string())?;
        let context = Context::full(&runtime).map_err(|e| e.to_string())?;

        context.with(|ctx| -> Result<(), String> {
            let globals = ctx.globals();
            let manifest_js = rquickjs::serde::to_js(&ctx, &manifest).map_err(|e| e.to_string())?;
            globals.set("manifest", manifest_js).map_err(|e| e.to_string())?;

            globals
                .set("__aero_btoa", ctx.function(|s: String| -> String {
                    use base64::{engine::general_purpose::STANDARD as B64, Engine};
                    B64.encode(s.as_bytes())
                }).map_err(|e| e.to_string())?)
                .map_err(|e| e.to_string())?;
            globals
                .set("__aero_atob", ctx.function(|s: String| -> String {
                    use base64::{engine::general_purpose::STANDARD as B64, Engine};
                    String::from_utf8_lossy(&B64.decode(s).unwrap_or_default()).to_string()
                }).map_err(|e| e.to_string())?)
                .map_err(|e| e.to_string())?;

            let _: Value = ctx.eval(BRIDGE_JS).map_err(|e| e.to_string())?;
            let _: Value = ctx.eval(js_source).map_err(|e| format!("plugin load: {e}"))?;
            Ok(())
        })?;

        Ok(Self { manifest, runtime, context })
    }

    /// Call `getHome` / `search` / `load` / `loadStreams` and return the
    /// parsed envelope. `arg` is the query/url for search/load/loadStreams.
    pub fn call(&self, function: &str, arg: Option<&str>) -> PluginResult {
        let result = self.context.with(|ctx| -> Result<JsonValue, String> {
            let globals = ctx.globals();
            let func: Function = globals.get(function).map_err(|e| e.to_string())?;
            globals.set("__aero_result", Value::new_null(ctx.clone())).map_err(|e| e.to_string())?;
            let cb_ctx = ctx.clone();
            let cb = ctx.function(move |v: Value| -> Result<(), String> {
                let json: JsonValue = rquickjs::serde::from_js(&cb_ctx, v).map_err(|e| e.to_string())?;
                let js = rquickjs::serde::to_js(&cb_ctx, &json).map_err(|e| e.to_string())?;
                cb_ctx.globals().set("__aero_result", js).map_err(|e| e.to_string())?;
                Ok(())
            }).map_err(|e| e.to_string())?;
            match arg {
                Some(a) => { func.call((a, cb)).map_err(|e| e.to_string())?; }
                None => { func.call((cb,)).map_err(|e| e.to_string())?; }
            }
            let captured: Value = globals.get("__aero_result").map_err(|e| e.to_string())?;
            rquickjs::serde::from_js(&ctx, captured).map_err(|e| e.to_string())
        });
        match result {
            Ok(v) => serde_json::from_value(v).unwrap_or_else(|_| PluginResult::err("PARSE", "invalid plugin result")),
            Err(e) => PluginResult::err("RUNTIME", &e),
        }
    }
}

/// Unpack a `.sky` file (zip) into `(plugin.json, plugin.js)`.
pub fn unpack_sky(bytes: &[u8]) -> Result<(PluginManifest, String), String> {
    use std::io::Read;
    let mut zip = zip::ZipArchive::new(std::io::Cursor::new(bytes)).map_err(|e| e.to_string())?;
    let mut manifest_json = String::new();
    let mut js = String::new();
    for i in 0..zip.len() {
        let mut file = zip.by_index(i).map_err(|e| e.to_string())?;
        let name = file.name().to_string();
        if name.ends_with("plugin.json") {
            file.read_to_string(&mut manifest_json).map_err(|e| e.to_string())?;
        } else if name.ends_with("plugin.js") {
            file.read_to_string(&mut js).map_err(|e| e.to_string())?;
        }
    }
    if manifest_json.is_empty() || js.is_empty() {
        return Err("invalid .sky: missing plugin.json or plugin.js".into());
    }
    let manifest: PluginManifest = serde_json::from_str(&manifest_json).map_err(|e| e.to_string())?;
    Ok((manifest, js))
}

/// Convenience: build a host from raw `.sky` bytes.
pub fn host_from_sky(bytes: &[u8]) -> Result<PluginHost, String> {
    let (manifest, js) = unpack_sky(bytes)?;
    PluginHost::new(manifest, &js)
}

pub fn version() -> String {
    env!("CARGO_PKG_VERSION").to_string()
}

pub fn bridge_info() -> JsonValue {
    json!({
        "core": version(),
        "functions": ["getHome", "search", "load", "loadStreams"],
        "globals": ["manifest", "http_get", "http_post", "http_parallel",
                    "parse_html", "crypto", "getAndUnpack", "solveCaptcha",
                    "btoa", "atob", "MultimediaItem", "Episode", "StreamResult"]
    })
}
