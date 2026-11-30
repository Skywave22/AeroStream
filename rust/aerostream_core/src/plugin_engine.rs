//! QuickJS plugin host — SkyStream Gen-2 compatible JS bridge.
//!
//! Each plugin runs in its own QuickJS context with the bridge globals
//! (`manifest`, `http_get`, `parse_html`, `parseHtml`, `crypto`, timers, …)
//! and the data classes (`MultimediaItem`, `Episode`, `StreamResult`, …).
//!
//! Plugin functions are invoked by name through `__aero_invoke`, which
//! mirrors SkyStream's `js_engine_worker._invoke` (JSON-array args, a
//! trailing callback, promise `.then(cb).catch`, first callback wins).
//! Rust pumps the event loop: drain promise jobs → check
//! `__aero_result_json` → sleep until the next JS timer → fire due timers,
//! until a result appears or the deadline passes.

use std::cell::RefCell;
use std::collections::HashMap;
use std::sync::atomic::{AtomicU32, Ordering};
use std::time::{Duration, Instant};

use rquickjs::{Context, Function, Runtime, Value};
use serde_json::{json, Value as JsonValue};

use crate::models::{PluginManifest, PluginResult};

/// Bridge runtime installed into every plugin context before `plugin.js`.
/// Rust-backed helpers (`__aero_*`) are registered first by `PluginHost::new`.
const BRIDGE_JS: &str = r##"
(function () {
  // ── Data classes (SkyStream Gen-2 schemas) ─────────────────────────────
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

  // ── console (SkyStream forwards to its talker; we no-op) ──────────────
  var noop = function () {};
  globalThis.console = { log: noop, info: noop, warn: noop, error: noop, debug: noop };

  // ── manifest (JSON string injected by Rust) ───────────────────────────
  try { globalThis.manifest = JSON.parse(__aero_manifest_json); }
  catch (e) { globalThis.manifest = {}; }

  // ── base64 (Rust-backed; utf8 semantics like the mock SDK) ────────────
  globalThis.btoa = function (s) { return __aero_btoa(String(s)); };
  globalThis.atob = function (s) { return __aero_atob(String(s)); };

  // ── URL polyfill (ported verbatim from SkyStream js_engine_worker) ────
  globalThis.URL = class URL {
    constructor(url, base) {
      this.href = url;
      if (base) {
        if (!url.startsWith('http')) {
          var b = new URL(base);
          this.href = url.startsWith('/')
            ? b.origin + url
            : b.origin + b.pathname.substring(0, b.pathname.lastIndexOf('/') + 1) + url;
        }
      }
      var m = this.href.match(/^([^:/?#]+:)?(\/\/([^/?#]*))?([^?#]*)?(\?([^#]*))?(#(.*))?/);
      if (!m) throw new Error("Invalid URL");
      this.protocol = m[1] || ""; this.host = m[3] || "";
      this.pathname = m[4] || "/"; this.search = m[5] || ""; this.hash = m[7] || "";
      var hp = this.host.split(':');
      this.hostname = hp[0]; this.port = hp[1] || "";
      this.origin = this.protocol + "//" + this.host;
    }
    toString() { return this.href; }
  };

  // ── header flattening: top-level strings merged with `headers.headers` ─
  function flattenHeaders(h) {
    var out = {};
    if (!h || typeof h !== 'object') return out;
    var k;
    for (k in h) {
      if (k === 'headers') continue;
      var v = h[k];
      if (typeof v === 'string' || typeof v === 'number') out[k] = String(v);
    }
    if (h.headers && typeof h.headers === 'object') {
      for (k in h.headers) {
        var w = h.headers[k];
        if (typeof w === 'string' || typeof w === 'number') out[k] = String(w);
      }
    }
    return out;
  }

  function httpError(e) {
    return { status: 0, statusCode: 0, body: String(e), headers: {} };
  }

  // ── HTTP (synchronous Rust core wrapped in real Promises) ─────────────
  globalThis.http_get = function (url, headers, cb) {
    var res;
    try {
      res = JSON.parse(__aero_http_get_sync(String(url), JSON.stringify(flattenHeaders(headers))));
    } catch (e) { res = httpError(e); }
    var p = Promise.resolve(res);
    if (typeof cb === 'function') p = p.then(function (r) { cb(r); return r; });
    return p;
  };
  globalThis.http_post = function (url, headers, body, cb) {
    // SkyStream style: http_post(url, { body, headers })
    if ((body === undefined || body === null || body === '') && headers &&
        typeof headers === 'object' &&
        (headers.body !== undefined || headers.headers !== undefined)) {
      body = headers.body;
      headers = headers.headers;
    }
    var res;
    try {
      res = JSON.parse(__aero_http_post_sync(
        String(url), JSON.stringify(flattenHeaders(headers)),
        body === undefined || body === null ? '' : String(body)));
    } catch (e) { res = httpError(e); }
    var p = Promise.resolve(res);
    if (typeof cb === 'function') p = p.then(function (r) { cb(r); return r; });
    return p;
  };
  globalThis.http_parallel = function (requests) {
    try {
      var arr = [];
      if (requests && typeof requests.length === 'number') {
        for (var i = 0; i < requests.length; i++) {
          var r = requests[i] || {};
          arr.push({
            method: r.method ? String(r.method) : 'GET',
            url: String(r.url || ''),
            headers: flattenHeaders(r.headers),
            body: r.body === undefined || r.body === null ? '' : String(r.body)
          });
        }
      }
      return Promise.resolve(JSON.parse(__aero_http_parallel_sync(JSON.stringify(arr))));
    } catch (e) { return Promise.resolve([]); }
  };

  // ── HTML: array form (documented `parse_html` bridge global) ──────────
  globalThis.parse_html = function (html, selector, attr) {
    try {
      return Promise.resolve(JSON.parse(__aero_parse_html_sync(
        String(html == null ? '' : html),
        String(selector == null ? '' : selector),
        attr == null ? '' : String(attr))));
    } catch (e) { return Promise.resolve([]); }
  };

  // ── HTML: DOM form (SkyStream `parseHtml`), querySelector backed by ────
  //      Rust/scraper. Nodes carry a document id + DFS index.
  function __AeroNode(docId, index, data) {
    this.docId = docId;
    this.index = index;
    this.data = data || {};
    this.textContent = this.data.textContent || '';
    this.innerHTML = this.data.innerHTML || '';
    this.outerHTML = this.data.outerHTML || '';
    this.tagName = this.data.tagName || '';
  }
  Object.defineProperty(__AeroNode.prototype, 'className', {
    get: function () { return (this.data.attributes && this.data.attributes['class']) || ''; }
  });
  Object.defineProperty(__AeroNode.prototype, 'body', {
    get: function () { return this.querySelector('body'); }
  });
  __AeroNode.prototype.getAttribute = function (name) {
    var a = this.data.attributes;
    if (a && Object.prototype.hasOwnProperty.call(a, String(name))) return a[String(name)];
    return null;
  };
  __AeroNode.prototype.querySelector = function (q) {
    var res = JSON.parse(__aero_dom_query(String(this.docId), String(this.index), String(q), '0'));
    return res ? new __AeroNode(this.docId, res.i, res) : null;
  };
  __AeroNode.prototype.querySelectorAll = function (q) {
    var arr = JSON.parse(__aero_dom_query(String(this.docId), String(this.index), String(q), '1'));
    var out = [];
    if (arr && typeof arr.length === 'number') {
      for (var i = 0; i < arr.length; i++) out.push(new __AeroNode(this.docId, arr[i].i, arr[i]));
    }
    return out;
  };
  globalThis.parseHtml = function (html) {
    var id = __aero_dom_parse(String(html == null ? '' : html));
    return Promise.resolve(new __AeroNode(id, -1, {
      textContent: '', innerHTML: '', outerHTML: '', tagName: '#document', attributes: {}
    }));
  };

  // ── crypto (sync like the mock SDK; `await` works too) ────────────────
  globalThis.crypto = {
    decryptAES: function (data, key, iv, options) {
      var mode = (options && options.mode) ? String(options.mode) : 'cbc';
      return __aero_decrypt_aes(String(data), String(key), String(iv), mode);
    },
    pbkdf2: function (password, salt, iterations, keyLength) {
      return __aero_pbkdf2(String(password), String(salt),
        String(iterations == null ? 10000 : iterations),
        String(keyLength == null ? 32 : keyLength));
    }
  };

  // ── P.A.C.K.E.R. unpacker (ported from SkyStream js_unpacker.dart) ────
  function __unbaseFactory(radix) {
    var alphabet62 = '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
    var alphabet95 = " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~";
    var alphabet = null;
    if (radix > 36) {
      if (radix < 62) alphabet = alphabet62.substring(0, radix);
      else if (radix >= 63 && radix <= 94) alphabet = alphabet95.substring(0, radix);
      else if (radix === 62) alphabet = alphabet62;
      else if (radix === 95) alphabet = alphabet95;
    }
    var dict = null;
    if (alphabet) {
      dict = {};
      for (var i = 0; i < alphabet.length; i++) dict[alphabet.charAt(i)] = i;
    }
    return function (str) {
      if (dict === null) {
        // Dart int.parse(str, radix:) is strict: every char must be a digit.
        if (str.length === 0) throw new Error('empty');
        var n = 0;
        for (var j = 0; j < str.length; j++) {
          var c = str.charCodeAt(j);
          var d = -1;
          if (c >= 48 && c <= 57) d = c - 48;
          else if (c >= 97 && c <= 122) d = c - 87;
          else if (c >= 65 && c <= 90) d = c - 55;
          if (d < 0 || d >= radix) throw new Error('bad digit');
          n = n * radix + d;
        }
        return n;
      }
      var ret = 0;
      var tmp = str.split('').reverse().join('');
      for (var k = 0; k < tmp.length; k++) {
        ret += Math.pow(radix, k) * (dict[tmp.charAt(k)] || 0);
      }
      return ret;
    };
  }
  globalThis.getAndUnpack = function (source) {
    var src = String(source);
    try {
      if (!/eval\(function\(p,a,c,k,e,[rd]/.test(src.replace(/ /g, ''))) return src;
      var m = /\}\s*\('([\s\S]*)',\s*([\s\S]*?),\s*(\d+),\s*'([\s\S]*?)'\.split\('\|'\)/.exec(src);
      if (!m) return src;
      var payload = m[1].replace(/\\'/g, "'");
      var radix = parseInt(m[2], 10); if (isNaN(radix)) radix = 36;
      var count = parseInt(m[3], 10); if (isNaN(count)) count = 0;
      var symtab = m[4].split('|');
      if (symtab.length !== count) return src;
      var unbase = __unbaseFactory(radix);
      return payload.replace(/\b[a-zA-Z0-9_]+\b/g, function (word) {
        var x = unbase(word); // may throw → outer catch → original source
        if (x >= 0 && x < symtab.length) {
          var v = symtab[x];
          if (v != null && v !== '') return v;
        }
        return word;
      });
    } catch (e) { return src; }
  };

  // ── captcha stub (no captcha UI yet; mock SDK parity) ─────────────────
  globalThis.solveCaptcha = function (siteKey, url) {
    return Promise.resolve('mock_token');
  };

  // ── settings registration (stored for a future settings UI) ───────────
  globalThis.registerSettings = function (schema) {
    globalThis.__aero_settings = schema;
  };

  // ── timers (Rust pumps these between job drains) ──────────────────────
  var __timers = {};
  var __timerSeq = 1;
  globalThis.setTimeout = function (fn, ms) {
    var id = __timerSeq++;
    __timers[id] = { fn: fn, due: Date.now() + (Number(ms) || 0), every: -1 };
    return id;
  };
  globalThis.setInterval = function (fn, ms) {
    var id = __timerSeq++;
    var iv = Number(ms) || 0; if (iv < 1) iv = 1;
    __timers[id] = { fn: fn, due: Date.now() + iv, every: iv };
    return id;
  };
  globalThis.clearTimeout = function (id) { delete __timers[id]; };
  globalThis.clearInterval = function (id) { delete __timers[id]; };
  globalThis.__aero_next_timer = function () {
    var now = Date.now(), best = -1;
    for (var id in __timers) {
      var d = __timers[id].due - now;
      if (d < 0) d = 0;
      if (best < 0 || d < best) best = d;
    }
    return best;
  };
  globalThis.__aero_run_timers = function () {
    var now = Date.now();
    for (var id in __timers) {
      var t = __timers[id];
      if (t.due <= now) {
        if (t.every < 0) delete __timers[id];
        else t.due = now + t.every;
        try { t.fn(); } catch (e) {}
      }
    }
  };

  // ── invoke (mirrors SkyStream js_engine_worker `_invoke`) ─────────────
  //   fn lookup on globalThis, args = JSON array + trailing cb,
  //   promise → .then(cb).catch(err), sync non-undefined → cb,
  //   first dispatch wins. Result lands in __aero_result_json.
  globalThis.__aero_invoke = function (fnName, argsJson) {
    var dispatched = false;
    function dispatch(value) {
      if (dispatched) return;
      dispatched = true;
      try {
        globalThis.__aero_result_json =
          JSON.stringify(value === undefined ? null : value);
      } catch (e) {
        globalThis.__aero_result_json = JSON.stringify(
          { success: false, errorCode: 'ENC', message: String(e) });
      }
    }
    function dispatchError(err) {
      if (dispatched) return;
      dispatched = true;
      globalThis.__aero_result_json = JSON.stringify(
        { success: false, errorCode: 'JS', message: String(err) });
    }
    try {
      var fn = globalThis[fnName];
      if (typeof fn !== 'function' && fnName.indexOf('.') >= 0) {
        var parts = fnName.split('.');
        var target = globalThis;
        for (var i = 0; i < parts.length; i++) {
          target = target == null ? undefined : target[parts[i]];
        }
        fn = target;
      }
      if (typeof fn !== 'function') throw 'Function ' + fnName + ' not found';
      var args = JSON.parse(argsJson);
      args.push(dispatch);
      var res = fn.apply(null, args);
      if (res && (typeof res.then === 'function' || res instanceof Promise)) {
        res.then(function (value) { if (value !== undefined) dispatch(value); }, function (err) { dispatchError(err); });
      } else if (res !== undefined) {
        dispatch(res);
      }
    } catch (e) {
      dispatchError(e);
    }
  };
})();
"##;

/// A loaded plugin: manifest + JS source + runtime handle.
pub struct PluginHost {
    pub manifest: PluginManifest,
    runtime: Runtime,
    context: Context,
}

/// Register one Rust-backed helper on `globals`.
macro_rules! reg_fn {
    ($globals:expr, $ctx:expr, $name:expr, $f:expr) => {{
        let f = Function::new($ctx.clone(), $f).map_err(|e| e.to_string())?;
        $globals.set($name, f).map_err(|e| e.to_string())?;
    }};
}

// ── DOM registry (parseHtml → scraper-backed querySelector) ──────────────
// Each `parseHtml(html)` call stores a parsed document here; nodes address
// elements by pre-order DFS index so nested querySelector stays stable.

thread_local! {
    static DOM_DOCS: RefCell<Vec<(u32, scraper::Html)>> = RefCell::new(Vec::new());
}
static DOM_SEQ: AtomicU32 = AtomicU32::new(1);

// QuickJS invokes these synchronous HTTP bridges on the calling thread.
// Retain only a few host/status summaries, never URLs, headers, or bodies.
thread_local! {
    static HTTP_FAILURES: RefCell<Vec<String>> = RefCell::new(Vec::new());
}
fn record_http_failure(response: &crate::http::HttpResponse) {
    let challenged = response.body.contains("cf-chl-") || response.body.contains("challenge-platform/");
    if response.status != 0 && response.status < 400 && !challenged { return; }
    let host = url::Url::parse(&response.final_url).ok()
        .and_then(|u| u.host_str().map(str::to_owned)).unwrap_or_else(|| "provider".into());
    let detail = if challenged { "security challenge".to_owned() }
        else if response.status == 0 { "connection failed or timed out".to_owned() }
        else { format!("HTTP {}", response.status) };
    HTTP_FAILURES.with(|failures| {
        let mut failures = failures.borrow_mut();
        let entry = format!("{host}: {detail}");
        if failures.len() < 4 && !failures.contains(&entry) { failures.push(entry); }
    });
}
fn empty_plugin_data(data: &JsonValue) -> bool {
    match data {
        JsonValue::Null => true,
        JsonValue::Array(items) => items.is_empty(),
        JsonValue::Object(sections) => sections.is_empty() || sections.values().all(|v| v.as_array().is_some_and(|items| items.is_empty())),
        _ => false,
    }
}

fn dom_parse(html: &str) -> u32 {
    let id = DOM_SEQ.fetch_add(1, Ordering::Relaxed);
    let doc = scraper::Html::parse_document(html);
    DOM_DOCS.with(|docs| {
        let mut docs = docs.borrow_mut();
        if docs.len() >= 8 {
            docs.remove(0);
        }
        docs.push((id, doc));
    });
    id
}

fn node_json(el: scraper::ElementRef<'_>, index: usize) -> JsonValue {
    let attrs: serde_json::Map<String, JsonValue> = el
        .value()
        .attrs()
        .map(|(k, v)| (k.to_string(), JsonValue::String(v.to_string())))
        .collect();
    json!({
        "i": index,
        "textContent": el.text().collect::<Vec<_>>().join(""),
        "innerHTML": el.inner_html(),
        "outerHTML": el.html(),
        "tagName": el.value().name().to_uppercase(),
        "className": el.value().attr("class").unwrap_or(""),
        "attributes": attrs,
    })
}

fn dom_query(doc_id: &str, index: &str, query: &str, multi: &str) -> String {
    let want_multi = multi == "1";
    let fail = || if want_multi { "[]".to_string() } else { "null".to_string() };
    let id: u32 = match doc_id.parse() {
        Ok(v) => v,
        Err(_) => return fail(),
    };
    let idx: i64 = index.parse().unwrap_or(-1);
    let sel = match scraper::Selector::parse(query) {
        Ok(s) => s,
        Err(_) => return fail(),
    };
    DOM_DOCS.with(|docs| {
        let docs = docs.borrow();
        let doc = match docs.iter().find(|(i, _)| *i == id) {
            Some((_, d)) => d,
            None => return fail(),
        };
        let root = doc.root_element();
        // `descendent_elements` includes the root itself, in document order.
        let all: Vec<scraper::ElementRef> = root.descendent_elements().collect();
        let scope = if idx < 0 {
            None // document level
        } else {
            match all.get(idx as usize) {
                Some(&el) => Some(el),
                None => return fail(), // stale index — never fall back to root
            }
        };
        let matched: Vec<scraper::ElementRef> = match scope {
            None => doc.select(&sel).collect(),
            Some(el) => el.select(&sel).collect(), // descendants only, like the DOM
        };
        let index_of = |target: scraper::ElementRef| all.iter().position(|&e| e == target);
        if want_multi {
            let mut out = Vec::new();
            for m in matched {
                if let Some(i) = index_of(m) {
                    out.push(node_json(m, i));
                }
            }
            serde_json::to_string(&out).unwrap_or_else(|_| "[]".to_string())
        } else {
            for m in matched {
                if let Some(i) = index_of(m) {
                    return serde_json::to_string(&node_json(m, i))
                        .unwrap_or_else(|_| "null".to_string());
                }
            }
            fail()
        }
    })
}

impl PluginHost {
    /// Create a host for `js_source` with `manifest` injected as `manifest`.
    pub fn new(manifest: PluginManifest, js_source: &str) -> Result<Self, String> {
        let runtime = Runtime::new().map_err(|e| e.to_string())?;
        let context = Context::full(&runtime).map_err(|e| e.to_string())?;

        context.with(|ctx| -> Result<(), String> {
            let globals = ctx.globals();

            // Manifest as a JSON string — parsed by BRIDGE_JS (no rquickjs serde).
            let manifest_json = serde_json::to_string(&manifest).map_err(|e| e.to_string())?;
            globals
                .set("__aero_manifest_json", manifest_json)
                .map_err(|e| e.to_string())?;

            reg_fn!(globals, ctx, "__aero_btoa", |s: String| -> String {
                use base64::{engine::general_purpose::STANDARD as B64, Engine};
                B64.encode(s.as_bytes())
            });
            reg_fn!(globals, ctx, "__aero_atob", |s: String| -> String {
                use base64::{engine::general_purpose::STANDARD as B64, Engine};
                String::from_utf8_lossy(&B64.decode(s.trim()).unwrap_or_default()).to_string()
            });

            reg_fn!(globals, ctx, "__aero_http_get_sync",
                |url: String, headers_json: String| -> String {
                    let headers: HashMap<String, String> =
                        serde_json::from_str(&headers_json).unwrap_or_default();
                    let resp = crate::http::block_on(crate::http::http_get(&url, &headers));
                    record_http_failure(&resp);
                    serde_json::to_string(&resp).unwrap_or_else(|_| "{}".to_string())
                });
            reg_fn!(globals, ctx, "__aero_http_post_sync",
                |url: String, headers_json: String, body: String| -> String {
                    let headers: HashMap<String, String> =
                        serde_json::from_str(&headers_json).unwrap_or_default();
                    let resp = crate::http::block_on(crate::http::http_post(&url, &headers, &body));
                    record_http_failure(&resp);
                    serde_json::to_string(&resp).unwrap_or_else(|_| "{}".to_string())
                });
            reg_fn!(globals, ctx, "__aero_http_parallel_sync",
                |requests_json: String| -> String {
                    let reqs: Vec<crate::http::ParallelRequest> =
                        serde_json::from_str(&requests_json).unwrap_or_default();
                    let resps = crate::http::block_on(crate::http::http_parallel(&reqs));
                    for resp in &resps { record_http_failure(resp); }
                    serde_json::to_string(&resps).unwrap_or_else(|_| "[]".to_string())
                });

            reg_fn!(globals, ctx, "__aero_parse_html_sync",
                |html: String, selector: String, attr: String| -> String {
                    let m = crate::html::parse_html(
                        &html,
                        &selector,
                        if attr.is_empty() { None } else { Some(attr.as_str()) },
                    );
                    serde_json::to_string(&m).unwrap_or_else(|_| "[]".to_string())
                });
            reg_fn!(globals, ctx, "__aero_dom_parse", |html: String| -> u32 {
                dom_parse(&html)
            });
            reg_fn!(globals, ctx, "__aero_dom_query",
                |doc_id: String, index: String, query: String, multi: String| -> String {
                    dom_query(&doc_id, &index, &query, &multi)
                });

            reg_fn!(globals, ctx, "__aero_decrypt_aes",
                |data: String, key: String, iv: String, mode: String| -> String {
                    if !mode.is_empty() && !mode.eq_ignore_ascii_case("cbc") {
                        return String::new();
                    }
                    crate::crypto::decrypt_aes_cbc(&data, &key, &iv)
                });
            reg_fn!(globals, ctx, "__aero_pbkdf2",
                |password: String, salt: String, iterations: String, key_length: String| -> String {
                    let iters: u32 = iterations.parse().unwrap_or(10_000);
                    let len: usize = key_length.parse().unwrap_or(32);
                    crate::crypto::pbkdf2(&password, &salt, iters, len)
                });

            let describe_error = |e: rquickjs::Error| {
                if matches!(e, rquickjs::Error::Exception) {
                    ctx.catch().as_exception().and_then(|ex| ex.message())
                        .unwrap_or_else(|| "JavaScript exception".to_owned())
                } else { e.to_string() }
            };
            let _: Value = ctx.eval(BRIDGE_JS).map_err(&describe_error)?;
            // Capture classic top-level function/const exports as well as plugins
            // which explicitly assign globalThis (as current SkyStream plugins do).
            let wrapped = format!(r#"(function() {{
{js_source}
;for (const [name, fn] of Object.entries({{
  getHome: typeof getHome !== 'undefined' ? getHome : globalThis.getHome,
  search: typeof search !== 'undefined' ? search : globalThis.search,
  load: typeof load !== 'undefined' ? load : globalThis.load,
  loadStreams: typeof loadStreams !== 'undefined' ? loadStreams : globalThis.loadStreams
}})) if (typeof fn === 'function') globalThis[name] = fn;
}})();"#);
            let _: Value = ctx.eval(wrapped).map_err(|e| format!("plugin load: {}", describe_error(e)))?;
            Ok(())
        })?;

        Ok(Self { manifest, runtime, context })
    }

    /// Call `getHome` / `search` / `load` / `loadStreams` and return the
    /// parsed envelope. `arg` is the query/url for search/load/loadStreams.
    pub fn call(&self, function: &str, arg: Option<&str>) -> PluginResult {
        HTTP_FAILURES.with(|failures| failures.borrow_mut().clear());
        let result = self.context.with(|ctx| -> Result<JsonValue, String> {
            let globals = ctx.globals();
            globals
                .set("__aero_result_json", "")
                .map_err(|e| e.to_string())?;

            let invoke: Function = globals
                .get("__aero_invoke")
                .map_err(|e| e.to_string())?;
            let args_json = match arg {
                Some(a) => serde_json::to_string(&vec![a]).map_err(|e| e.to_string())?,
                None => "[]".to_string(),
            };
            let _: Value = invoke
                .call((function.to_string(), args_json))
                .map_err(|e| e.to_string())?;

            let deadline = Instant::now() + Duration::from_secs(90);
            loop {
                // Drain every pending promise job / microtask.
                while ctx.execute_pending_job() {}

                let raw: String = globals
                    .get("__aero_result_json")
                    .map_err(|e| e.to_string())?;
                if !raw.is_empty() {
                    return Ok(serde_json::from_str(&raw)
                        .map_err(|e| format!("bad plugin result: {e}"))?);
                }

                let next_fn: Function = globals
                    .get("__aero_next_timer")
                    .map_err(|e| e.to_string())?;
                let delay: f64 = next_fn.call(()).map_err(|e| e.to_string())?;
                if !(delay >= 0.0) {
                    // No jobs, no result, no timers: nothing can ever happen.
                    return Err("plugin finished without invoking callback".into());
                }
                let remaining = deadline.saturating_duration_since(Instant::now());
                if remaining.is_zero() {
                    return Err("plugin call timed out".into());
                }
                let sleep_ms = (delay as u64).min(remaining.as_millis() as u64);
                if sleep_ms > 0 {
                    std::thread::sleep(Duration::from_millis(sleep_ms));
                }
                let run_fn: Function = globals
                    .get("__aero_run_timers")
                    .map_err(|e| e.to_string())?;
                let _: Value = run_fn.call(()).map_err(|e| e.to_string())?;
            }
        });

        let parsed = match result {
            Ok(v) => {
                // Plugin error style: { success:false, error:"msg" } → message.
                let mut v = v;
                if let Some(obj) = v.as_object_mut() {
                    if let Some(err) = obj.get("error").cloned() {
                        if !obj.contains_key("message") {
                            obj.insert("message".into(), err);
                        }
                        obj.remove("error");
                    }
                }
                match serde_json::from_value::<PluginResult>(v.clone()) {
                    Ok(p) => p,
                    Err(_) => {
                        if v.is_null() {
                            PluginResult::err("JS", "plugin returned no result")
                        } else if v.get("success").is_some() {
                            PluginResult::err("PARSE", "invalid plugin result envelope")
                        } else {
                            // cb() received raw data instead of an envelope.
                            PluginResult::ok(v)
                        }
                    }
                }
            }
            Err(e) => PluginResult::err("RUNTIME", &e),
        };
        // Many providers swallow HTTP errors and return a successful empty
        // result. Show the reason rather than pretending nothing went wrong.
        if parsed.success && matches!(function, "getHome" | "search" | "loadStreams")
            && parsed.data.as_ref().is_none_or(empty_plugin_data) {
            let failures = HTTP_FAILURES.with(|f| f.borrow().join("; "));
            if !failures.is_empty() {
                return PluginResult::err("NETWORK", &format!(
                    "The provider returned no content after network failures ({failures}). Check your connection, provider availability, or site restrictions, then retry."
                ));
            }
        }
        parsed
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
                    "parse_html", "parseHtml", "crypto", "getAndUnpack",
                    "solveCaptcha", "registerSettings", "setTimeout",
                    "setInterval", "btoa", "atob", "URL",
                    "MultimediaItem", "Episode", "StreamResult"]
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::{Read, Write};
    use std::net::TcpListener;

    fn manifest(base_url: String) -> PluginManifest {
        PluginManifest { package_name: "test.fixture".into(), name: "Fixture".into(), version: 1, base_url, ..Default::default() }
    }

    #[test]
    fn callback_and_promise_plugins_execute() {
        let host = PluginHost::new(manifest("https://example.test".into()), r#"
          async function getHome(cb) {
            await Promise.resolve();
            cb({success:true, data:{Trending:[new MultimediaItem({title:'Example',url:manifest.baseUrl})]}});
          }
          const search = async (q) => ({success:true, data:[{title:q,url:'https://example.test'}]});
          function load(url, cb) { setTimeout(() => cb({success:true,data:{title:'Details',url}}), 1); }
          function loadStreams(url, cb) { cb({success:true,data:[new StreamResult({url,headers:{Referer:'test'}})]}); }
        "#).expect("bridge and plugin compile");
        let home = host.call("getHome", None);
        assert!(home.success, "{}", home.message);
        assert_eq!(home.data.unwrap()["Trending"][0]["url"], "https://example.test");
        assert_eq!(host.call("search", Some("hello")).data.unwrap()[0]["title"], "hello");
        assert_eq!(host.call("load", Some("https://example.test/movie")).data.unwrap()["title"], "Details");
        assert_eq!(host.call("loadStreams", Some("https://example.test/video.m3u8")).data.unwrap()[0]["headers"]["Referer"], "test");
    }

    #[test]
    fn skystream_style_http_and_global_exports() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let base = format!("http://{}", listener.local_addr().unwrap());
        let server = std::thread::spawn(move || {
            let (mut stream, _) = listener.accept().unwrap();
            let mut request = [0; 8192];
            let n = stream.read(&mut request).unwrap();
            let req = String::from_utf8_lossy(&request[..n]).to_lowercase();
            assert!(req.contains("x-fixture: yes"), "{req}");
            let body = r#"{"status":"ok","data":{"movies":[{"title":"Mock Movie","url":"https://example.test/movies/mock"}]}}"#;
            write!(stream, "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}", body.len(), body).unwrap();
        });
        let host = PluginHost::new(manifest(base), r#"
          (function() {
            async function getHome(cb) {
              const res = await http_get(manifest.baseUrl + '/api/v2/list_movies.json', {headers:{'X-Fixture':'yes'}});
              const json = JSON.parse(res.body);
              cb({success:true,data:{'Latest Movies':json.data.movies.map(m => new MultimediaItem(m))}});
            }
            globalThis.getHome = getHome;
          })();
        "#).expect("bridge and plugin compile");
        let home = host.call("getHome", None);
        assert!(home.success, "{}", home.message);
        assert_eq!(home.data.unwrap()["Latest Movies"][0]["title"], "Mock Movie");
        server.join().unwrap();
    }

    #[test]
    fn invalid_and_missing_functions_return_errors() {
        let host = PluginHost::new(manifest(String::new()), "function search(q, cb) { cb({success:false,errorCode:'OFFLINE',message:'offline'}); }").unwrap();
        assert_eq!(host.call("search", Some("x")).message, "offline");
        assert!(!host.call("getHome", None).success);
    }

    #[test]
    fn dom_queries_are_scoped_to_the_element() {
        let host = PluginHost::new(manifest(String::new()), r#"
          async function getHome(cb) {
            const doc = await parseHtml('<div class="card"><a href="/movie"><span>One</span></a></div><div class="card"><a href="/two">Two</a></div>');
            const cards = doc.querySelectorAll('.card');
            cb({success:true, data:cards.map(card => ({
              title:card.querySelector('a').textContent,
              url:card.querySelector('a').getAttribute('href')
            }))});
          }
        "#).unwrap();
        let result = host.call("getHome", None);
        assert!(result.success, "{}", result.message);
        let data = result.data.unwrap();
        assert_eq!(data[0]["title"], "One");
        assert_eq!(data[0]["url"], "/movie");
        assert_eq!(data[1]["title"], "Two");
    }

    #[test]
    fn empty_results_report_hidden_http_failures_without_masking_content() {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let base = format!("http://{}", listener.local_addr().unwrap());
        let server = std::thread::spawn(move || {
            for _ in 0..2 {
                let (mut stream, _) = listener.accept().unwrap();
                let mut request = [0; 8192];
                let _ = stream.read(&mut request).unwrap();
                write!(stream, "HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\nConnection: close\r\n\r\n").unwrap();
            }
        });
        let host = PluginHost::new(manifest(base), r#"
          async function getHome(cb) { await http_get(manifest.baseUrl); cb({success:true, data:{}}); }
          async function search(q, cb) { await http_get(manifest.baseUrl); cb({success:true, data:[{title:'OK',url:'ok'}]}); }
        "#).unwrap();
        let empty = host.call("getHome", None);
        assert!(!empty.success);
        assert_eq!(empty.error_code, "NETWORK");
        assert!(empty.message.contains("HTTP 403"));
        assert!(host.call("search", Some("x")).success);
        server.join().unwrap();
    }

    /// CI downloads the official release archive pinned to a commit. All HTTP
    /// responses are local fixtures; no third-party site is contacted.
    #[test]
    fn official_yts_archive_home_search_and_details() {
        let path = match std::env::var("AERO_TEST_YTS_SKY") {
            Ok(path) => path,
            Err(_) => return, // The CI job provides the pinned archive.
        };
        let bytes = std::fs::read(path).unwrap();
        let (mut manifest, script) = unpack_sky(&bytes).unwrap();
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let base = format!("http://{}", listener.local_addr().unwrap());
        manifest.base_url = base.clone();
        let movie_url = format!("{base}/movies/mock-2024");
        let body = json!({"status":"ok", "data":{"movies":[{
            "title":"Mock Movie", "url":movie_url, "slug":"mock-2024", "year":2024, "rating":8
        }]}}).to_string();
        let server = std::thread::spawn(move || {
            for _ in 0..6 {
                let (mut stream, _) = listener.accept().unwrap();
                let mut request = [0; 8192];
                let _ = stream.read(&mut request).unwrap();
                write!(stream, "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}", body.len(), body).unwrap();
            }
        });
        let host = PluginHost::new(manifest, &script).expect("load official plugin");
        let home = host.call("getHome", None);
        assert!(home.success, "home: {}", home.message);
        assert_eq!(home.data.unwrap()["Latest Movies"][0]["title"], "Mock Movie");
        let search = host.call("search", Some("mock"));
        assert!(search.success, "search: {}", search.message);
        assert_eq!(search.data.unwrap()[0]["title"], "Mock Movie");
        let details = host.call("load", Some(&format!("{base}/movies/mock-2024")));
        assert!(details.success, "details: {}", details.message);
        assert_eq!(details.data.unwrap()["episodes"][0]["name"], "Full Movie");
        server.join().unwrap();
    }

}
