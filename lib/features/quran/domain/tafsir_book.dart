/// قائمة التفاسير المعتمدة في تطبيق «إسلام» (3 مدمجة محلياً + 6 موسوعات قابلة للتحميل للعمل بدون إنترنت)
enum TafsirBook {
  ibnKathir(
    id: 'ibn_kathir',
    shortTitle: 'ابن كثير',
    fullTitle: 'مختصر تفسير ابن كثير',
    author: 'الإمام إسماعيل بن كثير',
    isBundledOffline: true,
    assetPath: 'assets/data/tafsir_ibn_kathir.json.gz',
    remoteSlug: null,
    approxSizeLabel: 'مدمج',
  ),
  muyassar(
    id: 'muyassar',
    shortTitle: 'الميسّر',
    fullTitle: 'التفسير الميسّر',
    author: 'مجمع الملك فهد لطباعة المصحف',
    isBundledOffline: true,
    assetPath: 'assets/data/tafsir_muyassar.json.gz',
    remoteSlug: null,
    approxSizeLabel: 'مدمج',
  ),
  saadi(
    id: 'saadi',
    shortTitle: 'السعدي',
    fullTitle: 'تيسير الكريم الرحمن (تفسير السعدي)',
    author: 'الشيخ عبد الرحمن بن ناصر السعدي',
    isBundledOffline: true,
    assetPath: 'assets/data/tafsir_saadi.json.gz',
    remoteSlug: null,
    approxSizeLabel: 'مدمج',
  ),
  ibnAtiyyah(
    id: 'ibn_atiyyah',
    shortTitle: 'ابن عطية',
    fullTitle: 'المحرر الوجيز في تفسير الكتاب العزيز',
    author: 'الإمام عبد الحق بن عطية الأندلسي',
    isBundledOffline: false,
    assetPath: null,
    remoteSlug: 'al-muharrar-al-wajiz-ibn-atiyyah',
    approxSizeLabel: '≈ 6 م.ب',
  ),
  tabari(
    id: 'tabari',
    shortTitle: 'الطبري',
    fullTitle: 'جامع البيان (تفسير الطبري)',
    author: 'الإمام محمد بن جرير الطبري',
    isBundledOffline: false,
    assetPath: null,
    remoteSlug: 'ar-tafsir-al-tabari',
    approxSizeLabel: '≈ 14 م.ب',
  ),
  nasafi(
    id: 'nasafi',
    shortTitle: 'النسفي',
    fullTitle: 'مدارك التنزيل وحقائق التأويل (النسفي)',
    author: 'الإمام عبد الله بن أحمد النسفي',
    isBundledOffline: false,
    assetPath: null,
    remoteSlug: 'tafsir-al-nasafi',
    approxSizeLabel: '≈ 4 م.ب',
  ),
  zadAlMasir(
    id: 'zad_al_masir',
    shortTitle: 'زاد المسير',
    fullTitle: 'زاد المسير في علم التفسير',
    author: 'الإمام عبد الرحمن بن الجوزي',
    isBundledOffline: false,
    assetPath: null,
    remoteSlug: 'tafsir-ibn-al-jawzi',
    approxSizeLabel: '≈ 5 م.ب',
  ),
  adwaAlBayan(
    id: 'adwa_al_bayan',
    shortTitle: 'أضواء البيان',
    fullTitle: 'أضواء البيان في إيضاح القرآن بالقرآن',
    author: 'العلامة محمد الأمين الشنقيطي',
    isBundledOffline: false,
    assetPath: null,
    remoteSlug: 'adwa-al-bayan',
    approxSizeLabel: '≈ 4 م.ب',
  ),
  tahrirTanwir(
    id: 'tahrir_tanwir',
    shortTitle: 'التحرير والتنوير',
    fullTitle: 'التحرير والتنوير',
    author: 'العلامة محمد الطاهر بن عاشور',
    isBundledOffline: false,
    assetPath: null,
    remoteSlug: 'ar-tafseer-tahrir-al-tanwir',
    approxSizeLabel: '≈ 12 م.ب',
  );

  const TafsirBook({
    required this.id,
    required this.shortTitle,
    required this.fullTitle,
    required this.author,
    required this.isBundledOffline,
    required this.assetPath,
    required this.remoteSlug,
    required this.approxSizeLabel,
  });

  final String id;
  final String shortTitle;
  final String fullTitle;
  final String author;
  final bool isBundledOffline;
  final String? assetPath;
  final String? remoteSlug;
  final String approxSizeLabel;

  static TafsirBook fromId(String? id) {
    for (final book in values) {
      if (book.id == id) return book;
    }
    return TafsirBook.ibnKathir;
  }

  static List<TafsirBook> get downloadable =>
      values.where((b) => !b.isBundledOffline).toList(growable: false);
}
