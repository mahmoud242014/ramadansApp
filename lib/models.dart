/// Models for the public ramadans.site JSON API.
///
/// Parsing is defensive on purpose: the API mixes ints and numeric strings
/// (for example `rating` arrives as "10.0"), and several fields are null.
library;

int asInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    final t = value.trim();
    if (t.isEmpty) return fallback;
    return int.tryParse(t) ?? double.tryParse(t)?.toInt() ?? fallback;
  }
  return fallback;
}

double asDouble(dynamic value, [double fallback = 0]) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) {
    final t = value.trim();
    if (t.isEmpty) return fallback;
    return double.tryParse(t) ?? fallback;
  }
  return fallback;
}

String asString(dynamic value, [String fallback = '']) {
  if (value == null) return fallback;
  if (value is String) return value;
  return value.toString();
}

bool asBool(dynamic value, [bool fallback = false]) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  final t = value.toString().toLowerCase().trim();
  return t == '1' || t == 'true' || t == 'yes' || t == 'active';
}

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, val) => MapEntry(key.toString(), val));
  }
  return <String, dynamic>{};
}

List<Map<String, dynamic>> asMapList(dynamic value) {
  if (value is List) {
    return value.whereType<Map>().map(asMap).toList();
  }
  return <Map<String, dynamic>>[];
}

class Category {
  const Category({required this.id, required this.name});

  final int id;
  final String name;

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(id: asInt(json['id']), name: asString(json['name']));
  }
}

class Series {
  const Series({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.subCategory,
    required this.rating,
    required this.duration,
    required this.episodesCount,
    required this.poster,
    required this.coverImage,
    required this.views,
    required this.featured,
    required this.inMarquee,
    required this.releaseYear,
    this.backdrop = '',
  });

  final int id;
  final String title;
  final String description;
  final String category;
  final String subCategory;
  final double rating;
  final int duration;
  final int episodesCount;
  final String poster;
  final String coverImage;
  final int views;
  final bool featured;
  final bool inMarquee;
  final int releaseYear;

  /// Landscape art for the hero, once the site ships `backdrop_image`. The
  /// field is missing today; a missing field is not an error, the screens fall
  /// back to the poster.
  final String backdrop;

  String get imageUrl => coverImage.trim().isNotEmpty ? coverImage : poster;
  String get posterUrl => poster.trim().isNotEmpty ? poster : coverImage;

  bool get hasBackdrop => backdrop.trim().isNotEmpty;

  /// The site fills `description` with the title on most rows, so it only
  /// counts as a synopsis when it says something the title does not.
  String get synopsis {
    final text = description
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final name = title.trim();
    if (text.isEmpty || text == name) return '';
    if (text.length < name.length + 8) return '';
    return text;
  }
  bool get hasRating => rating > 0;
  String get ratingLabel => hasRating ? rating.toStringAsFixed(1) : '-';
  int get episodeTotal => episodesCount > 0 ? episodesCount : 0;

  factory Series.fromJson(Map<String, dynamic> json) {
    return Series(
      id: asInt(json['id'] ?? json['series_id']),
      title: asString(json['title']),
      description: asString(json['description']),
      category: asString(json['category']),
      subCategory: asString(json['sub_category']),
      rating: asDouble(json['rating']),
      duration: asInt(json['duration']),
      episodesCount: asInt(json['episodes_count']),
      poster: asString(json['poster']),
      coverImage: asString(json['cover_image']),
      views: asInt(json['views']),
      featured: asInt(json['featured']) == 1,
      inMarquee: asInt(json['show_in_marquee']) == 1,
      releaseYear: asInt(json['release_year']),
      backdrop: asString(json['backdrop_image'] ?? json['backdrop']),
    );
  }
}

class VideoQuality {
  const VideoQuality(this.label, this.url);

  final String label;
  final String url;
}

class Episode {
  const Episode({
    required this.id,
    required this.seriesId,
    required this.episodeNumber,
    required this.title,
    required this.description,
    required this.videoUrl,
    required this.video1080,
    required this.video720,
    required this.video480,
    required this.video360,
    required this.hlsUrl,
    required this.thumbnail,
    required this.duration,
    required this.views,
    required this.videoType,
    required this.drmProtected,
    required this.seriesTitle,
    required this.seriesPoster,
  });

  final int id;
  final int seriesId;
  final int episodeNumber;
  final String title;
  final String description;
  final String videoUrl;
  final String video1080;
  final String video720;
  final String video480;
  final String video360;
  final String hlsUrl;
  final String thumbnail;
  final int duration;
  final int views;
  final String videoType;
  final bool drmProtected;
  final String seriesTitle;
  final String seriesPoster;

  bool get hasHls => hlsUrl.trim().isNotEmpty;

  /// HLS when the site exposes it, otherwise the direct file.
  String get primaryUrl => hasHls ? hlsUrl.trim() : videoUrl.trim();

  bool get playable => primaryUrl.isNotEmpty;

  List<VideoQuality> get qualities {
    final seen = <String>{};
    final out = <VideoQuality>[];
    void add(String label, String url) {
      final trimmed = url.trim();
      if (trimmed.isEmpty || seen.contains(trimmed)) return;
      seen.add(trimmed);
      out.add(VideoQuality(label, trimmed));
    }

    add('1080p', video1080);
    add('720p', video720);
    add('480p', video480);
    add('360p', video360);
    if (out.isEmpty && videoUrl.trim().isNotEmpty) {
      add('auto', videoUrl);
    }
    return out;
  }

  factory Episode.fromJson(Map<String, dynamic> json) {
    return Episode(
      id: asInt(json['id']),
      seriesId: asInt(json['series_id']),
      episodeNumber: asInt(json['episode_number']),
      title: asString(json['title']),
      description: asString(json['description']),
      videoUrl: asString(json['video_url']),
      video1080: asString(json['video_url_1080']),
      video720: asString(json['video_url_720']),
      video480: asString(json['video_url_480']),
      video360: asString(json['video_url_360']),
      hlsUrl: asString(json['hls_url']),
      thumbnail: asString(json['thumbnail']),
      duration: asInt(json['duration']),
      views: asInt(json['views']),
      videoType: asString(json['video_type']),
      drmProtected: asInt(json['drm_protected']) == 1,
      seriesTitle: asString(json['series_title']),
      seriesPoster: asString(json['series_poster']),
    );
  }
}

class SearchResultItem {
  const SearchResultItem({
    required this.id,
    required this.title,
    required this.poster,
    required this.category,
    required this.rating,
    required this.episodes,
  });

  final int id;
  final String title;
  final String poster;
  final String category;
  final double rating;
  final int episodes;

  String get ratingLabel => rating > 0 ? rating.toStringAsFixed(1) : '-';

  factory SearchResultItem.fromJson(Map<String, dynamic> json) {
    return SearchResultItem(
      id: asInt(json['id']),
      title: asString(json['title']),
      poster: asString(json['poster']),
      category: asString(json['category']),
      rating: asDouble(json['rating']),
      episodes: asInt(json['episodes']),
    );
  }

  Series toSeries() {
    return Series(
      id: id,
      title: title,
      description: '',
      category: category,
      subCategory: '',
      rating: rating,
      duration: 0,
      episodesCount: episodes,
      poster: poster,
      coverImage: poster,
      views: 0,
      featured: false,
      inMarquee: false,
      releaseYear: 0,
    );
  }
}

class Ad {
  const Ad({
    required this.id,
    required this.title,
    required this.adType,
    required this.content,
    required this.link,
    required this.position,
    this.imageSource = '',
    this.placement = '',
  });

  final int id;
  final String title;
  final String adType;
  final String content;
  final String? link;
  final String position;

  /// Direct image URL, as /api/app/ads.php serves it. Older rows only carried
  /// an <img> tag inside [content], which [imageUrl] still handles.
  final String imageSource;

  /// One of header, player_side, player_bottom, footer, popup.
  final String placement;

  bool get isScript => adType.toLowerCase() == 'script';

  /// Script ads (AdSense) cannot run in a native app, so only image ads with a
  /// usable source are rendered.
  String? get imageUrl {
    final direct = imageSource.trim();
    if (direct.isNotEmpty) return direct;
    final match = RegExp(r'''<img[^>]+src=["']([^"']+)["']''', caseSensitive: false)
        .firstMatch(content);
    final found = match?.group(1)?.trim();
    if (found != null && found.isNotEmpty) return found;
    return null;
  }

  String? get targetUrl {
    final direct = link?.trim() ?? '';
    return direct.isEmpty ? null : direct;
  }

  factory Ad.fromJson(Map<String, dynamic> json) {
    return Ad(
      id: asInt(json['id']),
      title: asString(json['title']),
      adType: asString(json['ad_type']),
      content: asString(json['content']),
      link: (json['link'] ?? json['click_url']) == null
          ? null
          : asString(json['link'] ?? json['click_url']),
      position: asString(json['position']),
      imageSource: asString(json['image_url']),
      placement: asString(json['placement']),
    );
  }
}

class SeriesDetail {
  const SeriesDetail({required this.series, required this.episodes});

  final Series? series;
  final List<Episode> episodes;

  factory SeriesDetail.fromJson(Map<String, dynamic> json) {
    return SeriesDetail(
      series: json['series'] is Map ? Series.fromJson(asMap(json['series'])) : null,
      episodes: asMapList(json['episodes']).map(Episode.fromJson).toList(),
    );
  }
}

class HomeData {
  const HomeData({
    required this.siteName,
    required this.featured,
    required this.series,
    required this.categories,
    required this.latestEpisodes,
  });

  final String siteName;
  final List<Series> featured;
  final List<Series> series;
  final List<Category> categories;
  final List<Episode> latestEpisodes;

  /// Series the site marked for the marquee. The public payload currently has
  /// none flagged, so fall back to the most watched rather than dropping the row.
  List<Series> get spotlight {
    final marquee = series.where((item) => item.inMarquee).toList();
    if (marquee.isNotEmpty) return marquee;
    final ranked = List<Series>.from(series)..sort((a, b) => b.views.compareTo(a.views));
    return ranked.take(10).toList();
  }

  List<String> get categoryNames {
    final names = categories.map((item) => item.name).toList();
    if (names.isEmpty) {
      final fallback = <String>{};
      for (final item in series) {
        if (item.category.trim().isNotEmpty) fallback.add(item.category);
      }
      return fallback.toList();
    }
    return names;
  }

  factory HomeData.fromJson(Map<String, dynamic> json) {
    return HomeData(
      siteName: asString(json['site_name'], 'Ramadans.site'),
      featured: asMapList(json['featured']).map(Series.fromJson).toList(),
      series: asMapList(json['series']).map(Series.fromJson).toList(),
      categories: asMapList(json['categories']).map(Category.fromJson).toList(),
      latestEpisodes: asMapList(json['latest_episodes']).map(Episode.fromJson).toList(),
    );
  }
}


/// One page of the whole catalogue, from /api/app/series.php.
class CataloguePage {
  const CataloguePage({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
  });

  final List<Series> items;
  final int page;
  final int perPage;
  final int total;

  bool get hasMore => page * perPage < total;

  factory CataloguePage.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? asMap(json['data']) : json;
    return CataloguePage(
      items: asMapList(data['items']).map(Series.fromJson).toList(),
      page: asInt(data['page'], 1),
      perPage: asInt(data['per_page'], 20),
      total: asInt(data['total']),
    );
  }
}


/// /api/app/config.php: what the app has to know before it draws anything.
class AppConfigInfo {
  const AppConfigInfo({
    required this.minVersion,
    required this.latestVersion,
    required this.forceUpdate,
    required this.features,
    this.announcement,
  });

  final String minVersion;
  final String latestVersion;
  final bool forceUpdate;
  final AppFeatures features;
  final String? announcement;

  /// True when [version] is older than the site's floor, or the site says
  /// everyone must update. An empty floor never blocks anyone.
  bool blocks(String version) {
    if (forceUpdate) return true;
    if (minVersion.trim().isEmpty) return false;
    return compareVersions(version, minVersion) < 0;
  }

  factory AppConfigInfo.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? asMap(json['data']) : json;
    return AppConfigInfo(
      minVersion: asString(data['min_app_version']),
      latestVersion: asString(data['latest_app_version']),
      forceUpdate: asBool(data['force_update']),
      features: AppFeatures.fromJson(asMap(data['features'])),
      announcement: data['announcement'] == null ? null : asString(data['announcement']),
    );
  }
}

/// Which parts of phase 2 the site has switched on.
class AppFeatures {
  const AppFeatures({
    this.comments = true,
    this.tickets = true,
    this.notifications = true,
    this.favorites = true,
  });

  final bool comments;
  final bool tickets;
  final bool notifications;
  final bool favorites;

  factory AppFeatures.fromJson(Map<String, dynamic> json) => AppFeatures(
        comments: asBool(json['comments'], true),
        tickets: asBool(json['tickets'], true),
        notifications: asBool(json['notifications'], true),
        favorites: asBool(json['favorites'], true),
      );
}

/// Compares dotted numeric versions ("1.2.3"), ignoring a build suffix such as
/// "1.0.0 (1)". Returns <0 when [a] is older than [b].
int compareVersions(String a, String b) {
  List<int> parts(String value) {
    final head = value.trim().split(RegExp(r'[\s+-]')).first;
    return head.split('.').map((part) => int.tryParse(part.trim()) ?? 0).toList();
  }

  final left = parts(a);
  final right = parts(b);
  final length = left.length > right.length ? left.length : right.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.length ? left[i] : 0;
    final r = i < right.length ? right[i] : 0;
    if (l != r) return l < r ? -1 : 1;
  }
  return 0;
}


/// One comment on a series or an episode.
///
/// The site's comments table is still empty, so nothing has confirmed the field
/// names in the wild; the parser reads the documented names and the obvious
/// alternatives rather than failing on a comment it could show.
class Comment {
  const Comment({
    required this.id,
    required this.author,
    required this.body,
    this.createdAt,
    this.likes = 0,
    this.isReply = false,
    this.isMine = false,
    this.avatarUrl = '',
    this.pending = false,
  });

  final int id;
  final String author;
  final String body;
  final DateTime? createdAt;
  final int likes;
  final bool isReply;

  /// The site says this comment belongs to the signed-in visitor.
  final bool isMine;

  /// Absolute avatar URL; empty when the visitor has none.
  final String avatarUrl;

  /// Posted but waiting for moderation, so it is not live for anyone else yet.
  final bool pending;

  factory Comment.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map ? asMap(json['user']) : <String, dynamic>{};
    return Comment(
      id: asInt(json['id'] ?? json['comment_id']),
      author: asString(
        json['user_name'] ?? json['author'] ?? json['name'] ?? user['name'] ?? user['display_name'],
      ),
      body: asString(json['text'] ?? json['body'] ?? json['comment'] ?? json['content']),
      createdAt: parseTimestamp(json['created_at'] ?? json['date'] ?? json['created']),
      likes: asInt(json['likes'] ?? json['likes_count'] ?? json['like_count']),
      isReply: asInt(json['parent_id'] ?? json['reply_to']) > 0,
      isMine: asBool(json['is_mine']),
      avatarUrl: asString(json['user_avatar']),
      pending: asBool(json['pending']),
    );
  }
}

/// A page of comments, from /api/app/comments.php?action=list.
class CommentsPage {
  const CommentsPage({
    required this.comments,
    required this.total,
    required this.page,
    required this.perPage,
    required this.hidden,
    this.nextAfterId,
  });

  final List<Comment> comments;
  final int total;
  final int page;
  final int perPage;

  /// The site pages with a cursor; null means this is the last page.
  final int? nextAfterId;

  /// The site hides comments for some series; the list is then empty on purpose.
  final bool hidden;

  bool get hasMore => nextAfterId != null;

  factory CommentsPage.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? asMap(json['data']) : json;
    return CommentsPage(
      comments: asMapList(data['comments']).map(Comment.fromJson).toList(),
      total: asInt(data['total']),
      page: asInt(data['page'], 1),
      perPage: asInt(data['per_page'], 30),
      hidden: asBool(data['hidden']),
      nextAfterId: data['next_after_id'] == null ? null : asInt(data['next_after_id']),
    );
  }
}

/// Parses the date shapes the site uses, returning null when it cannot.
DateTime? parseTimestamp(dynamic value) {
  if (value == null) return null;
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value > 100000000000 ? value : value * 1000);
  }
  final text = asString(value).trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text.replaceFirst(' ', 'T'));
}


/// One saved series. Favourites are series-level only; the site has no episode
/// favourites.
class FavoriteItem {
  const FavoriteItem({
    required this.seriesId,
    required this.title,
    required this.poster,
    required this.rating,
    required this.year,
    required this.category,
    required this.episodesCount,
    this.lastEpisodeId,
    this.lastEpisodeNumber,
    this.addedAt,
  });

  final int seriesId;
  final String title;
  final String poster;
  final double rating;
  final String year;
  final String category;
  final int episodesCount;
  final int? lastEpisodeId;
  final int? lastEpisodeNumber;
  final DateTime? addedAt;

  /// Enough of a [Series] to open the series screen from the list.
  Series toSeries() => Series.fromJson(<String, dynamic>{
        'id': seriesId,
        'title': title,
        'poster': poster,
        'rating': rating,
        'release_year': year,
        'category': category,
        'episodes_count': episodesCount,
      });

  factory FavoriteItem.fromJson(Map<String, dynamic> json) {
    final last = json['last_episode'] is Map ? asMap(json['last_episode']) : <String, dynamic>{};
    return FavoriteItem(
      seriesId: asInt(json['series_id'] ?? json['id']),
      title: asString(json['title']),
      poster: asString(json['poster']),
      rating: asDouble(json['rating']),
      year: asString(json['year']),
      category: asString(json['category']),
      episodesCount: asInt(json['episodes_count']),
      lastEpisodeId: last['id'] == null ? null : asInt(last['id']),
      lastEpisodeNumber: last['episode_number'] == null ? null : asInt(last['episode_number']),
      addedAt: parseTimestamp(json['added_at']),
    );
  }
}

class FavoritesPage {
  const FavoritesPage({required this.items, required this.total});

  final List<FavoriteItem> items;
  final int total;

  factory FavoritesPage.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? asMap(json['data']) : json;
    return FavoritesPage(
      items: asMapList(data['items']).map(FavoriteItem.fromJson).toList(),
      total: asInt(data['total']),
    );
  }
}


/// One inbox item. `deepLink` is the raw scheme URI the site sent; parse it with
/// [DeepLink.parse] and treat an unparseable value as not navigable.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    this.link,
    this.image,
    this.createdAt,
    this.deepLink,
  });

  final int id;
  final String title;
  final String message;
  final String type;
  final bool isRead;
  final String? link;
  final String? image;
  final DateTime? createdAt;
  final String? deepLink;

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        title: title,
        message: message,
        type: type,
        isRead: isRead ?? this.isRead,
        link: link,
        image: image,
        createdAt: createdAt,
        deepLink: deepLink,
      );

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final read = json['is_read'];
    return AppNotification(
      id: asInt(json['id']),
      title: asString(json['title']),
      message: asString(json['message']),
      type: asString(json['type']),
      isRead: read == true || read == 1 || read == '1',
      link: asString(json['link']).isEmpty ? null : asString(json['link']),
      image: asString(json['image']).isEmpty ? null : asString(json['image']),
      createdAt: parseTimestamp(json['created_at']),
      deepLink: asString(json['deep_link']).isEmpty ? null : asString(json['deep_link']),
    );
  }
}

/// The inbox as the site sends it. `muted` means the server returned no items on
/// purpose: that is a muted state to show, not an empty inbox.
class NotificationsPage {
  const NotificationsPage({
    required this.items,
    required this.unreadCount,
    required this.muted,
    this.serverTime,
  });

  final List<AppNotification> items;
  final int unreadCount;
  final bool muted;
  final DateTime? serverTime;

  factory NotificationsPage.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? asMap(json['data']) : json;
    return NotificationsPage(
      items: asMapList(data['items']).map(AppNotification.fromJson).toList(),
      unreadCount: asInt(data['unread_count']),
      muted: data['muted'] == true,
      serverTime: parseTimestamp(data['server_time']),
    );
  }
}

class UnreadState {
  const UnreadState({required this.unreadCount, required this.muted});

  final int unreadCount;
  final bool muted;

  factory UnreadState.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? asMap(json['data']) : json;
    return UnreadState(
      unreadCount: asInt(data['unread_count']),
      muted: data['muted'] == true,
    );
  }
}


/// The signed-in visitor's profile, as app/profile.php returns it.
class VisitorProfile {
  const VisitorProfile({
    required this.id,
    required this.name,
    required this.uniqueId,
    required this.phone,
    required this.countryCode,
    this.email,
    this.gender,
    this.avatar,
    this.avatarType,
    this.createdAt,
    this.instagram,
    this.whatsapp,
  });

  final int id;
  final String name;
  final String uniqueId;
  final String phone;
  final String countryCode;
  final String? email;
  final String? gender;
  final String? avatar;
  final String? avatarType;
  final DateTime? createdAt;
  final String? instagram;
  final String? whatsapp;

  String get fullPhone {
    final code = countryCode.trim();
    if (code.isEmpty) return phone;
    return code.startsWith('+') ? '$code$phone' : '+$code$phone';
  }

  factory VisitorProfile.fromJson(Map<String, dynamic> json) {
    final contacts = json['contacts'] is Map ? asMap(json['contacts']) : <String, dynamic>{};
    return VisitorProfile(
      id: asInt(json['id']),
      name: asString(json['name']),
      uniqueId: asString(json['unique_id']),
      phone: asString(json['phone_number']),
      countryCode: asString(json['country_code']),
      email: asString(json['email']).isEmpty ? null : asString(json['email']),
      gender: asString(json['gender']).isEmpty ? null : asString(json['gender']),
      avatar: asString(json['avatar']).isEmpty ? null : asString(json['avatar']),
      avatarType: asString(json['avatar_type']).isEmpty ? null : asString(json['avatar_type']),
      createdAt: parseTimestamp(json['created_at']),
      instagram: asString(contacts['instagram']).isEmpty ? null : asString(contacts['instagram']),
      whatsapp: asString(contacts['whatsapp']).isEmpty ? null : asString(contacts['whatsapp']),
    );
  }
}

/// Counts the profile carries so the tab bar does not need three more calls.
class ProfileBadges {
  const ProfileBadges({
    required this.unreadNotifications,
    required this.unreadTicketReplies,
    required this.favorites,
    required this.tickets,
  });

  final int unreadNotifications;
  final int unreadTicketReplies;
  final int favorites;
  final int tickets;

  factory ProfileBadges.fromJson(Map<String, dynamic> json) => ProfileBadges(
        unreadNotifications: asInt(json['unread_notifications']),
        unreadTicketReplies: asInt(json['unread_ticket_replies']),
        favorites: asInt(json['favorites']),
        tickets: asInt(json['tickets']),
      );
}

/// Everything one profile call returns.
class ProfileData {
  const ProfileData({
    required this.profile,
    required this.badges,
    required this.hideAllComments,
    this.notificationSettings = const <String, dynamic>{},
  });

  final VisitorProfile profile;
  final ProfileBadges badges;
  final bool hideAllComments;
  final Map<String, dynamic> notificationSettings;

  factory ProfileData.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? asMap(json['data']) : json;
    final profile = data['profile'] is Map ? asMap(data['profile']) : <String, dynamic>{};
    final commentSettings =
        data['comment_settings'] is Map ? asMap(data['comment_settings']) : <String, dynamic>{};
    return ProfileData(
      profile: VisitorProfile.fromJson(profile),
      badges: ProfileBadges.fromJson(
        data['badges'] is Map ? asMap(data['badges']) : <String, dynamic>{},
      ),
      hideAllComments: commentSettings['hide_all_comments'] == true,
      notificationSettings: data['notification_settings'] is Map
          ? asMap(data['notification_settings'])
          : <String, dynamic>{},
    );
  }
}

/// One row of GET /api/app/history.php: what the site knows about the
/// visitor's progress in one episode, across every device they watch on.
class HistoryEntry {
  const HistoryEntry({
    required this.episodeId,
    required this.seriesId,
    required this.seriesTitle,
    required this.episodeNumber,
    required this.episodeTitle,
    required this.poster,
    required this.thumbnail,
    required this.durationMinutes,
    required this.lastPosition,
    required this.progressPercent,
    required this.finished,
    required this.updatedAt,
  });

  final int episodeId;
  final int seriesId;
  final String seriesTitle;
  final int episodeNumber;
  final String episodeTitle;
  final String poster;
  final String thumbnail;
  final int durationMinutes;

  /// Seconds into the episode.
  final int lastPosition;

  /// 0..1, whatever scale the site used.
  final double progressPercent;

  /// True when the site considers the episode finished.
  final bool finished;
  final DateTime? updatedAt;

  Duration get position => Duration(seconds: lastPosition);

  /// Just enough of an [Episode] to open the player and draw a card: the
  /// stream itself always comes from playback.php.
  Episode toEpisode() {
    return Episode.fromJson(<String, dynamic>{
      'id': episodeId,
      'series_id': seriesId,
      'episode_number': episodeNumber,
      'title': episodeTitle,
      'thumbnail': thumbnail,
      'duration': durationMinutes,
      'series_title': seriesTitle,
      'series_poster': poster,
    });
  }

  factory HistoryEntry.fromJson(Map<String, dynamic> json) {
    final percent = asDouble(json['progress_percent']);
    return HistoryEntry(
      episodeId: asInt(json['episode_id']),
      seriesId: asInt(json['series_id']),
      seriesTitle: asString(json['series_title']),
      episodeNumber: asInt(json['episode_number']),
      episodeTitle: asString(json['episode_title']),
      poster: asString(json['poster']),
      thumbnail: asString(json['thumbnail']),
      durationMinutes: asInt(json['duration_minutes']),
      lastPosition: asInt(json['last_position']),
      progressPercent: percent > 1 ? percent / 100 : percent,
      finished: asBool(json['finished']),
      updatedAt: parseTimestamp(json['updated_at']),
    );
  }
}
