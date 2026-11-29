# AeroStream Plugin Guide (SkyStream Gen-2 compatible)

A plugin is a folder (or `.sky` zip) containing:

```
my-plugin/
  plugin.json
  plugin.js
```

## plugin.json

```json
{
  "packageName": "com.example.myplugin",
  "name": "My Plugin",
  "version": 1,
  "baseUrl": "https://example.com",
  "description": "What it provides",
  "authors": ["YourName"],
  "languages": ["en"],
  "categories": ["Movie", "TvSeries"],
  "domains": [
    { "name": "example.com", "url": "https://example.com" },
    { "name": "mirror.example.com", "url": "https://mirror.example.com" }
  ]
}
```

- `domains[]` — mirror selector in plugin settings; the choice is injected
  as `manifest.baseUrl`. No JS changes needed.
- `providers[]` — one JS, many feeds. Static entries inject
  `manifest.baseUrl`; entries without `baseUrl` inject `manifest.providerId`
  for dynamic resolution. Cannot be combined with `domains`.

## plugin.js — the four functions

```javascript
(function () {
  async function getHome(cb) {
    cb({ success: true, data: { "Trending": [/* MultimediaItem */] } });
  }
  async function search(query, cb) {
    cb({ success: true, data: [/* MultimediaItem */] });
  }
  function load(url, cb) {
    cb({ success: true, data: { /* MultimediaItem with episodes */ } });
  }
  async function loadStreams(url, cb) {
    cb({ success: true, data: [/* StreamResult */] });
  }
  globalThis.getHome = getHome;
  globalThis.search = search;
  globalThis.load = load;
  globalThis.loadStreams = loadStreams;
})();
```

Category `"Trending"` becomes the hero carousel; every other category is a
horizontal rail. Without `"Trending"`, the first category is used.

## Bridge globals

`manifest`, `http_get(url, headers, cb)`, `http_post(url, headers, body, cb)`,
`http_parallel(requests)`, `parse_html(html, selector, attr)`,
`crypto.decryptAES(data, key, iv, opts)`, `getAndUnpack(js)`,
`solveCaptcha(siteKey, url)`, `setTimeout/clearTimeout/setInterval/clearInterval`,
`btoa/atob`, classes `MultimediaItem`, `Episode`, `StreamResult`, `Actor`,
`Trailer`, `NextAiring`.

## Repository

`repo.json`:

```json
{
  "name": "My Repo",
  "packageName": "com.example.repo",
  "manifestVersion": 1,
  "pluginLists": ["https://example.com/plugins.json"]
}
```

`plugins.json` is an array of manifests plus a `url` per plugin pointing at
its `.sky` file. Users add the repo from Extensions → Add repository.
