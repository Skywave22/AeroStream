/// Dart mirrors of the SkyStream Gen-2 plugin schemas.
/// JSON shapes match `rust/aerostream_core/src/models.rs` exactly.

class PluginDomain {
  const PluginDomain({required this.name, required this.url});
  final String name;
  final String url;
  factory PluginDomain.fromJson(Map<String, dynamic> j) =>
      PluginDomain(name: j['name'] ?? '', url: j['url'] ?? '');
  Map<String, dynamic> toJson() => {'name': name, 'url': url};
}

class PluginProviderEntry {
  const PluginProviderEntry({required this.id, required this.name, this.baseUrl});
  final String id;
  final String name;
  final String? baseUrl;
  factory PluginProviderEntry.fromJson(Map<String, dynamic> j) => PluginProviderEntry(
        id: j['id'] ?? '',
        name: j['name'] ?? '',
        baseUrl: j['baseUrl'],
      );
}

class PluginManifest {
  const PluginManifest({
    required this.packageName,
    required this.name,
    this.version = 0,
    this.baseUrl = '',
    this.description = '',
    this.authors = const [],
    this.languages = const [],
    this.categories = const [],
    this.domains = const [],
    this.providers = const [],
    this.iconUrl,
    this.url,
  });

  final String packageName;
  final String name;
  final int version;
  final String baseUrl;
  final String description;
  final List<String> authors;
  final List<String> languages;
  final List<String> categories;
  final List<PluginDomain> domains;
  final List<PluginProviderEntry> providers;
  final String? iconUrl;
  final String? url;

  factory PluginManifest.fromJson(Map<String, dynamic> j) => PluginManifest(
        packageName: j['packageName'] ?? '',
        name: j['name'] ?? '',
        version: (j['version'] as num?)?.toInt() ?? 0,
        baseUrl: j['baseUrl'] ?? '',
        description: j['description'] ?? '',
        authors: List<String>.from(j['authors'] ?? const []),
        languages: List<String>.from(j['languages'] ?? const []),
        categories: List<String>.from(j['categories'] ?? const []),
        domains: (j['domains'] as List? ?? const [])
            .map((e) => PluginDomain.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        providers: (j['providers'] as List? ?? const [])
            .map((e) => PluginProviderEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        iconUrl: j['iconUrl'],
        url: j['url'],
      );
}

class RepoManifest {
  const RepoManifest({
    required this.name,
    this.packageName = '',
    this.description = '',
    this.manifestVersion = 0,
    this.pluginLists = const [],
  });
  final String name;
  final String packageName;
  final String description;
  final int manifestVersion;
  final List<String> pluginLists;
  factory RepoManifest.fromJson(Map<String, dynamic> j) => RepoManifest(
        name: j['name'] ?? '',
        packageName: j['packageName'] ?? '',
        description: j['description'] ?? '',
        manifestVersion: (j['manifestVersion'] as num?)?.toInt() ?? 0,
        pluginLists: List<String>.from(j['pluginLists'] ?? const []),
      );
}

class MultimediaItem {
  const MultimediaItem({
    required this.title,
    required this.url,
    this.posterUrl = '',
    this.type = 'movie',
    this.bannerUrl = '',
    this.logoUrl = '',
    this.description = '',
    this.episodes = const [],
    this.year = 0,
    this.score = 0,
    this.duration = 0,
    this.status = '',
    this.contentRating = '',
    this.isAdult = false,
    this.provider = '',
  });

  final String title;
  final String url;
  final String posterUrl;
  final String type;
  final String bannerUrl;
  final String logoUrl;
  final String description;
  final List<Episode> episodes;
  final int year;
  final double score;
  final int duration;
  final String status;
  final String contentRating;
  final bool isAdult;
  final String provider;

  factory MultimediaItem.fromJson(Map<String, dynamic> j) => MultimediaItem(
        title: j['title'] ?? '',
        url: j['url'] ?? '',
        posterUrl: j['posterUrl'] ?? '',
        type: j['type'] ?? 'movie',
        bannerUrl: j['bannerUrl'] ?? '',
        logoUrl: j['logoUrl'] ?? '',
        description: j['description'] ?? '',
        episodes: (j['episodes'] as List? ?? const [])
            .map((e) => Episode.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        year: (j['year'] as num?)?.toInt() ?? 0,
        score: (j['score'] as num?)?.toDouble() ?? 0,
        duration: (j['duration'] as num?)?.toInt() ?? 0,
        status: j['status'] ?? '',
        contentRating: j['contentRating'] ?? '',
        isAdult: j['isAdult'] ?? false,
      );

  MultimediaItem copyWithProvider(String p) => MultimediaItem(
        title: title, url: url, posterUrl: posterUrl, type: type,
        bannerUrl: bannerUrl, logoUrl: logoUrl, description: description,
        episodes: episodes, year: year, score: score, duration: duration,
        status: status, contentRating: contentRating, isAdult: isAdult,
        provider: p,
      );
}

class Episode {
  const Episode({
    required this.name,
    required this.url,
    this.season = 0,
    this.episode = 0,
    this.description = '',
    this.posterUrl = '',
    this.rating = 0,
    this.runtime = 0,
    this.airDate = '',
    this.dubStatus = 'none',
  });
  final String name;
  final String url;
  final int season;
  final int episode;
  final String description;
  final String posterUrl;
  final double rating;
  final int runtime;
  final String airDate;
  final String dubStatus;

  factory Episode.fromJson(Map<String, dynamic> j) => Episode(
        name: j['name'] ?? '',
        url: j['url'] ?? '',
        season: (j['season'] as num?)?.toInt() ?? 0,
        episode: (j['episode'] as num?)?.toInt() ?? 0,
        description: j['description'] ?? '',
        posterUrl: j['posterUrl'] ?? '',
        rating: (j['rating'] as num?)?.toDouble() ?? 0,
        runtime: (j['runtime'] as num?)?.toInt() ?? 0,
        airDate: j['airDate'] ?? '',
        dubStatus: j['dubStatus'] ?? 'none',
      );
}

class StreamResult {
  const StreamResult({
    required this.url,
    this.source = 'Auto',
    this.quality = '',
    this.headers = const {},
  });
  final String url;
  final String source;
  final String quality;
  final Map<String, String> headers;

  factory StreamResult.fromJson(Map<String, dynamic> j) => StreamResult(
        url: j['url'] ?? '',
        source: j['source'] ?? 'Auto',
        quality: '${j['quality'] ?? ''}',
        headers: Map<String, String>.from(j['headers'] ?? const {}),
      );
}

/// Envelope returned by every plugin function.
class PluginResult<T> {
  const PluginResult({required this.success, this.data, this.errorCode = '', this.message = ''});
  final bool success;
  final T? data;
  final String errorCode;
  final String message;
}
