# Ramadans.site - native iOS and Android app

A Flutter client for [ramadans.site](https://ramadans.site), wired to the site's own JSON API.
Arabic first, right to left, with an English option, dark and light themes, and the site's
colours (`#8B0000`, `#B22222`, `#FFD700` on black).

Every push to `main` builds an Android APK and an unsigned iOS IPA in GitHub Actions.

## What works today (phase 1, read-only)

| Screen | Data source | Notes |
| --- | --- | --- |
| Home | `/api/app-home.php` | Featured carousel, spotlight row, the six categories, latest episodes, image ads |
| Browse | `/api/app-home.php` | Category filter and sorting (views, rating, newest, title) |
| Search | `/api/search-suggest.php`, `/api/search-api.php` | Instant suggestions while typing, then full results |
| Series | `/api/get-series.php?series_id=` | Poster, rating, views, episode count, description, episode grid |
| Watch | episode payload | Player with quality switching (1080/720/480/360), previous/next, fullscreen, episode list |
| Latest | `/api/app-home.php` | Latest-episodes feed with pull to refresh |
| Settings | local | Arabic/English, dark/light/system, site link, version |

## Layout

```
lib/
  config.dart              base URL and app constants - the only place that knows the site
  models.dart              defensive parsers for the API payloads
  data/api_client.dart     every HTTP call lives here (one client layer)
  data/auth.dart           AuthService interface + StubAuthService (phase 2 seam)
  state/settings.dart      language and theme, persisted
  l10n/l10n.dart           Arabic and English strings
  theme/app_theme.dart     the site's palette as Material themes
  screens/                 home, browse, search, series, watch, latest, settings, shell
  widgets/                 poster card, episode tile, ad banner, shared states
```

Phase 2 (accounts, favourites, notifications, comments, tickets) plugs into `AuthService` and
`ApiClient` only. No screen builds a URL or holds a token.

## Build locally

```
# 1. materialise android/ and ios/ (they are not committed, see below)
flutter create --org site.ramadans --project-name ramadans_app --platforms=android,ios .
python3 tool/configure_platforms.py
# 2. launcher icons from the site logo (needs Pillow)
python3 tool/generate_brand_assets.py
# 3. the usual
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build ios --release --no-codesign
```

### Why `android/` and `ios/` are generated

Those two folders carry binary files (the Gradle wrapper jar, the iOS asset catalogue PNGs) that
could not be pushed through the GitHub web editor when this repo was created. The build regenerates
them from the Flutter template and `tool/configure_platforms.py` then brands them: bundle id
`site.ramadans.app`, display name Ramadans, the INTERNET permission, the site's dark launch colour
and the iOS media transport exception. Committing the two folders is the next step, and the
workflow keeps working either way because `flutter create` leaves existing platform files alone.

## Builds in CI

`.github/workflows/build.yml` runs two jobs on every push to `main`:

- `android` - `ubuntu-latest`, JDK 17, Flutter 3.35.7, `flutter analyze`, `flutter test`,
  `flutter build apk --release`, artifact `ramadans-android-apk`.
- `ios` - `macos-15`, Flutter 3.35.7, `flutter build ios --release --no-codesign`,
  packaged as `Ramadans-unsigned.ipa`, artifact `ramadans-ios-unsigned-ipa`.

The IPA is unsigned: it is for Sideloadly-style installs, not for the App Store.

## Known limits of phase 1

- Browse shows the 30 series `app-home.php` returns. There is no public endpoint that pages
  through the whole catalogue yet; the site side needs one (see the phase 2 notes).
- Ad slots on the site are AdSense `<script>` tags, which cannot run in a native app. The
  banner renders only image ads and hides itself otherwise.
- Playback uses `hls_url` when present and falls back to `video_url`. No DRM episodes exist in
  the catalogue today; `drm_protected` is parsed and surfaced but not played.
- Sign-in, favourites, notifications, comments and tickets are phase 2 and disabled here.
