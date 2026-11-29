//! M3U8 (HLS) parsing — master playlists → quality variants.

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct HlsVariant {
    pub url: String,
    pub bandwidth: i64,
    pub width: i64,
    pub height: i64,
    pub label: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
pub struct HlsMaster {
    pub is_master: bool,
    pub variants: Vec<HlsVariant>,
    pub duration: f64,
}

fn resolve(base: &str, rel: &str) -> String {
    if rel.starts_with("http://") || rel.starts_with("https://") {
        return rel.to_string();
    }
    if let Ok(u) = url::Url::parse(base) {
        if let Ok(joined) = u.join(rel) {
            return joined.to_string();
        }
    }
    rel.to_string()
}

pub fn parse_m3u8(playlist_url: &str, content: &str) -> HlsMaster {
    let mut master = HlsMaster::default();
    let mut pending: Option<HlsVariant> = None;
    for line in content.lines() {
        let line = line.trim();
        if line.starts_with("#EXT-X-STREAM-INF") {
            master.is_master = true;
            let mut v = HlsVariant::default();
            for part in line.split(',').skip(1) {
                let kv: Vec<&str> = part.split('=').collect();
                if kv.len() != 2 {
                    continue;
                }
                let (k, val) = (kv[0].trim(), kv[1].trim().trim_matches('"'));
                match k {
                    "BANDWIDTH" => v.bandwidth = val.parse().unwrap_or(0),
                    "RESOLUTION" => {
                        let dims: Vec<&str> = val.split('x').collect();
                        if dims.len() == 2 {
                            v.width = dims[0].parse().unwrap_or(0);
                            v.height = dims[1].parse().unwrap_or(0);
                        }
                    }
                    _ => {}
                }
            }
            if v.height > 0 {
                v.label = format!("{}p", v.height);
            } else if v.bandwidth > 0 {
                v.label = format!("{} kbps", v.bandwidth / 1000);
            } else {
                v.label = "Auto".to_string();
            }
            pending = Some(v);
        } else if line.starts_with("#EXTINF") {
            if let Some(d) = line.split(':').nth(1).and_then(|s| s.split(',').next()) {
                master.duration += d.trim().parse::<f64>().unwrap_or(0.0);
            }
        } else if !line.is_empty() && !line.starts_with('#') {
            if let Some(mut v) = pending.take() {
                v.url = resolve(playlist_url, line);
                master.variants.push(v);
            }
        }
    }
    master
}
