import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AniTag {
  const AniTag(this.name, this.rank);
  final String name;
  final int rank;
}

class AniMedia {
  AniMedia({
    required this.id,
    required this.title,
    this.english,
    this.romaji,
    this.native,
    this.synonyms = const [],
    this.cover,
    this.coverColor,
    this.banner,
    this.description,
    this.genres = const [],
    this.tags = const [],
    this.meanScore,
    this.popularity,
    this.chapters,
    this.volumes,
    this.year,
    this.status,
    this.format,
    this.country,
    this.isAdult = false,
    this.authors = const [],
  });

  final int id;
  final String title;
  final String? english, romaji, native;
  final List<String> synonyms;
  final String? cover, coverColor, banner, description;
  final List<String> genres;
  final List<AniTag> tags;
  final int? meanScore, popularity, chapters, volumes, year;
  final String? status, format, country;
  final bool isAdult;
  final List<String> authors;

  /// Every name the manga might be listed under on a source, best first.
  List<String> get searchTitles => {
        if (english != null) english!,
        if (romaji != null) romaji!,
        title,
        ...synonyms.where((s) => RegExp(r'^[\x00-\x7F]+$').hasMatch(s)),
      }.where((s) => s.trim().isNotEmpty).toList();

  factory AniMedia.fromJson(Map<String, dynamic> j) {
    final t = (j['title'] as Map?) ?? const {};
    final cover = (j['coverImage'] as Map?) ?? const {};
    final staff = ((j['staff'] as Map?)?['edges'] as List?) ?? const [];
    return AniMedia(
      id: j['id'] as int,
      title: (t['userPreferred'] ?? t['romaji'] ?? t['english'] ?? '?') as String,
      english: t['english'] as String?,
      romaji: t['romaji'] as String?,
      native: t['native'] as String?,
      synonyms: ((j['synonyms'] as List?) ?? const []).cast<String>(),
      cover: (cover['extraLarge'] ?? cover['large']) as String?,
      coverColor: cover['color'] as String?,
      banner: j['bannerImage'] as String?,
      description: _cleanDescription(j['description'] as String?),
      genres: ((j['genres'] as List?) ?? const []).cast<String>(),
      tags: ((j['tags'] as List?) ?? const [])
          .where((tag) => tag['isMediaSpoiler'] != true)
          .map((tag) => AniTag(tag['name'] as String, (tag['rank'] as int?) ?? 50))
          .toList(),
      meanScore: j['meanScore'] as int?,
      popularity: j['popularity'] as int?,
      chapters: j['chapters'] as int?,
      volumes: j['volumes'] as int?,
      year: (j['startDate'] as Map?)?['year'] as int?,
      status: j['status'] as String?,
      format: j['format'] as String?,
      country: j['countryOfOrigin'] as String?,
      isAdult: j['isAdult'] as bool? ?? false,
      authors: staff
          .where((e) => (e['role'] as String? ?? '').contains('Story') || (e['role'] as String? ?? '').contains('Art'))
          .map((e) => (e['node']?['name']?['full'] as String?) ?? '')
          .where((n) => n.isNotEmpty)
          .toSet()
          .toList(),
    );
  }

  /// Same shape as the API, so [AniMedia.fromJson] reads it back (cached recommendations).
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': {'userPreferred': title, 'romaji': romaji, 'english': english, 'native': native},
        'synonyms': synonyms,
        'coverImage': {'extraLarge': cover, 'color': coverColor},
        'bannerImage': banner,
        'genres': genres,
        'tags': [for (final t in tags) {'name': t.name, 'rank': t.rank}],
        'meanScore': meanScore,
        'popularity': popularity,
        'chapters': chapters,
        'volumes': volumes,
        'startDate': {'year': year},
        'status': status,
        'format': format,
        'countryOfOrigin': country,
        'isAdult': isAdult,
      };

  static String? _cleanDescription(String? s) {
    if (s == null) return null;
    return s
        .replaceAll(RegExp(r'<br\s*/?>'), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&quot;', '"')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', '\'')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .replaceAll(RegExp(r'\(Source:[^)]*\)'), '')
        .trim();
  }
}

class AniEntry {
  AniEntry({required this.media, required this.status, required this.score, required this.progress, required this.updated});

  final AniMedia media;
  final String status; // CURRENT, PLANNING, COMPLETED, DROPPED, PAUSED, REPEATING
  final int score; // 0–100, 0 = not scored
  final int progress;
  final DateTime updated;

  /// Kept on the device, so the app opens on the last known list without waiting for AniList.
  Map<String, dynamic> toJson() =>
      {'media': media.toJson(), 'status': status, 'score': score, 'progress': progress, 'updated': updated.millisecondsSinceEpoch};

  factory AniEntry.fromJson(Map<String, dynamic> j) => AniEntry(
        media: AniMedia.fromJson(j['media'] as Map<String, dynamic>),
        status: j['status'] as String,
        score: j['score'] as int? ?? 0,
        progress: j['progress'] as int? ?? 0,
        updated: DateTime.fromMillisecondsSinceEpoch(j['updated'] as int? ?? 0),
      );
}

class AniUser {
  AniUser({
    required this.id,
    required this.name,
    this.avatar,
    this.banner,
    this.count = 0,
    this.chaptersRead = 0,
    this.volumesRead = 0,
    this.meanScore = 0,
  });

  final int id;
  final String name;
  final String? avatar, banner;
  final int count, chaptersRead, volumesRead;
  final double meanScore;

  factory AniUser.fromJson(Map<String, dynamic> j) {
    final stats = (j['statistics']?['manga'] as Map?) ?? const {};
    return AniUser(
      id: j['id'] as int,
      name: j['name'] as String,
      avatar: j['avatar']?['large'] as String?,
      banner: j['bannerImage'] as String?,
      count: stats['count'] as int? ?? 0,
      chaptersRead: stats['chaptersRead'] as int? ?? 0,
      volumesRead: stats['volumesRead'] as int? ?? 0,
      meanScore: (stats['meanScore'] as num?)?.toDouble() ?? 0,
    );
  }

  /// Same shape as the API, so [AniUser.fromJson] reads it back.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'avatar': {'large': avatar},
        'bannerImage': banner,
        'statistics': {
          'manga': {'count': count, 'chaptersRead': chaptersRead, 'volumesRead': volumesRead, 'meanScore': meanScore},
        },
      };
}

class AniListError implements Exception {
  AniListError(this.message, [this.status]);
  final String message;
  final int? status;

  @override
  String toString() => 'AniList: $message';
}

const mediaFragment = '''
fragment M on Media {
  id title { userPreferred romaji english native } synonyms
  coverImage { extraLarge large color } bannerImage genres
  tags { name rank isMediaSpoiler }
  meanScore popularity chapters volumes status format countryOfOrigin isAdult startDate { year }
}
''';

const _userFields = 'id name avatar { large } bannerImage statistics { manga { count chaptersRead volumesRead meanScore } }';

/// Shares AniList's budget (30 requests/min) between the screens. What the user is looking
/// at (search, home, a manga page) always goes first; background work (recommendations)
/// waits for a free slot and never spends the last requests of the minute.
class _Gate {
  static const _maxActive = 3;
  static const _maxBackground = 2;
  static const _limit = 30;
  static const _reserve = 10; // kept for the screen in front

  static int _active = 0, _activeBackground = 0;
  static int _remaining = _limit;
  static DateTime _resetAt = DateTime.fromMillisecondsSinceEpoch(0);
  static final _front = Queue<Completer<void>>();
  static final _back = Queue<Completer<void>>();
  static Timer? _wake;

  static int get _budget => DateTime.now().isAfter(_resetAt) ? _limit : _remaining;

  static Future<void> enter({required bool background}) {
    final c = Completer<void>();
    (background ? _back : _front).add(c);
    _pump();
    return c.future;
  }

  static void leave({required bool background}) {
    _active--;
    if (background) _activeBackground--;
    _pump();
  }

  /// Reads what AniList says is left of the minute's budget.
  static void note(http.Response res) {
    final remaining = int.tryParse(res.headers['x-ratelimit-remaining'] ?? '');
    if (remaining != null) _remaining = remaining;
    final reset = int.tryParse(res.headers['x-ratelimit-reset'] ?? '');
    _resetAt = reset != null ? DateTime.fromMillisecondsSinceEpoch(reset * 1000) : DateTime.now().add(const Duration(seconds: 60));
  }

  static void limited(Duration wait) {
    _remaining = 0;
    _resetAt = DateTime.now().add(wait);
  }

  static void _pump() {
    while (_active < _maxActive) {
      if (_front.isNotEmpty) {
        _active++;
        _remaining--;
        _front.removeFirst().complete();
      } else if (_back.isNotEmpty && _activeBackground < _maxBackground && _budget > _reserve) {
        _active++;
        _activeBackground++;
        _remaining--;
        _back.removeFirst().complete();
      } else {
        break;
      }
    }
    // Background work held back for budget: try again once the minute is over.
    if (_back.isNotEmpty && _activeBackground == 0 && _wake == null) {
      final wait = _resetAt.difference(DateTime.now()) + const Duration(seconds: 1);
      _wake = Timer(wait < const Duration(seconds: 1) ? const Duration(seconds: 1) : wait, () {
        _wake = null;
        _pump();
      });
    }
  }
}

/// AniList GraphQL API. Rate limit is tight (30 requests/min), so callers batch
/// with aliases, requests go through [_Gate], and each one has a time limit:
/// a slow or silent network ends in an error the screen can show, never an endless spinner.
class AniList {
  AniList([this.token, this.background = false]);

  static const endpoint = 'https://graphql.anilist.co';
  static final _client = http.Client();
  final String? token;

  /// Background work (recommendations) yields to what is on screen.
  final bool background;

  static Map<String, dynamic> _parse(Uint8List bytes) => jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

  /// Big answers (lists, recommendation pools) are decoded off the UI thread, so screens stay smooth.
  static Future<Map<String, dynamic>> _decode(Uint8List bytes) =>
      bytes.length > 48 * 1024 ? compute(_parse, bytes) : Future.value(_parse(bytes));

  /// The app's AniList clients (public IDs, "implicit grant": no secret in the app).
  /// One per return address, as AniList allows a single redirect URL per client:
  /// the tablet app comes back through `densetsureading://auth`, the website through its own page.
  static const appClientId = '55950';
  static const webClientId = String.fromEnvironment('ANILIST_WEB_ID', defaultValue: '');
  static const appCallbackScheme = 'densetsureading';

  static String authorizeUrl(String clientId) =>
      'https://anilist.co/api/v2/oauth/authorize?client_id=$clientId&response_type=token';

  Future<Map<String, dynamic>> query(String query, [Map<String, dynamic> variables = const {}]) async {
    final payload = jsonEncode({'query': query, 'variables': variables});
    for (var attempt = 0;; attempt++) {
      final last = attempt >= 1;
      await _Gate.enter(background: background);
      http.Response res;
      try {
        res = await _client
            .post(
              Uri.parse(endpoint),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                if (token != null) 'Authorization': 'Bearer $token',
              },
              body: payload,
            )
            .timeout(Duration(seconds: background ? 40 : 20));
        _Gate.note(res);
      } on TimeoutException {
        if (!last) continue;
        throw AniListError('timeout');
      } on http.ClientException catch (e) {
        if (!last) {
          await Future<void>.delayed(const Duration(seconds: 2));
          continue;
        }
        throw AniListError(e.message);
      } finally {
        _Gate.leave(background: background);
      }
      if (res.statusCode == 429) {
        final wait = Duration(seconds: (int.tryParse(res.headers['retry-after'] ?? '') ?? 30).clamp(1, 60));
        _Gate.limited(wait);
        if (last) throw AniListError('rate limited', 429);
        await Future<void>.delayed(wait);
        continue;
      }
      if (res.statusCode >= 500 && !last) {
        await Future<void>.delayed(const Duration(seconds: 2));
        continue;
      }
      final Map<String, dynamic> body;
      try {
        body = await _decode(res.bodyBytes);
      } on FormatException {
        throw AniListError('HTTP ${res.statusCode}', res.statusCode);
      }
      final errors = body['errors'] as List?;
      if (res.statusCode >= 400 || (errors != null && errors.isNotEmpty && body['data'] == null)) {
        final msg = errors?.isNotEmpty == true ? errors!.first['message'] as String? : null;
        throw AniListError(msg ?? 'HTTP ${res.statusCode}', res.statusCode);
      }
      return (body['data'] as Map<String, dynamic>?) ?? const {};
    }
  }

  Future<AniUser> viewer() async => AniUser.fromJson((await query('query { Viewer { $_userFields } }'))['Viewer']);

  Future<AniUser?> userByName(String name) async {
    try {
      final data = await query(r'query($n: String) { User(name: $n) { ' + _userFields + ' } }', {'n': name});
      final u = data['User'];
      return u == null ? null : AniUser.fromJson(u as Map<String, dynamic>);
    } on AniListError catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<List<AniEntry>> mangaList(int userId) async {
    final data = await query(
      r'query($id: Int) { MediaListCollection(userId: $id, type: MANGA) { lists { entries { status score(format: POINT_100) progress updatedAt media { ...M } } } } }' +
          mediaFragment,
      {'id': userId},
    );
    final lists = (data['MediaListCollection']?['lists'] as List?) ?? const [];
    final seen = <int>{};
    final out = <AniEntry>[];
    for (final l in lists) {
      for (final e in (l['entries'] as List? ?? const [])) {
        final media = AniMedia.fromJson(e['media'] as Map<String, dynamic>);
        if (!seen.add(media.id)) continue;
        out.add(AniEntry(
          media: media,
          status: e['status'] as String,
          score: (e['score'] as num?)?.round() ?? 0,
          progress: e['progress'] as int? ?? 0,
          updated: DateTime.fromMillisecondsSinceEpoch(((e['updatedAt'] as int?) ?? 0) * 1000),
        ));
      }
    }
    out.sort((a, b) => b.updated.compareTo(a.updated));
    return out;
  }

  Future<AniMedia> media(int id) async {
    final data = await query(
      r'query($id: Int) { Media(id: $id) { ...M description(asHtml: false) staff(perPage: 4, sort: RELEVANCE) { edges { role node { name { full } } } } } }' +
          mediaFragment,
      {'id': id},
    );
    return AniMedia.fromJson(data['Media'] as Map<String, dynamic>);
  }

  Future<List<AniMedia>> searchManga(String q, {int perPage = 8}) async {
    final data = await query(
      r'query($q: String, $n: Int) { Page(perPage: $n) { media(search: $q, type: MANGA, format_not: NOVEL, sort: SEARCH_MATCH) { ...M } } }' +
          mediaFragment,
      {'q': q, 'n': perPage},
    );
    return ((data['Page']?['media'] as List?) ?? const [])
        .map((m) => AniMedia.fromJson(m as Map<String, dynamic>))
        .toList();
  }

  /// The whole AniList manga catalogue, by name and/or filters (null = not filtered).
  /// Returns one page of results and whether there are more.
  Future<(List<AniMedia>, bool)> browse({
    int page = 1,
    int perPage = 30,
    String? search,
    String? status,
    List<String> genres = const [],
    String? tag,
    String? country,
    String? format,
    int? minScore,
    int? yearFrom,
    int? yearTo,
    String sort = 'POPULARITY_DESC',
  }) async {
    final q = search?.trim();
    final data = await query(
      r'query($page: Int, $n: Int, $search: String, $status: MediaStatus, $genres: [String], $tag: String, '
              r'$country: CountryCode, $formats: [MediaFormat], $score: Int, $from: FuzzyDateInt, $to: FuzzyDateInt, $sort: [MediaSort]) '
              r'{ Page(page: $page, perPage: $n) { pageInfo { hasNextPage } media(type: MANGA, isAdult: false, search: $search, '
              r'status: $status, genre_in: $genres, tag: $tag, countryOfOrigin: $country, format_in: $formats, '
              r'averageScore_greater: $score, startDate_greater: $from, startDate_lesser: $to, sort: $sort) { ...M } } }' +
          mediaFragment,
      {
        'page': page,
        'n': perPage,
        if (q != null && q.isNotEmpty) 'search': q,
        'status': ?status,
        if (genres.isNotEmpty) 'genres': genres,
        'tag': ?tag,
        'country': ?country,
        'formats': format != null ? [format] : const ['MANGA', 'ONE_SHOT'],
        if (minScore != null) 'score': minScore - 1,
        if (yearFrom != null) 'from': yearFrom * 10000,
        if (yearTo != null) 'to': (yearTo + 1) * 10000,
        // A typed name ranks by closeness first, then by the chosen order.
        'sort': [if (q != null && q.isNotEmpty) 'SEARCH_MATCH', sort],
      },
    );
    final p = data['Page'] as Map<String, dynamic>?;
    final items = ((p?['media'] as List?) ?? const []).map((m) => AniMedia.fromJson(m as Map<String, dynamic>)).toList();
    return (items, p?['pageInfo']?['hasNextPage'] as bool? ?? false);
  }

  /// Main character of a manga (name and picture), for the home page portrait.
  Future<(String, String)?> mainCharacter(int mediaId) async {
    final data = await query(
      r'query($id: Int) { Media(id: $id) { characters(role: MAIN, perPage: 1, sort: FAVOURITES_DESC) { nodes { name { full } image { large } } } } }',
      {'id': mediaId},
    );
    final nodes = (data['Media']?['characters']?['nodes'] as List?) ?? const [];
    if (nodes.isEmpty) return null;
    final image = nodes.first['image']?['large'] as String?;
    return image == null ? null : (nodes.first['name']?['full'] as String? ?? '', image);
  }

  Future<void> saveEntry(int mediaId, {String? status, int? progress}) async {
    await query(
      r'mutation($id: Int, $s: MediaListStatus, $p: Int) { SaveMediaListEntry(mediaId: $id, status: $s, progress: $p) { id } }',
      {'id': mediaId, 'p': progress, 's': status},
    );
  }
}
