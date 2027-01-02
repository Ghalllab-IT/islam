enum ReciterAudioMode {
  /// تلاوة آية بآية مع تظليل الآية وتقليب الصفحة تلقائياً وتكرار الآية للحفظ
  ayahByAyah,

  /// تلاوة سورة كاملة بجودة عالية مع التحميل للعمل بدون إنترنت
  fullSurah,
}

/// بيانات قارئ من قراء القرآن الكريم الـ ٢٤ المتاحين للبث والتحميل حسب الطلب
class QuranReciter {
  const QuranReciter({
    required this.id,
    required this.nameAr,
    required this.styleAr,
    required this.mode,
    required this.baseUrl,
    this.unavailableSurahs = const {},
    this.searchAliases = const [],
  });

  final String id;
  final String nameAr;
  final String styleAr;
  final ReciterAudioMode mode;
  final String baseUrl;
  final Set<int> unavailableSurahs;
  final List<String> searchAliases;

  bool supportsSurah(int surahNumber) =>
      !unavailableSurahs.contains(surahNumber);

  int get availableSurahCount => 114 - unavailableSurahs.length;

  /// قائمة أرقام السور المتاحة مرتّبة (1..114) لهذا القارئ
  List<int> get availableSurahNumbers => [
        for (int s = 1; s <= 114; s++)
          if (!unavailableSurahs.contains(s)) s,
      ];

  /// رابط ملف MP3 البعيد (آية بآية أو سورة كاملة)
  String remoteUrlFor(int surahNumber, int ayahNumber) {
    final s = surahNumber.toString().padLeft(3, '0');
    if (mode == ReciterAudioMode.fullSurah) {
      return '$baseUrl$s.mp3';
    }
    final a = ayahNumber.toString().padLeft(3, '0');
    return '$baseUrl$s$a.mp3';
  }

  /// اسم الملف المحلي المحفوظ على الجهاز
  String localFileNameFor(int surahNumber, int ayahNumber) {
    final s = surahNumber.toString().padLeft(3, '0');
    if (mode == ReciterAudioMode.fullSurah) {
      return '$s.mp3';
    }
    final a = ayahNumber.toString().padLeft(3, '0');
    return '$s$a.mp3';
  }

  static const String _ea = 'https://everyayah.com/data/';

  /// السور غير المسجّلة كاملةً للشيخ عبدالعزيز سحيم (المتوفّر 18 سورة كاملة برواية ورش:
  /// 1، 18، 19، 31، 49، 50، 51، 55، 56، 66، 67، 72، 75، 76، 87، 89، 100، 112)
  static const Set<int> _suhaimUnavailableSurahs = {
    2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17,
    20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30,
    32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48,
    52, 53, 54,
    57, 58, 59, 60, 61, 62, 63, 64, 65,
    68, 69, 70, 71,
    73, 74,
    77, 78, 79, 80, 81, 82, 83, 84, 85, 86,
    88,
    90, 91, 92, 93, 94, 95, 96, 97, 98, 99,
    101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111,
    113, 114,
  };

  static const List<QuranReciter> catalog = [
    // ١٩ قارئاً بنظام آية بآية (تظليل الآية + تقليب تلقائي + تكرار للحفظ)
    QuranReciter(
      id: 'alafasy',
      nameAr: 'مشاري راشد العفاسي',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Alafasy_128kbps/',
    ),
    QuranReciter(
      id: 'husary',
      nameAr: 'محمود خليل الحصري',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Husary_128kbps/',
    ),
    QuranReciter(
      id: 'husary_muallim',
      nameAr: 'محمود خليل الحصري (المعلّم)',
      styleAr: 'المصحف المعلّم للحفظ • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Husary_Muallim_128kbps/',
    ),
    QuranReciter(
      id: 'minshawy_murattal',
      nameAr: 'محمد صديق المنشاوي',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Minshawy_Murattal_128kbps/',
    ),
    QuranReciter(
      id: 'minshawy_mujawwad',
      nameAr: 'محمد صديق المنشاوي (مجوّد)',
      styleAr: 'مجوّد • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Minshawy_Mujawwad_64kbps/',
    ),
    QuranReciter(
      id: 'abdulbasit_murattal',
      nameAr: 'عبد الباسط عبد الصمد',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Abdul_Basit_Murattal_64kbps/',
    ),
    QuranReciter(
      id: 'abdulbasit_mujawwad',
      nameAr: 'عبد الباسط عبد الصمد (مجوّد)',
      styleAr: 'مجوّد • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Abdul_Basit_Mujawwad_128kbps/',
    ),
    QuranReciter(
      id: 'maher_muaiqly',
      nameAr: 'ماهر المعيقلي',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}MaherAlMuaiqly128kbps/',
    ),
    QuranReciter(
      id: 'yasser_dussary',
      nameAr: 'ياسر الدوسري',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Yasser_Ad-Dussary_128kbps/',
    ),
    QuranReciter(
      id: 'nasser_alqatami',
      nameAr: 'ناصر القطامي',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Nasser_Alqatami_128kbps/',
    ),
    QuranReciter(
      id: 'saad_ghamadi',
      nameAr: 'سعد الغامدي',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Ghamadi_40kbps/',
    ),
    QuranReciter(
      id: 'fares_abbad',
      nameAr: 'فارس عباد',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Fares_Abbad_64kbps/',
    ),
    QuranReciter(
      id: 'saood_shuraym',
      nameAr: 'سعود الشريم',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Saood_ash-Shuraym_128kbps/',
    ),
    QuranReciter(
      id: 'abdurrahman_sudais',
      nameAr: 'عبد الرحمن السديس',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Abdurrahmaan_As-Sudais_64kbps/',
    ),
    QuranReciter(
      id: 'ahmed_ajamy',
      nameAr: 'أحمد بن علي العجمي',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}ahmed_ibn_ali_al_ajamy_128kbps/',
    ),
    QuranReciter(
      id: 'abubakr_shatree',
      nameAr: 'أبو بكر الشاطري',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Abu_Bakr_Ash-Shaatree_128kbps/',
    ),
    QuranReciter(
      id: 'muhammad_ayyoub',
      nameAr: 'محمد أيوب',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Muhammad_Ayyoub_64kbps/',
    ),
    QuranReciter(
      id: 'ali_jaber',
      nameAr: 'علي جابر',
      styleAr: 'مرتّل • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Ali_Jaber_64kbps/',
    ),
    QuranReciter(
      id: 'ayman_sowaid',
      nameAr: 'أيمن رشدي سويد',
      styleAr: 'تلاوة تعليمية للتجويد • آية بآية',
      mode: ReciterAudioMode.ayahByAyah,
      baseUrl: '${_ea}Ayman_Sowaid_64kbps/',
    ),

    // ٥ قراء بنظام السور الكاملة (تحميل واستماع كامل بدون إنترنت)
    QuranReciter(
      id: 'muhammad_faqih',
      nameAr: 'محمد الفقيه',
      styleAr: 'مرتّل • سورة كاملة (١١٤ سورة)',
      mode: ReciterAudioMode.fullSurah,
      baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-faqih/r1/',
      searchAliases: ['محمد الفقيه الصنعاني', 'الفقيه'],
    ),
    QuranReciter(
      id: 'khalid_jalil',
      nameAr: 'خالد الجليل',
      styleAr: 'مرتّل • سورة كاملة (١١٤ سورة)',
      mode: ReciterAudioMode.fullSurah,
      baseUrl: 'https://cdn.mp3quran.net/audio/khalid-jalil/r1/',
      searchAliases: ['خالد بن فهد الجليل', 'الجليل'],
    ),
    QuranReciter(
      id: 'abdulaziz_suhaim',
      nameAr: 'عبدالعزيز سحيم',
      styleAr: 'ورش عن نافع • سورة كاملة (١٨ سورة)',
      mode: ReciterAudioMode.fullSurah,
      baseUrl: 'https://media.way2quran.com/abdul-aziz-shym/warsh-an-nafi/',
      unavailableSurahs: _suhaimUnavailableSurahs,
      searchAliases: [
        'عبدالعزيز السحيم',
        'عبد العزيز السحيم',
        'عبد العزيز سحيم',
        'السحيم',
        'سحيم',
      ],
    ),
    QuranReciter(
      id: 'muhammad_luhaidan',
      nameAr: 'محمد اللحيدان',
      styleAr: 'مرتّل • سورة كاملة (١١٤ سورة)',
      mode: ReciterAudioMode.fullSurah,
      baseUrl: 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/',
    ),
    QuranReciter(
      id: 'islam_sobhi',
      nameAr: 'إسلام صبحي',
      styleAr: 'مرتّل • سورة كاملة (١٠٩ سورة)',
      mode: ReciterAudioMode.fullSurah,
      baseUrl: 'https://cdn.mp3quran.net/audio/islam-sobhi/r1/',
      unavailableSurahs: {37, 39, 40, 45, 65},
    ),
  ];

  static QuranReciter byId(String? id) {
    if (id == null) return catalog.first;
    for (final r in catalog) {
      if (r.id == id) return r;
    }
    return catalog.first;
  }
}
