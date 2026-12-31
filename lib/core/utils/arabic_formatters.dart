class ArabicFormatters {
  const ArabicFormatters._();

  static const List<String> _arabicDigits = [
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];

  static const List<String> gregorianMonthsAr = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static const List<String> weekdaysAr = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  static String formatDigits(String input, {required bool useArabicDigits}) {
    if (!useArabicDigits) return input;
    final buffer = StringBuffer();
    for (final codeUnit in input.codeUnits) {
      if (codeUnit >= 48 && codeUnit <= 57) {
        buffer.write(_arabicDigits[codeUnit - 48]);
      } else {
        buffer.writeCharCode(codeUnit);
      }
    }
    return buffer.toString();
  }

  static String formatInt(int value, {required bool useArabicDigits}) {
    return formatDigits(value.toString(), useArabicDigits: useArabicDigits);
  }

  static String formatTime(
    DateTime dateTime, {
    required bool use24Hour,
    required bool useArabicDigits,
  }) {
    final minute = dateTime.minute.toString().padLeft(2, '0');
    String raw;
    if (use24Hour) {
      final hour = dateTime.hour.toString().padLeft(2, '0');
      raw = '$hour:$minute';
    } else {
      final isPm = dateTime.hour >= 12;
      final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
      final hourStr = hour12.toString().padLeft(2, '0');
      final period = isPm ? 'م' : 'ص';
      raw = '$hourStr:$minute $period';
    }
    return formatDigits(raw, useArabicDigits: useArabicDigits);
  }

  /// تنسيق الوقت بشكل مدمج لبطاقات الصلوات الستة (ساعة:دقيقة + ص/م)
  static ({String time, String period}) splitTime(
    DateTime dateTime, {
    required bool use24Hour,
    required bool useArabicDigits,
  }) {
    final minute = dateTime.minute.toString().padLeft(2, '0');
    if (use24Hour) {
      final hour = dateTime.hour.toString().padLeft(2, '0');
      return (
        time: formatDigits('$hour:$minute', useArabicDigits: useArabicDigits),
        period: '',
      );
    }
    final isPm = dateTime.hour >= 12;
    final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final hourStr = hour12.toString().padLeft(2, '0');
    return (
      time: formatDigits('$hourStr:$minute', useArabicDigits: useArabicDigits),
      period: isPm ? 'م' : 'ص',
    );
  }

  static String formatDuration(
    Duration duration, {
    required bool useArabicDigits,
  }) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final hours = safe.inHours.toString().padLeft(2, '0');
    final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return formatDigits(
      '$hours:$minutes:$seconds',
      useArabicDigits: useArabicDigits,
    );
  }

  static String formatGregorianDate(
    DateTime date, {
    required bool useArabicDigits,
  }) {
    final monthName = gregorianMonthsAr[date.month - 1];
    final raw = '${date.day} $monthName ${date.year}';
    return formatDigits(raw, useArabicDigits: useArabicDigits);
  }

  static String weekdayAr(DateTime date) {
    return weekdaysAr[date.weekday - 1];
  }

  static String formatSignedOffset(
    int value, {
    required bool useArabicDigits,
  }) {
    final prefix = value > 0 ? '+' : '';
    return formatDigits('$prefix$value', useArabicDigits: useArabicDigits);
  }

  static final RegExp _arabicDiacriticsAndQuranicMarks = RegExp(
    r'[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED]',
  );

  static final RegExp _quranicMarksUnsupportedByCairo = RegExp(
    r'[\u06D6-\u06E0\u06E2-\u06ED]',
  );

  /// تنظيف اسم السورة من علامات الرسم العثماني غير المدعومة في خط الواجهة (Cairo)
  /// مثل السكون العثماني (U+06E1) الذي يقطع اتصال الحروف، وإظهاره بعربية حديثة صافية
  /// مثل «سورة النجم» و«سورة الرحمن» و«سورة آل عمران».
  static String cleanSurahNameForUi(String raw) {
    if (raw.isEmpty) return raw;
    var s = raw
        .replaceAll('\u0671', 'ا') // Alef Wasla ٱ -> ا
        .replaceAll('\u0627\u0653', 'آ') // Alef + Maddah Above -> آ
        .replaceAll('ى\u0670', 'ى') // Alif Maqsura + Dagger Alef -> ى
        .replaceAll('\u0670', '') // Remaining Dagger Alef (الرحمن)
        .replaceAll('\u0640', '') // Tatweel (المائدة)
        .replaceAll(_arabicDiacriticsAndQuranicMarks, '')
        .trim();
    if (s.endsWith('سبإ') || s.endsWith('النبإ')) {
      s = '${s.substring(0, s.length - 1)}أ';
    }
    return s;
  }

  /// تهيئة النصوص المشكّلة (مثل تفسير السعدي) للعرض السليم بخط الواجهة (Cairo)
  /// عبر تحويل السكون العثماني (U+06E1) إلى السكون القياسي (U+0652) وإزالة الرموز
  /// الوقفية القرآنية الغائبة عن خط Cairo لمنع تقطّع الحروف العربية وسط الكلمات.
  static String sanitizeForCairoFont(String raw) {
    if (raw.isEmpty) return raw;
    return raw
        .replaceAll('\u06E1', '\u0652') // Uthmani Sukun ۡ -> Standard Sukun ْ
        .replaceAll(_quranicMarksUnsupportedByCairo, '')
        .replaceAll(RegExp(r' {2,}'), ' ');
  }
}
