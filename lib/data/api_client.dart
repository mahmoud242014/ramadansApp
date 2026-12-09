import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models.dart';

/// Every network call the app makes goes through this class, so phase 2 can
/// add authenticated calls in one place without touching any screen.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;

  /// The site's own error code when it sent one, e.g. UNIQUE_ID_TAKEN.
  final String? code;

  @override
  String toString() => message;
}

/// A response whose HTTP status is kept, for endpoints where 401 and 429 are
/// ordinary answers rather than failures (auth).
class ApiResponse {
  const ApiResponse(this.statusCode, this.body,
      [this.headers = const <String, String>{}]);

  final int statusCode;
  final dynamic body;

  /// Response headers, lower-cased by the http package. Only the playback
  /// client reads them, for the Retry-After the proxy sends with a 429.
  final Map<String, String> headers;

  bool get isOk => statusCode >= 200 && statusCode < 300;

  Map<String, dynamic> get map =>
      body is Map ? asMap(body) : <String, dynamic>{};
}

class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
      : _http = httpClient ?? http.Client(),
        _base = baseUrl ?? AppConfig.apiBase;

  final http.Client _http;
  final String _base;

  static const Map<String, String> _headers = <String, String>{
    'Accept': 'application/json',
    'User-Agent': AppConfig.userAgent,
  };

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('$_base/$path');
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: <String, String>{
      ...base.queryParameters,
      ...query,
    });
  }

  Future<dynamic> _getJson(
    String path, [
    Map<String, String>? query,
    String? token,
  ]) async {
    final uri = _uri(path, query);
    http.Response response;
    try {
      response = await _http.get(
        uri,
        headers: <String, String>{
          ..._headers,
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ).timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException('timeout: ${uri.path}');
    } catch (error) {
      throw ApiException('network: ${uri.path}');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('http ${response.statusCode}: ${uri.path}',
          statusCode: response.statusCode);
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw ApiException('bad json: ${uri.path}',
          statusCode: response.statusCode);
    }
  }

  /// GET that keeps the status and the decoded body, for endpoints where a
  /// refusal is an ordinary answer rather than a transport failure.
  Future<ApiResponse> getJson(
    String path, [
    Map<String, String>? query,
    String? token,
  ]) async {
    final uri = _uri(path, query);
    http.Response response;
    try {
      response = await _http.get(
        uri,
        headers: <String, String>{
          ..._headers,
          if (token != null && token.isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ).timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException('timeout: ${uri.path}');
    } catch (_) {
      throw ApiException('network: ${uri.path}');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    return ApiResponse(response.statusCode, decoded, response.headers);
  }

  /// POST JSON and hand back the status with the decoded body. Only transport
  /// failures throw; an error body is the caller's business.
  Future<ApiResponse> postJson(
    String path,
    Map<String, dynamic> payload, {
    String? token,
  }) async {
    final uri = _uri(path);
    http.Response response;
    try {
      response = await _http
          .post(
            uri,
            headers: <String, String>{
              ..._headers,
              'Content-Type': 'application/json',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
            body: jsonEncode(payload),
          )
          .timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException('timeout: ${uri.path}');
    } catch (_) {
      throw ApiException('network: ${uri.path}');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    return ApiResponse(response.statusCode, decoded);
  }

  /// POST a form body. /api/visitor.php reads $_POST only, so a JSON body
  /// arrives empty there and every field looks missing.
  Future<ApiResponse> postForm(
    String path,
    Map<String, String> fields, {
    Map<String, String>? query,
    String? token,
  }) async {
    final uri = _uri(path, query);
    http.Response response;
    try {
      response = await _http
          .post(
            uri,
            headers: <String, String>{
              ..._headers,
              'Content-Type': 'application/x-www-form-urlencoded',
              if (token != null && token.isNotEmpty)
                'Authorization': 'Bearer $token',
            },
            body: fields,
          )
          .timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException('timeout: ${uri.path}');
    } catch (_) {
      throw ApiException('network: ${uri.path}');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    return ApiResponse(response.statusCode, decoded);
  }

  /// Comments on a series or an episode. The list is public: no token needed.
  /// A token only adds the site's own hide settings, and posting needs one.
  Future<CommentsPage> fetchComments({
    int? seriesId,
    int? episodeId,
    int page = 1,
    int? afterId,
    String? token,
  }) async {
    if (seriesId == null && episodeId == null) {
      throw ApiException('comments need a series or an episode');
    }
    final query = <String, String>{'action': 'list', 'page': '$page'};
    if (seriesId != null) query['series_id'] = '$seriesId';
    if (episodeId != null) query['episode_id'] = '$episodeId';
    if (afterId != null) query['after_id'] = '$afterId';
    final data = await _getJson('app/comments.php', query, token);
    if (data is! Map) throw ApiException('unexpected comments payload');
    return CommentsPage.fromJson(asMap(data));
  }

  /// Posts a comment. Needs a token; the site answers with the created comment
  /// and pending:true until it is approved (unless auto-approve is on).
  Future<Comment> postComment({
    required String token,
    required String text,
    int? seriesId,
    int? episodeId,
  }) async {
    if (seriesId == null && episodeId == null) {
      throw ApiException('a comment needs a series or an episode');
    }
    final response = await postJson(
      'app/comments.php?action=add',
      <String, dynamic>{
        if (seriesId != null) 'series_id': seriesId,
        if (episodeId != null) 'episode_id': episodeId,
        'text': text,
      },
      token: token,
    );
    final body = response.map;
    if (body['success'] != true) {
      final error =
          body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
      throw ApiException(
        asString(
            error['message'], asString(body['message'], 'comment rejected')),
        statusCode: response.statusCode,
      );
    }
    final data = body['data'] is Map ? asMap(body['data']) : body;
    final created = data['comment'] is Map ? asMap(data['comment']) : data;
    return Comment.fromJson(created);
  }

  /// Deletes one of the visitor's own comments. The site answers 403 otherwise.
  Future<void> deleteComment({required String token, required int id}) async {
    final response = await postJson(
      'app/comments.php?action=delete',
      <String, dynamic>{'id': id},
      token: token,
    );
    if (response.isOk && response.map['success'] != false) return;
    final error = response.map['error'] is Map
        ? asMap(response.map['error'])
        : <String, dynamic>{};
    throw ApiException(
      asString(error['message'],
          asString(response.map['message'], 'could not delete comment')),
      statusCode: response.statusCode,
    );
  }

  /// DELETE and PATCH with a JSON body, for the endpoints that use them.
  Future<ApiResponse> _sendWith(
    String method,
    String path,
    Map<String, dynamic> payload, {
    String? token,
  }) async {
    final uri = _uri(path);
    http.Response response;
    final headers = <String, String>{
      ..._headers,
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    final body = jsonEncode(payload);
    try {
      response = await (method == 'DELETE'
              ? _http.delete(uri, headers: headers, body: body)
              : _http.patch(uri, headers: headers, body: body))
          .timeout(AppConfig.requestTimeout);
    } on TimeoutException {
      throw ApiException('timeout: ${uri.path}');
    } catch (_) {
      throw ApiException('network: ${uri.path}');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    return ApiResponse(response.statusCode, decoded);
  }

  Future<ApiResponse> deleteJson(String path, Map<String, dynamic> payload,
          {String? token}) =>
      _sendWith('DELETE', path, payload, token: token);

  Future<ApiResponse> patchJson(String path, Map<String, dynamic> payload,
          {String? token}) =>
      _sendWith('PATCH', path, payload, token: token);

  /// The visitor's saved series. Every call needs a token.
  Future<FavoritesPage> fetchFavorites({required String token}) async {
    final data = await _getJson('app/favorites.php', null, token);
    if (data is! Map) throw ApiException('unexpected favorites payload');
    return FavoritesPage.fromJson(asMap(data));
  }

  /// Saves a series. The site answers "added" or "already_favorite".
  Future<String> addFavorite(
      {required String token, required int seriesId}) async {
    final response = await postJson(
      'app/favorites.php',
      <String, dynamic>{'series_id': seriesId},
      token: token,
    );
    return _favoriteStatus(response, 'added');
  }

  /// Removes a series. The site answers "removed" or "not_favorite".
  Future<String> removeFavorite(
      {required String token, required int seriesId}) async {
    final response = await deleteJson(
      'app/favorites.php',
      <String, dynamic>{'series_id': seriesId},
      token: token,
    );
    return _favoriteStatus(response, 'removed');
  }

  String _favoriteStatus(ApiResponse response, String fallback) {
    final body = response.map;
    if (response.isOk && body['success'] != false) {
      final status = asString(body['status']);
      return status.isEmpty ? fallback : status;
    }
    final error =
        body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
    throw ApiException(
      asString(error['message'],
          asString(body['message'], 'favorites request failed')),
      statusCode: response.statusCode,
    );
  }

  /// The visitor's inbox. Every call needs a token. `muted` comes back with no
  /// items on purpose; that is a muted state, not an empty inbox.
  Future<NotificationsPage> fetchNotifications({
    required String token,
    int limit = 30,
    int? afterId,
  }) async {
    final data = await _getJson(
      'app/notifications.php',
      <String, String>{
        'limit': '$limit',
        if (afterId != null) 'after_id': '$afterId',
      },
      token,
    );
    if (data is! Map) throw ApiException('unexpected notifications payload');
    return NotificationsPage.fromJson(asMap(data));
  }

  /// The unread count on its own, for the badge.
  Future<UnreadState> fetchUnread({required String token}) async {
    final data = await _getJson(
      'app/notifications.php',
      <String, String>{'action': 'unread'},
      token,
    );
    if (data is! Map) throw ApiException('unexpected unread payload');
    return UnreadState.fromJson(asMap(data));
  }

  /// The visitor's own progress across every device, newest first. Needs a
  /// token: history is kept per visitor, so there is nothing to return without
  /// one.
  Future<List<HistoryEntry>> fetchHistory({required String token}) async {
    final data = await _getJson('app/history.php', null, token);
    final payload = data is Map
        ? (data['data'] ?? data['history'] ?? data['items'])
        : data;
    return asMapList(payload).map(HistoryEntry.fromJson).toList();
  }

  /// Counts a view and, when signed in, saves the playhead. The site accepts
  /// this without a token and simply saves nothing, so it is safe while signed
  /// out; a caller that does not care about the answer should swallow errors.
  Future<void> reportView({
    required int episodeId,
    required int positionSeconds,
    String? token,
  }) async {
    final response = await postJson(
      'app/views.php',
      <String, dynamic>{'episode_id': episodeId, 'position': positionSeconds},
      token: token,
    );
    if (!response.isOk) {
      throw ApiException('could not save progress',
          statusCode: response.statusCode);
    }
  }

  /// Marks notifications read, either the listed ids or everything.
  Future<void> markNotificationsRead({
    required String token,
    List<int>? ids,
    bool all = false,
  }) async {
    final response = await postJson(
      'app/notifications.php?action=read',
      all
          ? <String, dynamic>{'all': true}
          : <String, dynamic>{'ids': ids ?? const <int>[]},
      token: token,
    );
    final body = response.map;
    if (!response.isOk || body['success'] == false) {
      final error =
          body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
      throw ApiException(
        asString(error['message'], 'could not mark notifications read'),
        statusCode: response.statusCode,
      );
    }
  }

  /// Notification settings. Send only the switches that changed: the site's
  /// patch endpoint reads whichever fields are present.
  Future<void> updateNotificationSettings({
    required String token,
    bool? muteAll,
    bool? muteNewEpisodes,
    bool? muteGeneral,
    bool? unmute,
    int? minutes,
    String? muteUntil,
  }) async {
    final response = await patchJson(
      'app/notifications.php?action=settings',
      <String, dynamic>{
        if (muteAll != null) 'mute_all': muteAll,
        if (muteNewEpisodes != null) 'mute_new_episodes': muteNewEpisodes,
        if (muteGeneral != null) 'mute_general': muteGeneral,
        if (unmute != null) 'unmute': unmute,
        if (minutes != null) 'minutes': minutes,
        if (muteUntil != null) 'mute_until': muteUntil,
      },
      token: token,
    );
    final body = response.map;
    if (!response.isOk || body['success'] == false) {
      final error =
          body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
      throw ApiException(
        asString(error['message'], 'could not update notification settings'),
        statusCode: response.statusCode,
      );
    }
  }

  /// Multipart form post, for the visitor endpoints that take a file.
  /// visitor.php reads $_POST only, so every field travels as a form field.
  Future<ApiResponse> postMultipart(
    String path,
    Map<String, String> fields, {
    String fieldName = 'file',
    List<int>? fileBytes,
    String? filename,
  }) async {
    final request = http.MultipartRequest('POST', _uri(path))
      ..headers['Accept'] = 'application/json';
    fields.forEach((key, value) => request.fields[key] = value);
    if (fileBytes != null && fileBytes.isNotEmpty) {
      request.files.add(http.MultipartFile.fromBytes(
        fieldName,
        fileBytes,
        filename: filename ?? 'upload.jpg',
      ));
    }
    http.Response response;
    try {
      final streamed =
          await _http.send(request).timeout(AppConfig.uploadTimeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('timeout: ${request.url.path}');
    } catch (_) {
      throw ApiException('network: ${request.url.path}');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    return ApiResponse(response.statusCode, decoded);
  }

  /// The signed-in visitor's profile, with the badges the tab bar needs.
  Future<ProfileData> fetchProfile({required String token}) async {
    final data = await _getJson('app/profile.php', null, token);
    if (data is! Map) throw ApiException('unexpected profile payload');
    return ProfileData.fromJson(asMap(data));
  }

  /// Updates the fields the site accepts. Only the ones you pass are sent.
  Future<ProfileData> updateProfile({
    required String token,
    String? name,
    String? uniqueId,
    String? gender,
    String? instagram,
    String? whatsapp,
  }) async {
    final response = await patchJson(
      'app/profile.php',
      <String, dynamic>{
        if (name != null) 'name': name,
        if (uniqueId != null) 'unique_id': uniqueId,
        if (gender != null) 'gender': gender,
        if (instagram != null) 'instagram_user': instagram,
        if (whatsapp != null) 'whatsapp_number': whatsapp,
      },
      token: token,
    );
    final body = response.map;
    if (!response.isOk || body['success'] == false) {
      final error =
          body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
      throw ApiException(
        asString(error['message'], 'could not save your profile'),
        statusCode: response.statusCode,
        code: asString(error['code']).isEmpty ? null : asString(error['code']),
      );
    }
    return fetchProfile(token: token);
  }

  /// Changes the six-digit PIN. The site wants the old one and a confirmation.
  Future<void> changePin({
    required String token,
    required String oldPin,
    required String newPin,
    required String confirmPin,
  }) async {
    final response = await postJson(
      'app/profile.php?action=change_pin',
      <String, dynamic>{
        'old_pin': oldPin,
        'new_pin': newPin,
        'confirm_pin': confirmPin,
      },
      token: token,
    );
    final body = response.map;
    if (!response.isOk || body['success'] == false) {
      final error =
          body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
      throw ApiException(
        asString(error['message'], 'could not change your PIN'),
        statusCode: response.statusCode,
        code: asString(error['code']).isEmpty ? null : asString(error['code']),
      );
    }
  }

  /// Uploads an avatar as multipart (field `avatar`). The site returns a new
  /// URL every time, so the caller re-fetches the profile afterwards.
  Future<void> uploadAvatar({
    required String token,
    required List<int> bytes,
    required String filename,
  }) async {
    final request = http.MultipartRequest('POST', _uri('app/avatar.php'))
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json'
      ..files.add(
          http.MultipartFile.fromBytes('avatar', bytes, filename: filename));
    http.Response response;
    try {
      final streamed =
          await _http.send(request).timeout(AppConfig.uploadTimeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('timeout: avatar upload');
    } catch (_) {
      throw ApiException('network: avatar upload');
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      decoded = null;
    }
    final body = decoded is Map ? asMap(decoded) : <String, dynamic>{};
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        body['success'] == false) {
      final error =
          body['error'] is Map ? asMap(body['error']) : <String, dynamic>{};
      throw ApiException(
        asString(error['message'], 'could not upload the picture'),
        statusCode: response.statusCode,
      );
    }
  }

  /// The site's app config: version floor, force-update flag, feature switches.
  Future<AppConfigInfo> fetchAppConfig() async {
    final data = await _getJson('app/config.php');
    if (data is! Map) throw ApiException('unexpected config payload');
    return AppConfigInfo.fromJson(asMap(data));
  }

  /// Home bootstrap: site name, featured, series, categories, latest episodes.
  Future<HomeData> fetchHome() async {
    final data = await _getJson('app-home.php');
    if (data is! Map) throw ApiException('unexpected home payload');
    return HomeData.fromJson(asMap(data));
  }

  /// All episodes of one series (`?series_id=`), ordered by episode number.
  Future<List<Episode>> fetchSeriesEpisodes(int seriesId) async {
    final data = await _getJson(
        'get-series.php', <String, String>{'series_id': '$seriesId'});
    final payload = data is Map ? data['data'] : data;
    final episodes = asMapList(payload).map(Episode.fromJson).toList();
    episodes.sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
    return episodes;
  }

  /// Series plus its episodes (`?id=`, note the different parameter name).
  Future<SeriesDetail> fetchSeriesDetail(int seriesId) async {
    final data = await _getJson(
        'get-series-details.php', <String, String>{'id': '$seriesId'});
    final payload = data is Map ? data['data'] : null;
    if (payload is! Map) throw ApiException('unexpected series payload');
    final detail = SeriesDetail.fromJson(asMap(payload));
    final episodes = detail.episodes
      ..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
    return SeriesDetail(series: detail.series, episodes: episodes);
  }

  /// One episode by id.
  Future<Episode?> fetchEpisode(int episodeId) async {
    final data =
        await _getJson('get-series.php', <String, String>{'id': '$episodeId'});
    final payload = data is Map ? data['data'] : data;
    final list = asMapList(payload);
    if (list.isEmpty) return null;
    return Episode.fromJson(list.first);
  }

  /// The whole catalogue, paged and filterable (phase 1 Browse source).
  Future<CataloguePage> fetchCatalogue({
    String? category,
    String? sort,
    int page = 1,
    int perPage = 20,
  }) async {
    final query = <String, String>{'page': '$page', 'per_page': '$perPage'};
    if (category != null && category.trim().isNotEmpty) {
      query['category'] = category.trim();
    }
    if (sort != null && sort.trim().isNotEmpty) query['sort'] = sort.trim();
    final data = await _getJson('app/series.php', query);
    if (data is! Map) throw ApiException('unexpected catalogue payload');
    return CataloguePage.fromJson(asMap(data));
  }

  Future<List<SearchResultItem>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return <SearchResultItem>[];
    final data =
        await _getJson('search-api.php', <String, String>{'q': trimmed});
    final payload = data is Map ? data['results'] : data;
    return asMapList(payload).map(SearchResultItem.fromJson).toList();
  }

  Future<List<SearchResultItem>> suggest(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return <SearchResultItem>[];
    final data =
        await _getJson('search-suggest.php', <String, String>{'q': trimmed});
    final payload = data is Map ? data['results'] : data;
    return asMapList(payload).map(SearchResultItem.fromJson).toList();
  }

  /// Image creatives for the app. Script rows (AdSense) cannot render here, so
  /// anything without a usable image is dropped and the slot hides itself.
  Future<List<Ad>> fetchAds() async {
    final data = await _getJson('app/ads.php');
    dynamic payload = data;
    if (data is Map) {
      final inner = data['data'];
      payload =
          inner is Map ? (inner['items'] ?? inner) : (data['items'] ?? inner);
    }
    final ads = asMapList(payload).map(Ad.fromJson).toList();
    return ads.where((ad) => ad.imageUrl != null).toList();
  }

  Future<List<String>> fetchSubcategories() async {
    final data = await _getJson('get-subcategories.php');
    final payload = data is Map ? data['data'] : data;
    final out = <String>[];
    if (payload is List) {
      for (final item in payload) {
        if (item is Map) {
          final name = asString(item['name']).trim();
          if (name.isNotEmpty) out.add(name);
        } else {
          final name = asString(item).trim();
          if (name.isNotEmpty) out.add(name);
        }
      }
    }
    return out;
  }

  /// Fire-and-forget visit ping the site uses for its own counters.
  Future<void> registerVisit() async {
    try {
      await _getJson('visitor-session.php');
    } catch (_) {
      // Analytics must never break the app.
    }
  }

  void dispose() => _http.close();
}
