import 'package:flutter/foundation.dart';

@immutable
class Language {
  const Language({
    required this.code,        // Google `tl` code
    required this.englishName,
    required this.nativeName,  // shown in the picker
    required this.flag,        // emoji flag
  });

  final String code;
  final String englishName;
  final String nativeName;
  final String flag;
}

/// Exactly ten languages, in the fixed order required by 10.3.
const List<Language> kLanguages = [
  Language(code: 'en', englishName: 'English',    nativeName: 'English',     flag: '🇬🇧'),
  Language(code: 'uk', englishName: 'Ukrainian',  nativeName: 'Українська',  flag: '🇺🇦'),
  Language(code: 'pl', englishName: 'Polish',     nativeName: 'Polski',      flag: '🇵🇱'),
  Language(code: 'de', englishName: 'German',     nativeName: 'Deutsch',     flag: '🇩🇪'),
  Language(code: 'es', englishName: 'Spanish',    nativeName: 'Español',     flag: '🇪🇸'),
  Language(code: 'fr', englishName: 'French',     nativeName: 'Français',    flag: '🇫🇷'),
  Language(code: 'it', englishName: 'Italian',    nativeName: 'Italiano',    flag: '🇮🇹'),
  Language(code: 'pt', englishName: 'Portuguese', nativeName: 'Português',   flag: '🇵🇹'),
  Language(code: 'bg', englishName: 'Bulgarian',  nativeName: 'Български',   flag: '🇧🇬'),
  Language(code: 'sr', englishName: 'Serbian',    nativeName: 'Srpski',      flag: '🇷🇸'),
];
