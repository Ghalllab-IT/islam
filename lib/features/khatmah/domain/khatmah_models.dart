import 'package:islam/features/quran/domain/quran_models.dart';

/// نموذج خطة الختمة الذكية المرتبطة بـ 604 صفحة والصلوات الخمس
class KhatmahPlan {
  const KhatmahPlan({
    required this.totalDays,
    required this.currentPage,
    required this.completedWirdsCount,
    required this.startDateIso,
    required this.reminderEnabled,
    required this.reminderHour,
    required this.reminderMinute,
  });

  static const int totalPages = QuranDataset.totalPages; // 604

  final int totalDays;

  /// أول صفحة لم تُقرأ بعد (1..604)، وتساوي 605 عند إتمام الختمة بالكامل
  final int currentPage;
  final int completedWirdsCount;
  final String startDateIso;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;

  int get pagesRead => (currentPage - 1).clamp(0, totalPages);
  int get pagesRemaining => (totalPages - pagesRead).clamp(0, totalPages);
  double get progress => pagesRead / totalPages;
  int get progressPercent => (progress * 100).round().clamp(0, 100);
  bool get isCompleted => pagesRead >= totalPages;

  /// عدد الصفحات اليومية المستهدفة للختم ضمن المدة المختارة
  int get dailyTargetPages => (totalPages / totalDays.clamp(1, 365)).ceil();

  int get todayStartPage => currentPage.clamp(1, totalPages);

  int get todayEndPage {
    if (isCompleted) return totalPages;
    return (todayStartPage + dailyTargetPages - 1).clamp(1, totalPages);
  }

  int get todayWirdPages =>
      isCompleted ? 0 : (todayEndPage - todayStartPage + 1);

  /// تقسيم الورد اليومي على الصلوات الخمس (مثال: 20 صفحة = 4 صفحات بعد كل صلاة)
  int get pagesPerPrayer =>
      todayWirdPages == 0 ? 0 : (todayWirdPages / 5).ceil();

  int get estimatedDaysRemaining =>
      isCompleted ? 0 : (pagesRemaining / dailyTargetPages).ceil();

  KhatmahPlan copyWith({
    int? totalDays,
    int? currentPage,
    int? completedWirdsCount,
    String? startDateIso,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
  }) {
    return KhatmahPlan(
      totalDays: (totalDays ?? this.totalDays).clamp(1, 365),
      currentPage: (currentPage ?? this.currentPage).clamp(1, totalPages + 1),
      completedWirdsCount: completedWirdsCount ?? this.completedWirdsCount,
      startDateIso: startDateIso ?? this.startDateIso,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: (reminderHour ?? this.reminderHour).clamp(0, 23),
      reminderMinute: (reminderMinute ?? this.reminderMinute).clamp(0, 59),
    );
  }

  /// تسجيل إتمام ورد اليوم والانتقال تلقائياً لأول صفحة في الورد التالي
  KhatmahPlan completeTodayWird() {
    if (isCompleted) return this;
    final nextPage = (todayEndPage + 1).clamp(1, totalPages + 1);
    return copyWith(
      currentPage: nextPage,
      completedWirdsCount: completedWirdsCount + 1,
    );
  }

  /// مزامنة التقدم إذا قرأ المستخدم يدوياً وتجاوز الصفحة الحالية في المصحف
  KhatmahPlan syncWithReadPage(int pageNumber) {
    final targetNext = (pageNumber + 1).clamp(1, totalPages + 1);
    if (targetNext <= currentPage) return this;
    return copyWith(currentPage: targetNext);
  }

  factory KhatmahPlan.create({
    required int totalDays,
    bool reminderEnabled = false,
    int reminderHour = 20,
    int reminderMinute = 0,
    DateTime? startDate,
  }) {
    return KhatmahPlan(
      totalDays: totalDays.clamp(1, 365),
      currentPage: 1,
      completedWirdsCount: 0,
      startDateIso: (startDate ?? DateTime.now()).toIso8601String(),
      reminderEnabled: reminderEnabled,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
    );
  }

  factory KhatmahPlan.fromJson(Map<String, dynamic> json) => KhatmahPlan(
        totalDays: (json['totalDays'] as num? ?? 30).toInt(),
        currentPage: (json['currentPage'] as num? ?? 1).toInt(),
        completedWirdsCount: (json['completedWirdsCount'] as num? ?? 0).toInt(),
        startDateIso: json['startDateIso'] as String? ?? '',
        reminderEnabled: json['reminderEnabled'] as bool? ?? false,
        reminderHour: (json['reminderHour'] as num? ?? 20).toInt(),
        reminderMinute: (json['reminderMinute'] as num? ?? 0).toInt(),
      );

  Map<String, dynamic> toJson() => {
        'totalDays': totalDays,
        'currentPage': currentPage,
        'completedWirdsCount': completedWirdsCount,
        'startDateIso': startDateIso,
        'reminderEnabled': reminderEnabled,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
      };
}
