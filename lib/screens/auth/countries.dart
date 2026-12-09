/// The country list the site's own visitor modal offers, with the same Arabic
/// labels and dial codes, plus the per-country phone rules its page code uses.
class Country {
  const Country({
    required this.iso,
    required this.label,
    required this.dial,
    this.patternSource,
  });

  final String iso;
  final String label;
  final String dial;

  /// The country's phone rule as written in the site's page code, kept as a
  /// string so the list stays const and compiled only when it is used.
  final String? patternSource;

  RegExp? get pattern => patternSource == null ? null : RegExp(patternSource!);

  /// The flag emoji built from the ISO code, so no image assets are needed.
  String get flag {
    if (iso.length != 2) return '🏳️';
    const base = 0x1F1E6;
    final first = iso.toUpperCase().codeUnitAt(0) - 0x41;
    final second = iso.toUpperCase().codeUnitAt(1) - 0x41;
    return String.fromCharCodes(<int>[base + first, base + second]);
  }

  /// Two-letter badge shown next to the dial code: always renders, unlike an
  /// emoji flag which depends on the device's emoji font.
  String get badge => iso.toUpperCase();

  String get display => '$flag  $label (+${dial.replaceFirst('+', '')})';
}

const List<Country> kCountries = <Country>[
  Country(iso: 'EG', label: 'مصر', dial: '+20', patternSource: r'^(10|11|12|15)\d{8}$'),
  Country(iso: 'SA', label: 'السعودية', dial: '+966', patternSource: r'^5\d{8}$'),
  Country(iso: 'AE', label: 'الإمارات', dial: '+971', patternSource: r'^5\d{8}$'),
  Country(iso: 'JO', label: 'الأردن', dial: '+962', patternSource: r'^7\d{8}$'),
  Country(iso: 'KW', label: 'الكويت', dial: '+965', patternSource: r'^[569]\d{7}$'),
  Country(iso: 'QA', label: 'قطر', dial: '+974', patternSource: r'^[3567]\d{7}$'),
  Country(iso: 'OM', label: 'عمان', dial: '+968', patternSource: r'^9\d{7}$'),
  Country(iso: 'BH', label: 'البحرين', dial: '+973', patternSource: r'^[36]\d{7}$'),
  Country(iso: 'LB', label: 'لبنان', dial: '+961', patternSource: r'^(3\d{7}|7\d{7}|\d{7})$'),
  Country(iso: 'IQ', label: 'العراق', dial: '+964', patternSource: r'^7\d{9}$'),
  Country(iso: 'PS', label: 'فلسطين', dial: '+970', patternSource: r'^5\d{8}$'),
  Country(iso: 'MA', label: 'المغرب', dial: '+212', patternSource: r'^[56]\d{8}$'),
  Country(iso: 'TR', label: 'تركيا', dial: '+90'),
  Country(iso: 'IR', label: 'إيران', dial: '+98'),
  Country(iso: 'DZ', label: 'الجزائر', dial: '+213'),
  Country(iso: 'TN', label: 'تونس', dial: '+216'),
  Country(iso: 'LY', label: 'ليبيا', dial: '+218'),
  Country(iso: 'SD', label: 'السودان', dial: '+249'),
  Country(iso: 'SY', label: 'سوريا', dial: '+963'),
  Country(iso: 'YE', label: 'اليمن', dial: '+967'),
  Country(iso: 'AL', label: 'ألبانيا', dial: '+355'),
  Country(iso: 'CY', label: 'قبرص', dial: '+357'),
  Country(iso: 'XK', label: 'كوسوفو', dial: '+383'),
  Country(iso: 'BA', label: 'البوسنة والهرسك', dial: '+387'),
  Country(iso: 'MK', label: 'مقدونيا', dial: '+389'),
];


/// Egypt first: the site's selector defaults to it, and so does this one.
final Country kDefaultCountry = kCountries.first;

/// Strips a pasted country code and leading zeros the way the site does, so the
/// number that goes to the server is the national number only.
String normalizeNational(String raw, Country country) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  final dial = country.dial.replaceFirst('+', '');
  if (digits.startsWith(dial) && digits.length > dial.length + 5) {
    digits = digits.substring(dial.length);
  }
  digits = digits.replaceFirst(RegExp(r'^0+'), '');
  return digits;
}

/// Null when the number is fine, otherwise the message the site would show.
String? validateNational(String national, Country country) {
  if (national.isEmpty || !RegExp(r'^[0-9]{7,15}$').hasMatch(national)) {
    return '❌ رقم موبايل غير صحيح. يجب أن يكون أرقام فقط (7 إلى 15 رقم).';
  }
  final rule = country.pattern;
  if (rule != null && !rule.hasMatch(national)) {
    return '❌ رقم موبايل غير صحيح لدولة ${country.label}. تأكد من إدخال الرقم بدون كود الدولة.';
  }
  return null;
}
