enum LibraryBookType {
  poetry,
  hadith,
  prose;

  static LibraryBookType fromKey(String? key) => switch (key) {
        'poetry' => LibraryBookType.poetry,
        'hadith' => LibraryBookType.hadith,
        _ => LibraryBookType.prose,
      };

  String unitLabelAr(int count) => switch (this) {
        LibraryBookType.poetry => '$count بيتاً',
        LibraryBookType.hadith => '$count حديثاً',
        LibraryBookType.prose => '$count فصول',
      };
}

class LibraryItem {
  const LibraryItem({
    required this.number,
    this.title = '',
    this.text = '',
    this.sadr = '',
    this.ajuz = '',
  });

  final int number;
  final String title;
  final String text;
  final String sadr;
  final String ajuz;

  bool get isPoetry => sadr.isNotEmpty || ajuz.isNotEmpty;

  String get fullDisplayText {
    if (isPoetry) return '$sadr  ...  $ajuz';
    return text;
  }

  String get searchableText => '$title $text $sadr $ajuz';

  static final RegExp _tashkeelRegex = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]',
  );

  String get withoutTashkeel =>
      fullDisplayText.replaceAll(_tashkeelRegex, '');

  factory LibraryItem.fromJson(Map<String, dynamic> json) {
    return LibraryItem(
      number: (json['number'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      text: json['text'] as String? ?? '',
      sadr: json['sadr'] as String? ?? '',
      ajuz: json['ajuz'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'number': number,
        if (title.isNotEmpty) 'title': title,
        if (text.isNotEmpty) 'text': text,
        if (sadr.isNotEmpty) 'sadr': sadr,
        if (ajuz.isNotEmpty) 'ajuz': ajuz,
      };
}

class LibrarySection {
  const LibrarySection({
    required this.title,
    required this.items,
  });

  final String title;
  final List<LibraryItem> items;

  factory LibrarySection.fromJson(Map<String, dynamic> json) {
    final raw = json['items'] as List<dynamic>? ?? const [];
    return LibrarySection(
      title: json['title'] as String? ?? '',
      items: List.unmodifiable(
        raw.map((e) => LibraryItem.fromJson(e as Map<String, dynamic>)),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'items': items.map((i) => i.toJson()).toList(growable: false),
      };
}

class LibraryBook {
  const LibraryBook({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.author,
    required this.category,
    required this.type,
    required this.itemCount,
    required this.sections,
    this.isDownloadedExtra = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final String author;
  final String category;
  final LibraryBookType type;
  final int itemCount;
  final List<LibrarySection> sections;
  final bool isDownloadedExtra;

  factory LibraryBook.fromJson(
    Map<String, dynamic> json, {
    bool isDownloadedExtra = false,
  }) {
    final rawSections = json['sections'] as List<dynamic>? ?? const [];
    return LibraryBook(
      id: json['id'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String? ?? '',
      author: json['author'] as String? ?? '',
      category: json['category'] as String? ?? '',
      type: LibraryBookType.fromKey(json['type'] as String?),
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 0,
      sections: List.unmodifiable(
        rawSections
            .map((e) => LibrarySection.fromJson(e as Map<String, dynamic>)),
      ),
      isDownloadedExtra: isDownloadedExtra,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'author': author,
        'category': category,
        'type': type.name,
        'itemCount': itemCount,
        'sections': sections.map((s) => s.toJson()).toList(growable: false),
      };
}

class LibrarySearchHit {
  const LibrarySearchHit({
    required this.book,
    required this.sectionTitle,
    required this.item,
  });

  final LibraryBook book;
  final String sectionTitle;
  final LibraryItem item;
}

/// كتالوج الكتب الإسلامية الموثّقة المتاحة للتحميل حسب الطلب (تُحفظ مضغوطة للعمل 100% بدون إنترنت)
class DownloadableLibraryBook {
  const DownloadableLibraryBook({
    required this.id,
    required this.title,
    required this.author,
    required this.subtitle,
    required this.category,
    required this.approxSizeLabel,
    required this.remoteUrl,
  });

  final String id;
  final String title;
  final String author;
  final String subtitle;
  final String category;
  final String approxSizeLabel;
  final String remoteUrl;

  static const String _base =
      'https://cdn.jsdelivr.net/gh/AhmedBaset/hadith-json@main/db/by_book';

  static const List<DownloadableLibraryBook> catalog = [
    DownloadableLibraryBook(
      id: 'riyad_assalihin',
      title: 'رياض الصالحين',
      author: 'الإمام يحيى بن شرف النووي',
      subtitle: 'أشهر جامع لأحاديث الرقائق والآداب والأخلاق والعبادات (~١٨٩٦ حديثاً)',
      category: 'الحديث والرقائق',
      approxSizeLabel: '~0.6 م.ب',
      remoteUrl: '$_base/other_books/riyad_assalihin.json',
    ),
    DownloadableLibraryBook(
      id: 'bulugh_almaram',
      title: 'بلوغ المرام من أدلة الأحكام',
      author: 'الحافظ ابن حجر العسقلاني',
      subtitle: 'أصول أحاديث الأحكام الفقهية في الطهارة والصلاة والمعاملات (~١٥٦٨ حديثاً)',
      category: 'الحديث والأحكام',
      approxSizeLabel: '~0.4 م.ب',
      remoteUrl: '$_base/other_books/bulugh_almaram.json',
    ),
    DownloadableLibraryBook(
      id: 'aladab_almufrad',
      title: 'الأدب المفرد',
      author: 'الإمام محمد بن إسماعيل البخاري',
      subtitle: 'موسوعة الآداب النبوية وبرّ الوالدين وصلة الرحم وحسن الخلق (~١٣٢٢ حديثاً)',
      category: 'الحديث والرقائق',
      approxSizeLabel: '~0.4 م.ب',
      remoteUrl: '$_base/other_books/aladab_almufrad.json',
    ),
    DownloadableLibraryBook(
      id: 'shamail_muhammadiyah',
      title: 'الشمائل المحمدية',
      author: 'الإمام أبو عيسى الترمذي',
      subtitle: 'صفات النبي ﷺ الخَلقية والخُلقية وهديه في حياته اليومية (~٣٩٩ حديثاً)',
      category: 'السيرة والشمائل',
      approxSizeLabel: '~0.2 م.ب',
      remoteUrl: '$_base/other_books/shamail_muhammadiyah.json',
    ),
    DownloadableLibraryBook(
      id: 'sahih_bukhari',
      title: 'صحيح البخاري (كامل)',
      author: 'الإمام محمد بن إسماعيل البخاري',
      subtitle: 'أصح كتاب بعد كتاب الله تعالى مقسّماً على الكتب والأبواب (~٧٢٧٧ حديثاً)',
      category: 'الكتب الستة',
      approxSizeLabel: '~2.2 م.ب',
      remoteUrl: '$_base/the_9_books/bukhari.json',
    ),
    DownloadableLibraryBook(
      id: 'sahih_muslim',
      title: 'صحيح مسلم (كامل)',
      author: 'الإمام مسلم بن الحجاج النيسابوري',
      subtitle: 'ثاني أصح كتب السنة النبوية مرتباً على أبواب الدين (~٧٤٥٣ حديثاً)',
      category: 'الكتب الستة',
      approxSizeLabel: '~2.3 م.ب',
      remoteUrl: '$_base/the_9_books/muslim.json',
    ),
    DownloadableLibraryBook(
      id: 'sunan_abudawud',
      title: 'سنن أبي داود',
      author: 'الإمام أبو داود السجستاني',
      subtitle: 'من أجمع دواوين أحاديث الأحكام (~٥٢٧٤ حديثاً)',
      category: 'الكتب الستة',
      approxSizeLabel: '~1.6 م.ب',
      remoteUrl: '$_base/the_9_books/abudawud.json',
    ),
    DownloadableLibraryBook(
      id: 'jami_tirmidhi',
      title: 'جامع الترمذي',
      author: 'الإمام أبو عيسى الترمذي',
      subtitle: 'سنن الترمذي بأبواب الفقه والمناقب والتفسير (~٣٩٥٦ حديثاً)',
      category: 'الكتب الستة',
      approxSizeLabel: '~1.4 م.ب',
      remoteUrl: '$_base/the_9_books/tirmidhi.json',
    ),
    DownloadableLibraryBook(
      id: 'sunan_nasai',
      title: 'سنن النسائي (المجتبى)',
      author: 'الإمام أحمد بن شعيب النسائي',
      subtitle: 'المجتبى من السنن بدقة إسنادية عالية (~٥٧٥٨ حديثاً)',
      category: 'الكتب الستة',
      approxSizeLabel: '~1.7 م.ب',
      remoteUrl: '$_base/the_9_books/nasai.json',
    ),
    DownloadableLibraryBook(
      id: 'sunan_ibnmajah',
      title: 'سنن ابن ماجه',
      author: 'الإمام محمد بن يزيد ابن ماجه',
      subtitle: 'أحد الكتب الستة المعتمدة في الحديث النبوي (~٤٣٤١ حديثاً)',
      category: 'الكتب الستة',
      approxSizeLabel: '~1.3 م.ب',
      remoteUrl: '$_base/the_9_books/ibnmajah.json',
    ),
  ];

  static DownloadableLibraryBook? findById(String id) {
    for (final b in catalog) {
      if (b.id == id) return b;
    }
    return null;
  }
}
