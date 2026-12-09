/// Small, dependency-free translator. Arabic is the default language; English
/// is one tap away in settings. Keys are stable identifiers, not sentences.
class L10n {
  const L10n(this.code);

  final String code;

  bool get isArabic => code == 'ar';

  String get(String key) {
    final entry = _strings[key];
    if (entry == null) return key;
    return entry[code] ?? entry['en'] ?? key;
  }

  String get appName => get('app_name');
  String get siteName => 'Ramadans.site';

  static const Map<String, Map<String, String>> _strings =
      <String, Map<String, String>>{
    'app_name': {'ar': 'رمضان', 'en': 'Ramadans'},
    'nav_home': {'ar': 'الرئيسية', 'en': 'Home'},
    'nav_browse': {'ar': 'تصفح', 'en': 'Browse'},
    'nav_latest': {'ar': 'الجديد', 'en': 'Latest'},
    'nav_search': {'ar': 'بحث', 'en': 'Search'},
    'nav_settings': {'ar': 'الإعدادات', 'en': 'Settings'},
    'nav_notifications': {'ar': 'إشعارات', 'en': 'Notifications'},
    'hero_play': {'ar': 'تشغيل', 'en': 'Play'},
    'hero_continue': {'ar': 'متابعة', 'en': 'Continue'},
    'hero_mylist': {'ar': 'قائمتي', 'en': 'My list'},
    'home_top': {'ar': 'الأكثر مشاهدة', 'en': 'Most watched'},
    'in_progress': {'ar': 'قيد المشاهدة', 'en': 'In progress'},
    'finished': {'ar': 'تمت المشاهدة', 'en': 'Finished'},
    'home_continue': {'ar': 'تابع المشاهدة', 'en': 'Continue watching'},
    'more': {'ar': 'المزيد', 'en': 'More'},
    'home_featured': {'ar': 'مميز', 'en': 'Featured'},
    'home_spotlight': {'ar': 'الأكثر مشاهدة', 'en': 'Spotlight'},
    'home_categories': {'ar': 'الأقسام', 'en': 'Categories'},
    'home_latest': {'ar': 'أحدث الحلقات', 'en': 'Latest episodes'},
    'home_series': {'ar': 'كل المسلسلات', 'en': 'All series'},
    'see_all': {'ar': 'الكل', 'en': 'See all'},
    'browse_title': {'ar': 'تصفح', 'en': 'Browse'},
    'browse_all': {'ar': 'الكل', 'en': 'All'},
    'browse_sort': {'ar': 'ترتيب', 'en': 'Sort'},
    'sort_default': {'ar': 'الافتراضي', 'en': 'Default'},
    'sort_views': {'ar': 'الأكثر مشاهدة', 'en': 'Most viewed'},
    'sort_rating': {'ar': 'الأعلى تقييماً', 'en': 'Top rated'},
    'sort_newest': {'ar': 'الأحدث', 'en': 'Newest'},
    'sort_title': {'ar': 'أبجدياً', 'en': 'Title'},
    'search_title': {'ar': 'بحث', 'en': 'Search'},
    'search_hint': {
      'ar': 'ابحث عن مسلسل أو فيلم',
      'en': 'Search a series or film'
    },
    'search_start': {
      'ar': 'اكتب حرفين على الأقل للبحث',
      'en': 'Type at least two letters to search'
    },
    'search_empty': {'ar': 'لا نتائج مطابقة', 'en': 'No matching results'},
    'search_suggestions': {'ar': 'اقتراحات', 'en': 'Suggestions'},
    'search_results_for': {'ar': 'نتائج البحث عن', 'en': 'Results for'},
    'series_episodes': {'ar': 'الحلقات', 'en': 'Episodes'},
    'series_views': {'ar': 'مشاهدة', 'en': 'views'},
    'series_rating': {'ar': 'التقييم', 'en': 'Rating'},
    'series_category': {'ar': 'القسم', 'en': 'Category'},
    'series_episode': {'ar': 'حلقة', 'en': 'Episode'},
    'series_no_episodes': {
      'ar': 'لا توجد حلقات متاحة لهذا العمل بعد',
      'en': 'No episodes are available for this title yet'
    },
    'series_about': {'ar': 'نبذة', 'en': 'About'},
    'series_play_first': {'ar': 'شاهد الآن', 'en': 'Watch now'},
    'watch_back_10': {'ar': 'ارجع ١٠ ثوان', 'en': 'Back 10 seconds'},
    'watch_forward_10': {'ar': 'قدّم ١٠ ثوان', 'en': 'Forward 10 seconds'},
    'watch_embed_title': {
      'ar': 'هذه الحلقة تُعرض من موقع خارجي، مشغّل التطبيق لا يستطيع تشغيلها',
      'en':
          'This episode plays on an external site, which the in-app player cannot show'
    },
    'watch_open_browser': {
      'ar': 'افتح في المتصفح',
      'en': 'Open in the browser'
    },
    'watch_throttled': {
      'ar': 'السيرفر طلب التمهّل، جارٍ إعادة المحاولة',
      'en': 'The stream server asked us to slow down; retrying'
    },
    'watch_failed': {
      'ar': 'تعذر تشغيل هذه الحلقة الآن',
      'en': 'This episode could not be played just now'
    },
    'watch_gone': {
      'ar': 'هذه الحلقة لم تعد موجودة',
      'en': 'This episode is no longer there'
    },
    'watch_next': {'ar': 'التالي', 'en': 'Next'},
    'watch_previous': {'ar': 'السابق', 'en': 'Previous'},
    'watch_now_playing': {'ar': 'قيد التشغيل', 'en': 'Now playing'},
    'watch_no_source': {
      'ar': 'لا يوجد مصدر فيديو صالح لهذه الحلقة',
      'en': 'No playable video source for this episode'
    },
    'watch_pip': {'ar': 'نافذة صغيرة', 'en': 'Picture in picture'},
    'watch_fullscreen': {'ar': 'ملء الشاشة', 'en': 'Fullscreen'},
    'watch_exit_fullscreen': {
      'ar': 'إنهاء ملء الشاشة',
      'en': 'Exit fullscreen'
    },
    'latest_title': {'ar': 'أحدث الحلقات', 'en': 'Latest episodes'},
    'latest_empty': {
      'ar': 'لا حلقات جديدة الآن',
      'en': 'No new episodes right now'
    },
    'settings_title': {'ar': 'الإعدادات', 'en': 'Settings'},
    'settings_language': {'ar': 'اللغة', 'en': 'Language'},
    'settings_arabic': {'ar': 'العربية', 'en': 'Arabic'},
    'settings_english': {'ar': 'الإنجليزية', 'en': 'English'},
    'settings_theme': {'ar': 'المظهر', 'en': 'Theme'},
    'settings_theme_dark': {'ar': 'داكن', 'en': 'Dark'},
    'settings_theme_light': {'ar': 'فاتح', 'en': 'Light'},
    'settings_theme_system': {'ar': 'حسب النظام', 'en': 'System'},
    'settings_account': {'ar': 'الحساب', 'en': 'Account'},
    'settings_sign_in': {'ar': 'تسجيل الدخول', 'en': 'Sign in'},
    'settings_sign_in_hint': {
      'ar': 'سجّل الدخول لحفظ المسلسلات والتعليق',
      'en': 'Sign in to save series and comment'
    },
    'settings_sign_out': {'ar': 'تسجيل الخروج', 'en': 'Sign out'},
    'settings_my_list': {'ar': 'قائمتي', 'en': 'My list'},
    'favorites_title': {'ar': 'قائمتي', 'en': 'My list'},
    'favorites_empty': {
      'ar': 'لا توجد مسلسلات محفوظة بعد',
      'en': 'No saved series yet'
    },
    'favorites_sign_in': {
      'ar': 'سجّل الدخول لعرض قائمتك',
      'en': 'Sign in to see your list'
    },
    'profile_photo_denied': {
      'ar': 'لم نتمكن من الوصول إلى صورك، اسمح بالوصول من إعدادات الهاتف',
      'en':
          'No access to your photos. Allow it in the phone settings and try again'
    },
    'profile_title': {'ar': 'حسابي', 'en': 'My profile'},
    'profile_name': {'ar': 'الاسم', 'en': 'Name'},
    'profile_unique_id': {'ar': 'المعرف', 'en': 'Username'},
    'profile_instagram': {'ar': 'إنستجرام', 'en': 'Instagram'},
    'profile_whatsapp': {'ar': 'واتساب', 'en': 'WhatsApp'},
    'profile_save': {'ar': 'حفظ', 'en': 'Save'},
    'profile_saved': {'ar': 'تم حفظ بياناتك', 'en': 'Profile saved'},
    'profile_change_pin': {'ar': 'تغيير الرقم السري', 'en': 'Change PIN'},
    'profile_old_pin': {'ar': 'الرقم السري الحالي', 'en': 'Current PIN'},
    'profile_new_pin': {'ar': 'الرقم السري الجديد', 'en': 'New PIN'},
    'profile_confirm_pin': {'ar': 'تأكيد الرقم السري', 'en': 'Confirm new PIN'},
    'profile_pin_changed': {'ar': 'تم تغيير الرقم السري', 'en': 'PIN changed'},
    'profile_pin_mismatch': {
      'ar': 'الرقمان غير متطابقين',
      'en': 'The two PINs do not match'
    },
    'profile_badge_list': {'ar': 'في قائمتك', 'en': 'saved'},
    'profile_badge_notifications': {'ar': 'إشعار', 'en': 'unread'},
    'profile_badge_tickets': {'ar': 'تذكرة', 'en': 'tickets'},
    'cancel': {'ar': 'إلغاء', 'en': 'Cancel'},
    'notifications_title': {'ar': 'الإشعارات', 'en': 'Notifications'},
    'notifications_empty': {
      'ar': 'لا توجد إشعارات بعد',
      'en': 'Nothing here yet'
    },
    'notifications_muted': {
      'ar': 'الإشعارات مكتومة، لن تصلك تنبيهات الحلقات الجديدة',
      'en': 'Notifications are muted, so new episode alerts will not arrive'
    },
    'notifications_mark_all': {
      'ar': 'تحديد الكل كمقروء',
      'en': 'Mark all read'
    },
    'notifications_unavailable': {
      'ar': 'هذا العنصر لم يعد متاحاً',
      'en': 'This item is no longer available'
    },
    'notifications_open_site': {
      'ar': 'فتح على الموقع',
      'en': 'Open on the site'
    },
    'notifications_back': {'ar': 'رجوع', 'en': 'Back'},
    'settings_notifications': {'ar': 'الإشعارات', 'en': 'Notifications'},
    'retry': {'ar': 'إعادة المحاولة', 'en': 'Try again'},
    'settings_sign_in_soon': {
      'ar': 'تسجيل الدخول سيتوفر قريباً',
      'en': 'Sign-in is coming soon'
    },
    'settings_about': {'ar': 'عن التطبيق', 'en': 'About'},
    'settings_visit_site': {'ar': 'زيارة الموقع', 'en': 'Visit the site'},
    'settings_version': {'ar': 'الإصدار', 'en': 'Version'},
    'settings_source': {'ar': 'المصدر', 'en': 'Source'},
    'settings_copied': {'ar': 'تم نسخ رابط الموقع', 'en': 'Site link copied'},
    'action_retry': {'ar': 'إعادة المحاولة', 'en': 'Retry'},
    'action_close': {'ar': 'إغلاق', 'en': 'Close'},
    'update_required_title': {'ar': 'تحديث مطلوب', 'en': 'Update required'},
    'update_required_body': {
      'ar': 'هذه النسخة لم تعد مدعومة. حدّث التطبيق للمتابعة.',
      'en': 'This build is no longer supported. Update the app to continue.',
    },
    'update_action': {'ar': 'تحديث الآن', 'en': 'Update now'},
    'comments_title': {'ar': 'التعليقات', 'en': 'Comments'},
    'comments_empty': {'ar': 'لا توجد تعليقات بعد', 'en': 'No comments yet'},
    'comments_signin': {
      'ar': 'سجّل الدخول لعرض التعليقات والكتابة',
      'en': 'Sign in to read and write comments',
    },
    'comments_hidden': {
      'ar': 'التعليقات مخفية لهذا المسلسل',
      'en': 'Comments are hidden for this series',
    },
    'comments_more': {'ar': 'المزيد من التعليقات', 'en': 'More comments'},
    'comments_pending': {
      'ar': 'في انتظار الموافقة',
      'en': 'Waiting for approval'
    },
    'comments_hint': {'ar': 'اكتب تعليقاً…', 'en': 'Write a comment…'},
    'comments_post': {'ar': 'إرسال', 'en': 'Post'},
    'comments_delete': {'ar': 'حذف', 'en': 'Delete'},
    'error_title': {
      'ar': 'تعذر تحميل البيانات',
      'en': 'Could not load the data'
    },
    'error_generic': {
      'ar': 'حدث خطأ أثناء الاتصال بالموقع',
      'en': 'Something went wrong talking to the site'
    },
    'error_offline': {
      'ar': 'تحقق من اتصالك بالإنترنت ثم أعد المحاولة',
      'en': 'Check your connection and try again'
    },
    'empty_default': {'ar': 'لا يوجد محتوى هنا بعد', 'en': 'Nothing here yet'},
    'ad_label': {'ar': 'إعلان', 'en': 'Ad'},
    'min_short': {'ar': 'د', 'en': 'min'},
  };

  /// 5_449_837 -> "5.4M". Latin digits are used in both languages because that
  /// is what the site itself shows.
  static String views(int count) {
    if (count >= 1000000) {
      final value = count / 1000000;
      return '${_trim(value)}M';
    }
    if (count >= 1000) {
      final value = count / 1000;
      return '${_trim(value)}K';
    }
    return '$count';
  }

  static String _trim(double value) {
    final text = value.toStringAsFixed(value >= 10 ? 0 : 1);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  static String duration(int minutes) => minutes <= 0 ? '-' : '$minutes';

  static String clock(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    final minutes = (totalSeconds ~/ 60) % 60;
    final hours = totalSeconds ~/ 3600;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
    }
    return '$minutes:$seconds';
  }
}
