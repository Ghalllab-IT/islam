import 'package:flutter/material.dart';

enum TasbihMode {
  beads('beads'),
  counter('counter');

  const TasbihMode(this.key);
  final String key;

  static TasbihMode fromKey(String? key) => TasbihMode.values.firstWhere(
        (m) => m.key == key,
        orElse: () => TasbihMode.beads,
      );
}

/// ألوان خرزات السبحة الأربعة الفاخرة
enum TasbihBeadTheme {
  emerald(
    key: 'emerald',
    arabicName: 'زمردي',
    highlight: Color(0xFF56E2C0),
    mid: Color(0xFF0D6E5B),
    shadow: Color(0xFF05332A),
  ),
  goldAmber(
    key: 'goldAmber',
    arabicName: 'كهرماني ذهبي',
    highlight: Color(0xFFFFE7A8),
    mid: Color(0xFFD49B2A),
    shadow: Color(0xFF6B470C),
  ),
  nightNavy(
    key: 'nightNavy',
    arabicName: 'كحلي ليلي',
    highlight: Color(0xFF8BBCE8),
    mid: Color(0xFF1A3E63),
    shadow: Color(0xFF071626),
  ),
  pearl(
    key: 'pearl',
    arabicName: 'لؤلؤي',
    highlight: Color(0xFFFFFFFF),
    mid: Color(0xFFD8D3C5),
    shadow: Color(0xFF8C8472),
  );

  const TasbihBeadTheme({
    required this.key,
    required this.arabicName,
    required this.highlight,
    required this.mid,
    required this.shadow,
  });

  final String key;
  final String arabicName;
  final Color highlight;
  final Color mid;
  final Color shadow;

  static TasbihBeadTheme fromKey(String? key) =>
      TasbihBeadTheme.values.firstWhere(
        (t) => t.key == key,
        orElse: () => TasbihBeadTheme.emerald,
      );
}

class TasbihItem {
  const TasbihItem({
    required this.id,
    required this.text,
    required this.target,
    required this.virtue,
    this.isCustom = false,
  });

  final String id;
  final String text;

  /// 0 يعني عدّاد مفتوح بلا حد
  final int target;
  final String virtue;
  final bool isCustom;

  TasbihItem copyWith({
    String? text,
    int? target,
    String? virtue,
  }) =>
      TasbihItem(
        id: id,
        text: text ?? this.text,
        target: target ?? this.target,
        virtue: virtue ?? this.virtue,
        isCustom: isCustom,
      );

  factory TasbihItem.fromJson(Map<String, dynamic> json) => TasbihItem(
        id: json['id'] as String? ?? '',
        text: json['text'] as String? ?? '',
        target: ((json['target'] as num?) ?? 33).toInt().clamp(0, 10000),
        virtue: json['virtue'] as String? ?? '',
        isCustom: json['isCustom'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'target': target,
        'virtue': virtue,
        'isCustom': isCustom,
      };
}

class TasbihState {
  const TasbihState({
    required this.items,
    required this.selectedId,
    required this.currentCount,
    required this.todayTotal,
    required this.todayDateKey,
    required this.lifetimeTotal,
    required this.mode,
    required this.beadTheme,
    required this.hapticEnabled,
  });

  final List<TasbihItem> items;
  final String selectedId;
  final int currentCount;
  final int todayTotal;
  final String todayDateKey;
  final int lifetimeTotal;
  final TasbihMode mode;
  final TasbihBeadTheme beadTheme;
  final bool hapticEnabled;

  TasbihItem get activeItem => items.firstWhere(
        (i) => i.id == selectedId,
        orElse: () => items.first,
      );

  bool get justHitTarget =>
      activeItem.target > 0 &&
      currentCount > 0 &&
      currentCount % activeItem.target == 0;

  double get cycleProgress {
    final t = activeItem.target;
    if (t <= 0) return 0;
    if (currentCount == 0) return 0;
    final rem = currentCount % t;
    return rem == 0 ? 1.0 : rem / t;
  }

  TasbihState copyWith({
    List<TasbihItem>? items,
    String? selectedId,
    int? currentCount,
    int? todayTotal,
    String? todayDateKey,
    int? lifetimeTotal,
    TasbihMode? mode,
    TasbihBeadTheme? beadTheme,
    bool? hapticEnabled,
  }) {
    return TasbihState(
      items: items ?? this.items,
      selectedId: selectedId ?? this.selectedId,
      currentCount: currentCount ?? this.currentCount,
      todayTotal: todayTotal ?? this.todayTotal,
      todayDateKey: todayDateKey ?? this.todayDateKey,
      lifetimeTotal: lifetimeTotal ?? this.lifetimeTotal,
      mode: mode ?? this.mode,
      beadTheme: beadTheme ?? this.beadTheme,
      hapticEnabled: hapticEnabled ?? this.hapticEnabled,
    );
  }

  static const List<TasbihItem> builtInPresets = [
    TasbihItem(
      id: 'ts_1',
      text: 'سُبْحَانَ اللَّهِ',
      target: 33,
      virtue:
          '«يُسبّح مائة تسبيحة فيُكتب له ألف حسنة أو يُحط عنه ألف خطيئة». (صحيح مسلم 2698).',
    ),
    TasbihItem(
      id: 'ts_2',
      text: 'الْحَمْدُ لِلَّهِ',
      target: 33,
      virtue: '«والحمد لله تملأ الميزان». (صحيح مسلم 223).',
    ),
    TasbihItem(
      id: 'ts_3',
      text: 'اللَّهُ أَكْبَرُ',
      target: 33,
      virtue:
          'من الباقيات الصالحات وأحب الكلام إلى الله، وختام تسبيح دبر كل صلاة. (صحيح مسلم 597).',
    ),
    TasbihItem(
      id: 'ts_4',
      text: 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
      target: 100,
      virtue:
          'عن الأغر المزني أن رسول الله صلى الله عليه وسلم قال: «إني لأستغفر الله في اليوم مائة مرة». (صحيح مسلم 2702).',
    ),
    TasbihItem(
      id: 'ts_5',
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      target: 100,
      virtue:
          '«كلمتان حبيبتان إلى الرحمن، خفيفتان على اللسان، ثقيلتان في الميزان». (صحيح البخاري 7563، صحيح مسلم 2694).',
    ),
    TasbihItem(
      id: 'ts_6',
      text:
          'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      target: 100,
      virtue:
          '«كانت له عدل عشر رقاب وحرزاً من الشيطان يومه ذلك حتى يمسي». (صحيح البخاري 3293، صحيح مسلم 2691).',
    ),
    TasbihItem(
      id: 'ts_7',
      text: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      target: 33,
      virtue: '«كنز من كنوز الجنة». (صحيح البخاري 6384، صحيح مسلم 2704).',
    ),
    TasbihItem(
      id: 'ts_8',
      text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      target: 100,
      virtue: '«من صلى عليّ واحدة صلى الله عليه عشراً». (صحيح مسلم 408).',
    ),
  ];
}
