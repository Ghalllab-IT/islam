import 'dart:convert';

enum SmartReminderKind {
  tasbih,
  dua,
  salawat,
  friday,
  duha,
  qiyam;

  String get arabicLabel => switch (this) {
        SmartReminderKind.tasbih => 'التسبيح والاستغفار',
        SmartReminderKind.dua => 'الأدعية المأثورة',
        SmartReminderKind.salawat => 'الصلاة على النبي ﷺ',
        SmartReminderKind.friday => 'سنن يوم الجمعة',
        SmartReminderKind.duha => 'صلاة الضحى',
        SmartReminderKind.qiyam => 'قيام الليل والوتر',
      };
}

class SmartReminderMessage {
  const SmartReminderMessage({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.virtue,
  });

  final String id;
  final SmartReminderKind kind;
  final String title;
  final String body;
  final String virtue;

  String get expandedNotificationText =>
      virtue.isEmpty ? body : '$body\n— $virtue';
}

/// مكتبة محلية موثّقة للأذكار والأدعية والصلاة على النبي ﷺ والسنن الأسبوعية واليومية
class SmartRemindersCatalog {
  const SmartRemindersCatalog._();

  static const List<SmartReminderMessage> periodicPool = [
    // 1. التسبيح والاستغفار (12 ذكراً)
    SmartReminderMessage(
      id: 't1',
      kind: SmartReminderKind.tasbih,
      title: '🌿 ذِكرٌ وتَسبيح',
      body: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      virtue: 'كلمتان خفيفتان على اللسان، ثقيلتان في الميزان، حبيبتان إلى الرحمن',
    ),
    SmartReminderMessage(
      id: 't2',
      kind: SmartReminderKind.tasbih,
      title: '✨ كنزٌ من كنوز الجنة',
      body: 'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      virtue: 'أكثر منها فإنها كنز من كنوز الجنة',
    ),
    SmartReminderMessage(
      id: 't3',
      kind: SmartReminderKind.tasbih,
      title: '🌿 استغفارٌ يفتح الأبواب',
      body: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ الَّذِي لَا إِلَٰهَ إِلَّا هُوَ الْحَيَّ الْقَيُّومَ وَأَتُوبُ إِلَيْهِ',
      virtue: 'من لزم الاستغفار جعل الله له من كل ضيق مخرجاً',
    ),
    SmartReminderMessage(
      id: 't4',
      kind: SmartReminderKind.tasbih,
      title: '🌿 الباقيات الصالحات',
      body: 'سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَٰهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ',
      virtue: 'أحبّ الكلام إلى الله تعالى',
    ),
    SmartReminderMessage(
      id: 't5',
      kind: SmartReminderKind.tasbih,
      title: '🌿 تهليلٌ وتوحيد',
      body: 'لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      virtue: 'أفضل ما قال النبي ﷺ والنبيون من قبله',
    ),
    SmartReminderMessage(
      id: 't6',
      kind: SmartReminderKind.tasbih,
      title: '🌿 غِراس الجنة',
      body: 'سُبْحَانَ اللَّهِ الْعَظِيمِ وَبِحَمْدِهِ',
      virtue: 'غُرست له بها نخلة في الجنة',
    ),
    SmartReminderMessage(
      id: 't7',
      kind: SmartReminderKind.tasbih,
      title: '🌿 تسبيح مضاعف الأجر',
      body: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ: عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ',
      virtue: 'ردّدها ثلاث مرات بقلب حاضر',
    ),
    SmartReminderMessage(
      id: 't8',
      kind: SmartReminderKind.tasbih,
      title: '🌿 الحمد لله دائماً',
      body: 'الْحَمْدُ لِلَّهِ حَمْداً كَثِيراً طَيِّباً مُبَارَكاً فِيهِ',
      virtue: 'الحمد لله تملأ الميزان وتزيد النعم',
    ),
    SmartReminderMessage(
      id: 't9',
      kind: SmartReminderKind.tasbih,
      title: '🌿 استغفارٌ خفيف',
      body: 'رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ إِنَّكَ أَنْتَ التَّوَّابُ الرَّحِيمُ',
      virtue: 'كان النبي ﷺ يقولها في المجلس الواحد مئة مرة',
    ),
    SmartReminderMessage(
      id: 't10',
      kind: SmartReminderKind.tasbih,
      title: '🌿 توكّلٌ ويقين',
      body: 'حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ',
      virtue: 'تفويض الأمر إلى الله راحة للقلب وطمأنينة',
    ),
    SmartReminderMessage(
      id: 't11',
      kind: SmartReminderKind.tasbih,
      title: '🌿 رضا بالله تعالى',
      body: 'رَضِيتُ بِاللَّهِ رَبّاً، وَبِالْإِسْلَامِ دِيناً، وَبِمُحَمَّدٍ ﷺ نَبِيّاً وَرَسُولاً',
      virtue: 'حقٌّ على الله أن يرضيه يوم القيامة',
    ),
    SmartReminderMessage(
      id: 't12',
      kind: SmartReminderKind.tasbih,
      title: '🌿 ذِكرٌ يطمئن به القلب',
      body: 'لَا إِلَٰهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ',
      virtue: 'دعوة ذي النون؛ ما دعا بها مسلم في شيء قط إلا استجاب الله له',
    ),

    // 2. الأدعية المأثورة (10 أدعية)
    SmartReminderMessage(
      id: 'd1',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاءٌ جامع',
      body: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
      virtue: 'كان أكثر دعاء النبي ﷺ',
    ),
    SmartReminderMessage(
      id: 'd2',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء الثبات',
      body: 'يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ',
      virtue: 'دعاء نبوي عظيم لثبات القلب والهداية',
    ),
    SmartReminderMessage(
      id: 'd3',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء العون على الطاعة',
      body: 'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ، وَشُكْرِكَ، وَحُسْنِ عِبَادَتِكَ',
      virtue: 'وصية النبي ﷺ لمعاذ بن جبل رضي الله عنه',
    ),
    SmartReminderMessage(
      id: 'd4',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء العفو والعافية',
      body: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ',
      virtue: 'ما سُئل الله شيئاً أحبّ إليه من العافية',
    ),
    SmartReminderMessage(
      id: 'd5',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء الهدى والغنى',
      body: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى',
      virtue: 'دعاء جامع لخيرَي الدين والدنيا (رواه مسلم)',
    ),
    SmartReminderMessage(
      id: 'd6',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء تيسير الأمور',
      body: 'اللَّهُمَّ لَا سَهْلَ إِلَّا مَا جَعَلْتَهُ سَهْلاً، وَأَنْتَ تَجْعَلُ الْحَزْنَ إِذَا شِئْتَ سَهْلاً',
      virtue: 'ردّده عند كل أمر ترجو تيسيره',
    ),
    SmartReminderMessage(
      id: 'd7',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء العلم والرزق',
      body: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْماً نَافِعاً، وَرِزْقاً طَيِّباً، وَعَمَلاً مُتَقَبَّلاً',
      virtue: 'دعاء مبارك لطلب البركة في اليوم والعمل',
    ),
    SmartReminderMessage(
      id: 'd8',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء انشراح الصدر',
      body: 'رَبِّ اشْرَحْ لِي صَدْرِي، وَيَسِّرْ لِي أَمْرِي',
      virtue: 'دعاء نبي الله موسى عليه السلام للتوفيق والسكينة',
    ),
    SmartReminderMessage(
      id: 'd9',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء الوالدين',
      body: 'رَبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيراً',
      virtue: 'لا تنسَ والديك من دعوة صادقة الآن',
    ),
    SmartReminderMessage(
      id: 'd10',
      kind: SmartReminderKind.dua,
      title: '🤲 دُعاء تفريج الكرب',
      body: 'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِي كُلَّهُ وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ',
      virtue: 'دعاء جامع لصلاح الأحوال كلها',
    ),

    // 3. الصلاة على النبي ﷺ (6 صيغ)
    SmartReminderMessage(
      id: 's1',
      kind: SmartReminderKind.salawat,
      title: '💚 صلِّ على النبي ﷺ',
      body: 'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ ﷺ',
      virtue: 'من صلّى عليّ واحدةً صلّى الله عليه بها عشراً',
    ),
    SmartReminderMessage(
      id: 's2',
      kind: SmartReminderKind.salawat,
      title: '💚 الصلاة الإبراهيمية',
      body: 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ إِنَّكَ حَمِيدٌ مَجِيدٌ',
      virtue: 'أكمل صيغ الصلاة على النبي ﷺ',
    ),
    SmartReminderMessage(
      id: 's3',
      kind: SmartReminderKind.salawat,
      title: '💚 كفاية الهم ومغفرة الذنب',
      body: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ عَدَدَ مَا ذَكَرَهُ الذَّاكِرُونَ',
      virtue: 'تُكفى همّك ويُغفر ذنبك بكثرة الصلاة عليه ﷺ',
    ),
    SmartReminderMessage(
      id: 's4',
      kind: SmartReminderKind.salawat,
      title: '💚 عطّر لسانك بالصلاة عليه ﷺ',
      body: 'صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ — اللَّهُمَّ بَارِكْ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ',
      virtue: 'أولى الناس بي يوم القيامة أكثرهم عليّ صلاة',
    ),
    SmartReminderMessage(
      id: 's5',
      kind: SmartReminderKind.salawat,
      title: '💚 عشر رحمات بلمحة',
      body: 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ عَبْدِكَ وَرَسُولِكَ النَّبِيِّ الْأُمِّيِّ وَعَلَى آلِهِ وَصَحْبِهِ وَسَلِّمْ',
      virtue: 'صلّها الآن عشر مرات لترتفع بها درجات',
    ),
    SmartReminderMessage(
      id: 's6',
      kind: SmartReminderKind.salawat,
      title: '💚 من أجمل الأذكار الآن',
      body: 'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى سَيِّدِنَا مُحَمَّدٍ فِي الْأَوَّلِينَ وَالْآخِرِينَ',
      virtue: 'إذ يرفعها الملائكة إلى الحبيب ﷺ',
    ),
  ];

  static const SmartReminderMessage fridayMorning = SmartReminderMessage(
    id: 'friday_kahf',
    kind: SmartReminderKind.friday,
    title: '🕌 جمعة مباركة — سورة الكهف والصلاة على النبي ﷺ',
    body: 'لا تنسَ قراءة سورة الكهف اليوم، وأكثر من الصلاة والسلام على نبينا محمد ﷺ.',
    virtue: 'من قرأ سورة الكهف في يوم الجمعة أضاء له من النور ما بين الجمعتين',
  );

  static const SmartReminderMessage fridayAfternoon = SmartReminderMessage(
    id: 'friday_hour',
    kind: SmartReminderKind.friday,
    title: '🤲 ساعة الاستجابة يوم الجمعة',
    body: 'اقترب المغرب؛ اغتنم آخر ساعة من عصر الجمعة بالدعاء لنفسك ووالديك وأحبابك.',
    virtue: 'فيها ساعة لا يوافقها عبد مسلم يسأل الله شيئاً إلا أعطاه إياه',
  );

  static const SmartReminderMessage duhaPrayer = SmartReminderMessage(
    id: 'duha_daily',
    kind: SmartReminderKind.duha,
    title: '☀️ تذكير صلاة الضحى',
    body: 'حان وقت صلاة الضحى — صلاة الأوّابين، ولو ركعتين خفيفتين تبارك لك في يومك.',
    virtue: 'يجزئ من ذلك ركعتان يركعهما من الضحى (صدقة عن كل مفصل)',
  );

  static const SmartReminderMessage qiyamPrayer = SmartReminderMessage(
    id: 'qiyam_daily',
    kind: SmartReminderKind.qiyam,
    title: '🌙 تذكير قيام الليل والوتر',
    body: 'أقبل الثلث الأخير من الليل؛ اغتنم سكونه بركعتين خاشعتين ودعوة صادقة قبل الفجر.',
    virtue: 'أقرب ما يكون الرب من العبد في جوف الليل الآخر',
  );

  /// عينات جاهزة للمعاينة والتجربة الفورية في شاشة التذكيرات
  static List<SmartReminderMessage> get previewSamples => [
        periodicPool[0], // تسبيح
        periodicPool[12], // دعاء جامع
        periodicPool[22], // صلاة على النبي ﷺ
        fridayMorning, // يوم الجمعة
        duhaPrayer, // صلاة الضحى
        qiyamPrayer, // قيام الليل
      ];
}

/// إعدادات التذكيرات الدورية والسنن (تُحفظ محلياً في SharedPreferences)
class SmartRemindersSettings {
  const SmartRemindersSettings({
    this.periodicEnabled = true,
    this.periodicIntervalHours = 2,
    this.quietStartHour = 22,
    this.quietEndHour = 7,
    this.includeTasbih = true,
    this.includeDuas = true,
    this.includeSalawat = true,
    this.fridayEnabled = true,
    this.fridayHour = 9,
    this.fridayMinute = 30,
    this.duhaEnabled = true,
    this.duhaHour = 9,
    this.duhaMinute = 0,
    this.qiyamEnabled = false,
    this.qiyamHour = 3,
    this.qiyamMinute = 0,
  });

  final bool periodicEnabled;
  final int periodicIntervalHours;
  final int quietStartHour;
  final int quietEndHour;
  final bool includeTasbih;
  final bool includeDuas;
  final bool includeSalawat;

  final bool fridayEnabled;
  final int fridayHour;
  final int fridayMinute;

  final bool duhaEnabled;
  final int duhaHour;
  final int duhaMinute;

  final bool qiyamEnabled;
  final int qiyamHour;
  final int qiyamMinute;

  static const List<int> supportedIntervals = [1, 2, 3, 4, 6];

  List<SmartReminderMessage> get activePeriodicPool {
    final items = SmartRemindersCatalog.periodicPool.where((m) {
      return switch (m.kind) {
        SmartReminderKind.tasbih => includeTasbih,
        SmartReminderKind.dua => includeDuas,
        SmartReminderKind.salawat => includeSalawat,
        _ => false,
      };
    }).toList();
    return items.isEmpty ? SmartRemindersCatalog.periodicPool : items;
  }

  /// يتحقق هل الساعة تقع ضمن وقت الهدوء الليلي (مثل 22:00 → 07:00)
  bool isQuietHour(int hour) {
    if (quietStartHour == quietEndHour) return false;
    if (quietStartHour > quietEndHour) {
      return hour >= quietStartHour || hour < quietEndHour;
    }
    return hour >= quietStartHour && hour < quietEndHour;
  }

  int get activeSunnahCount =>
      (fridayEnabled ? 1 : 0) + (duhaEnabled ? 1 : 0) + (qiyamEnabled ? 1 : 0);

  SmartRemindersSettings copyWith({
    bool? periodicEnabled,
    int? periodicIntervalHours,
    int? quietStartHour,
    int? quietEndHour,
    bool? includeTasbih,
    bool? includeDuas,
    bool? includeSalawat,
    bool? fridayEnabled,
    int? fridayHour,
    int? fridayMinute,
    bool? duhaEnabled,
    int? duhaHour,
    int? duhaMinute,
    bool? qiyamEnabled,
    int? qiyamHour,
    int? qiyamMinute,
  }) {
    return SmartRemindersSettings(
      periodicEnabled: periodicEnabled ?? this.periodicEnabled,
      periodicIntervalHours:
          periodicIntervalHours ?? this.periodicIntervalHours,
      quietStartHour: quietStartHour ?? this.quietStartHour,
      quietEndHour: quietEndHour ?? this.quietEndHour,
      includeTasbih: includeTasbih ?? this.includeTasbih,
      includeDuas: includeDuas ?? this.includeDuas,
      includeSalawat: includeSalawat ?? this.includeSalawat,
      fridayEnabled: fridayEnabled ?? this.fridayEnabled,
      fridayHour: fridayHour ?? this.fridayHour,
      fridayMinute: fridayMinute ?? this.fridayMinute,
      duhaEnabled: duhaEnabled ?? this.duhaEnabled,
      duhaHour: duhaHour ?? this.duhaHour,
      duhaMinute: duhaMinute ?? this.duhaMinute,
      qiyamEnabled: qiyamEnabled ?? this.qiyamEnabled,
      qiyamHour: qiyamHour ?? this.qiyamHour,
      qiyamMinute: qiyamMinute ?? this.qiyamMinute,
    );
  }

  Map<String, dynamic> toJson() => {
        'periodicEnabled': periodicEnabled,
        'periodicIntervalHours': periodicIntervalHours,
        'quietStartHour': quietStartHour,
        'quietEndHour': quietEndHour,
        'includeTasbih': includeTasbih,
        'includeDuas': includeDuas,
        'includeSalawat': includeSalawat,
        'fridayEnabled': fridayEnabled,
        'fridayHour': fridayHour,
        'fridayMinute': fridayMinute,
        'duhaEnabled': duhaEnabled,
        'duhaHour': duhaHour,
        'duhaMinute': duhaMinute,
        'qiyamEnabled': qiyamEnabled,
        'qiyamHour': qiyamHour,
        'qiyamMinute': qiyamMinute,
      };

  String toJsonString() => jsonEncode(toJson());

  factory SmartRemindersSettings.fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const SmartRemindersSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return SmartRemindersSettings(
        periodicEnabled: (map['periodicEnabled'] as bool?) ?? true,
        periodicIntervalHours:
            ((map['periodicIntervalHours'] as num?)?.toInt() ?? 2).clamp(1, 12),
        quietStartHour:
            ((map['quietStartHour'] as num?)?.toInt() ?? 22).clamp(0, 23),
        quietEndHour:
            ((map['quietEndHour'] as num?)?.toInt() ?? 7).clamp(0, 23),
        includeTasbih: (map['includeTasbih'] as bool?) ?? true,
        includeDuas: (map['includeDuas'] as bool?) ?? true,
        includeSalawat: (map['includeSalawat'] as bool?) ?? true,
        fridayEnabled: (map['fridayEnabled'] as bool?) ?? true,
        fridayHour: ((map['fridayHour'] as num?)?.toInt() ?? 9).clamp(0, 23),
        fridayMinute:
            ((map['fridayMinute'] as num?)?.toInt() ?? 30).clamp(0, 59),
        duhaEnabled: (map['duhaEnabled'] as bool?) ?? true,
        duhaHour: ((map['duhaHour'] as num?)?.toInt() ?? 9).clamp(0, 23),
        duhaMinute: ((map['duhaMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
        qiyamEnabled: (map['qiyamEnabled'] as bool?) ?? false,
        qiyamHour: ((map['qiyamHour'] as num?)?.toInt() ?? 3).clamp(0, 23),
        qiyamMinute: ((map['qiyamMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      );
    } catch (_) {
      return const SmartRemindersSettings();
    }
  }
}

class ScheduledSmartReminderSlot {
  const ScheduledSmartReminderSlot({
    required this.id,
    required this.scheduledAt,
    required this.message,
  });

  final int id;
  final DateTime scheduledAt;
  final SmartReminderMessage message;
}

/// مولّد نقي لمواعيد التذكيرات الدورية المتجددة (قابل للاختبار بالكامل بدون اعتماد على النظام)
class SmartRemindersScheduleBuilder {
  const SmartRemindersScheduleBuilder._();

  static const int periodicBaseId = 8100;
  static const int maxPeriodicSlots = 36;
  static const int fridayMorningId = 8201;
  static const int fridayAfternoonId = 8202;
  static const int duhaId = 8203;
  static const int qiyamId = 8204;

  static List<ScheduledSmartReminderSlot> buildPeriodicSlots({
    required SmartRemindersSettings settings,
    required DateTime now,
    int maxSlots = maxPeriodicSlots,
  }) {
    if (!settings.periodicEnabled) return const [];
    final pool = settings.activePeriodicPool;
    if (pool.isEmpty) return const [];

    final interval = settings.periodicIntervalHours.clamp(1, 12);
    final slots = <ScheduledSmartReminderSlot>[];

    // نبدأ من رأس الساعة القادمة + هامش بسيط حتى تكون المواعيد مرتّبة وواضحة
    var cursor = DateTime(now.year, now.month, now.day, now.hour).add(
      Duration(hours: interval),
    );
    // توزيع متجدد يعتمد على اليوم حتى لا تتكرر نفس العبارة في أول إشعار كل يوم
    final daySeed = now.year * 372 + now.month * 31 + now.day;

    int guard = 0;
    while (slots.length < maxSlots && guard < 400) {
      guard++;
      if (!settings.isQuietHour(cursor.hour)) {
        final msgIndex = (daySeed + slots.length) % pool.length;
        slots.add(
          ScheduledSmartReminderSlot(
            id: periodicBaseId + slots.length,
            scheduledAt: cursor,
            message: pool[msgIndex],
          ),
        );
      }
      cursor = cursor.add(Duration(hours: interval));
    }

    return slots;
  }

  /// يحسب أقرب موعد قادم ليوم الجمعة في الساعة والدقيقة المحددة
  static DateTime nextFridayAt(DateTime now, int hour, int minute) {
    final daysUntilFriday = (DateTime.friday - now.weekday + 7) % 7;
    var candidate = DateTime(
      now.year,
      now.month,
      now.day + daysUntilFriday,
      hour,
      minute,
    );
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 7));
    }
    return candidate;
  }

  /// يحسب أقرب موعد يومي قادم في الساعة والدقيقة المحددة
  static DateTime nextDailyAt(DateTime now, int hour, int minute) {
    var candidate = DateTime(now.year, now.month, now.day, hour, minute);
    if (!candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }
}
