import 'dart:convert';

import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// التخزين المحلي لموضع القراءة الأخير والعلامات المرجعية وإعدادات القارئ
class QuranStorageRepository {
  const QuranStorageRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _kLastRead = 'quran_last_read_json';
  static const _kBookmarks = 'quran_bookmarks_json';
  static const _kFontSize = 'quran_reader_font_size';
  static const _kReadingMode = 'quran_reader_mode';
  static const _kThemePreset = 'quran_reader_theme';
  static const _kAutoScrollSpeed = 'quran_reader_autoscroll_speed';
  static const _kHifzMode = 'quran_reader_hifz_mode';
  static const _kKeepAwake = 'quran_reader_keep_awake';
  static const _kPaperMushafLayout = 'quran_reader_paper_mushaf';
  static const _kTajweedColors = 'quran_reader_tajweed_colors';
  static const _kTajweedLined = 'quran_reader_tajweed_lined';
  static const _kMushafEdition = 'quran_reader_edition_v1';
  static const _kShowGharib = 'quran_reader_show_gharib_v1';

  LastReadPosition? loadLastRead() {
    final raw = _prefs.getString(_kLastRead);
    if (raw == null || raw.isEmpty) return null;
    try {
      return LastReadPosition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLastRead(LastReadPosition position) async {
    await _prefs.setString(_kLastRead, jsonEncode(position.toJson()));
  }

  List<QuranBookmark> loadBookmarks() {
    final raw = _prefs.getString(_kBookmarks);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => QuranBookmark.fromJson(e as Map<String, dynamic>))
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveBookmarks(List<QuranBookmark> bookmarks) async {
    await _prefs.setString(
      _kBookmarks,
      jsonEncode(bookmarks.map((b) => b.toJson()).toList(growable: false)),
    );
  }

  QuranReaderSettings loadReaderSettings() {
    final defaults = QuranReaderSettings.defaults();
    return QuranReaderSettings(
      fontSize:
          (_prefs.getDouble(_kFontSize) ?? defaults.fontSize).clamp(18.0, 44.0),
      readingMode: MushafReadingMode.fromKey(_prefs.getString(_kReadingMode)),
      themePreset: MushafThemePreset.fromKey(_prefs.getString(_kThemePreset)),
      autoScrollSpeed:
          (_prefs.getDouble(_kAutoScrollSpeed) ?? defaults.autoScrollSpeed)
              .clamp(0.5, 3.0),
      hifzPeekMode: _prefs.getBool(_kHifzMode) ?? defaults.hifzPeekMode,
      keepScreenAwake: _prefs.getBool(_kKeepAwake) ?? defaults.keepScreenAwake,
      mushafEdition:
          MushafEdition.fromKey(_prefs.getString(_kMushafEdition)),
      usePaperMushafLayout:
          _prefs.getBool(_kPaperMushafLayout) ?? defaults.usePaperMushafLayout,
      tajweedColorsEnabled:
          _prefs.getBool(_kTajweedColors) ?? defaults.tajweedColorsEnabled,
      tajweedLinedMode:
          _prefs.getBool(_kTajweedLined) ?? defaults.tajweedLinedMode,
      showGharibWords:
          _prefs.getBool(_kShowGharib) ?? defaults.showGharibWords,
    );
  }

  Future<void> saveReaderSettings(QuranReaderSettings settings) async {
    await _prefs.setDouble(_kFontSize, settings.fontSize);
    await _prefs.setString(_kReadingMode, settings.readingMode.key);
    await _prefs.setString(_kThemePreset, settings.themePreset.key);
    await _prefs.setDouble(_kAutoScrollSpeed, settings.autoScrollSpeed);
    await _prefs.setBool(_kHifzMode, settings.hifzPeekMode);
    await _prefs.setBool(_kKeepAwake, settings.keepScreenAwake);
    await _prefs.setString(_kMushafEdition, settings.mushafEdition.key);
    await _prefs.setBool(_kPaperMushafLayout, settings.usePaperMushafLayout);
    await _prefs.setBool(_kTajweedColors, settings.tajweedColorsEnabled);
    await _prefs.setBool(_kTajweedLined, settings.tajweedLinedMode);
    await _prefs.setBool(_kShowGharib, settings.showGharibWords);
  }
}
