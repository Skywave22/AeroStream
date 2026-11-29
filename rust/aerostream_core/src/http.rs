//! HTTP client shared by the plugin host and the app.

use std::collections::HashMap;
use std::sync::OnceLock;
use std::time::Duration;

use reqwest::header::{HeaderMap, HeaderName, HeaderValue};
use serde::{Deserialize, Serialize};

pub const BROWSER_UA: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36";

fn client() -> &'static reqwest::Client {
    static CLIENT: OnceLock<reqwest::Client> = OnceLock::new();
    CLIENT.get_or_init(|| {
        reqwest::Client::builder()
            .user_agent(BROWSER_UA)
            .timeout(Duration::from_secs(30))
            .redirect(reqwest::redirect::Policy::limited(10))
            .build()
            .expect("reqwest client")
    })
}

/// Drive a future to completion on a dedicated multi-thread runtime.
///
/// Used by the synchronous plugin-host bridge: FRB runs plain functions on
/// its thread pool, where there is no tokio context of their own, and
/// reqwest needs one to do IO.
pub(crate) fn block_on<F: std::future::Future>(fut: F) -> F::Output {
    static RT: OnceLock<tokio::runtime::Runtime> = OnceLock::new();
    RT.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .enable_all()
            .build()
            .expect("tokio runtime")
    })
    .block_on(fut)
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct HttpResponse {
    pub status: i64,
    #[serde(rename = "statusCode")]
    pub status_code: i64,
    pub body: String,
    pub headers: HashMap<String, String>,
    /// Final URL after redirects (SkyStream parity: `res.finalUrl`).
    #[serde(rename = "finalUrl", default)]
    pub final_url: String,
}

fn to_header_map(headers: &HashMap<String, String>) -> HeaderMap {
    let mut map = HeaderMap::new();
    for (k, v) in headers {
        if let (Ok(name), Ok(value)) = (HeaderName::from_bytes(k.as_bytes()), HeaderValue::from_str(v)) {
            map.insert(name, value);
        }
    }
    map
}

async fn request(
    method: &str,
    url: &str,
    headers: &HashMap<String, String>,
    body: Option<String>,
) -> HttpResponse {
    let builder = client()
        .request(method.parse().unwrap_or(reqwest::Method::GET), url)
        .headers(to_header_map(headers));
    let builder = match body {
        Some(b) => builder.body(b),
        None => builder,
    };
    match builder.send().await {
        Ok(resp) => {
            let status = resp.status().as_u16() as i64;
            let final_url = resp.url().to_string();
            let mut hdrs = HashMap::new();
            for (k, v) in resp.headers() {
                hdrs.insert(k.to_string(), v.to_str().unwrap_or("").to_string());
            }
            let body = resp.text().await.unwrap_or_default();
            HttpResponse { status, status_code: status, body, headers: hdrs, final_url }
        }
        Err(e) => HttpResponse {
            status: 0,
            status_code: 0,
            body: e.to_string(),
            headers: HashMap::new(),
            final_url: url.to_string(),
        },
    }
}

pub async fn http_get(url: &str, headers: &HashMap<String, String>) -> HttpResponse {
    request("GET", url, headers, None).await
}

pub async fn http_post(url: &str, headers: &HashMap<String, String>, body: &str) -> HttpResponse {
    request("POST", url, headers, Some(body.to_string())).await
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct ParallelRequest {
    #[serde(default)]
    pub method: String,
    pub url: String,
    #[serde(default)]
    pub headers: HashMap<String, String>,
    #[serde(default)]
    pub body: String,
}

pub async fn http_parallel(requests: &[ParallelRequest]) -> Vec<HttpResponse> {
    let futs = requests.iter().map(|r| {
        let method = if r.method.is_empty() { "GET" } else { r.method.as_str() };
        request(method, &r.url, &r.headers, if r.body.is_empty() { None } else { Some(r.body.clone()) })
    });
    futures::future::join_all(futs).await
}
