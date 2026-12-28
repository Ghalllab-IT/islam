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
  });

  final String id;
  final String title;
  final String subtitle;
  final String author;
  final String category;
  final LibraryBookType type;
  final int itemCount;
  final List<LibrarySection> sections;

  factory LibraryBook.fromJson(Map<String, dynamic> json) {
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
    );
  }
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
