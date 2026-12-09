/// Single place for everything that points at the site.
///
/// The whole app talks to the site through [AppConfig.apiBase] only; there is
/// no other place in the code that knows a URL path.
class AppConfig {
  AppConfig._();

  static const String siteUrl = 'https://ramadans.site';
  static const String apiBase = '$siteUrl/api';

  static const String appName = 'Ramadans';
  static const String siteName = 'Ramadans.site';
  static const String appVersion = '1.0.0 (1)';

  static const String userAgent = 'RamadansApp/1.0 (Flutter)';

  static const Duration requestTimeout = Duration(seconds: 25);

  /// Avatars can be up to 15 MB, so they get a longer leash than a JSON call.
  static const Duration uploadTimeout = Duration(seconds: 90);
  static const Duration searchDebounce = Duration(milliseconds: 320);
}
