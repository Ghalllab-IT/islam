import 'package:flutter/material.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:islam/features/quran/domain/quran_reciter.dart';
import 'package:islam/features/quran/presentation/quran_audio_provider.dart';

/// القائمة السفلية التفاعلية في المصحف (تظهر وتختفي بلمسة واحدة على الشاشة):
/// - مشغّل القارئ الصوتي + اختيار وتحميل القراء الـ 21 + التكرار للحفظ
/// - التحكم بالتمرير التلقائي وسرعته
/// - تبديل ألوان التجويد / وضع التجويد المخطّط المكبّر
/// - بحث سريع داخل المصحف + الدخول للتسميع الصوتي
class MushafBottomDock extends StatelessWidget {
  const MushafBottomDock({
    super.key,
    required this.preset,
    required this.readerSettings,
    required this.audioState,
    required this.autoScrolling,
    required this.autoScrollPaused,
    required this.onTogglePlayAudio,
    required this.onStopAudio,
    required this.onOpenReciterSheet,
    required this.onCycleRepeat,
    this.onTogglePlaybackScope,
    this.onSwitchToAyahReciter,
    required this.onToggleAutoScroll,
    required this.onAutoScrollSpeedChanged,
    required this.onToggleTajweedColors,
    required this.onToggleTajweedLined,
    required this.onOpenSearch,
    required this.onOpenTajweedBook,
    required this.onOpenVoiceHifz,
  });

  final MushafThemePreset preset;
  final QuranReaderSettings readerSettings;
  final QuranAudioState audioState;
  final bool autoScrolling;
  final bool autoScrollPaused;
  final VoidCallback onTogglePlayAudio;
  final VoidCallback onStopAudio;
  final VoidCallback onOpenReciterSheet;
  final VoidCallback onCycleRepeat;
  final VoidCallback? onTogglePlaybackScope;
  final VoidCallback? onSwitchToAyahReciter;
  final VoidCallback onToggleAutoScroll;
  final ValueChanged<double> onAutoScrollSpeedChanged;
  final VoidCallback onToggleTajweedColors;
  final VoidCallback onToggleTajweedLined;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenTajweedBook;
  final VoidCallback onOpenVoiceHifz;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final reciter = audioState.selectedReciter;
    final isSingleAyah =
        audioState.playbackScope == QuranPlaybackScope.singleAyah;
    final repeatLabel = switch (audioState.repeatPerAyah) {
      0 => '∞',
      1 => '١×',
      3 => '٣×',
      5 => '٥×',
      _ => '${audioState.repeatPerAyah}×',
    };

    return Material(
      elevation: 10,
      color: preset.surfaceColor.withValues(alpha: 0.97),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      child: Container(
        padding: EdgeInsets.fromLTRB(14, 10, 14, bottomInset + 10),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(
            top: BorderSide(color: preset.borderColor, width: 1.1),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // مقبض علوي لطيف
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: preset.mutedTextColor.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),

            // رسالة خطأ صوتية موجزة مع زر تبديل سريع عند اختيار قارئ سورة كاملة في وضع الآية الواحدة
            if (audioState.errorMessage != null) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      audioState.errorMessage!,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: preset == MushafThemePreset.dark
                            ? Colors.redAccent.shade100
                            : Colors.red.shade800,
                      ),
                    ),
                    if (audioState.needsAyahByAyahReciter &&
                        onSwitchToAyahReciter != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          InkWell(
                            onTap: onSwitchToAyahReciter,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: preset.accentColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'التبديل للعفاسي وتشغيل الآية',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: preset == MushafThemePreset.dark
                                      ? Colors.black
                                      : Colors.white,
                                ),
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: onOpenReciterSheet,
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: preset.borderColor),
                              ),
                              child: Text(
                                'اختيار قارئ آخر',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: preset.textColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // صف مشغّل التلاوة الصوتية واختيار القارئ
            Row(
              children: [
                // زر تشغيل / إيقاف مؤقت للتلاوة
                InkWell(
                  onTap: onTogglePlayAudio,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: preset.accentColor,
                      shape: BoxShape.circle,
                    ),
                    child: audioState.isLoading
                        ? Padding(
                            padding: const EdgeInsets.all(11),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: preset == MushafThemePreset.dark
                                  ? Colors.black
                                  : Colors.white,
                            ),
                          )
                        : Icon(
                            audioState.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: preset == MushafThemePreset.dark
                                ? Colors.black
                                : Colors.white,
                            size: 25,
                          ),
                  ),
                ),
                const SizedBox(width: 8),

                // بطاقة اسم القارئ + فتح قائمة القراء الـ 21 والتحميل
                Expanded(
                  child: InkWell(
                    onTap: onOpenReciterSheet,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: preset.backgroundColor.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: preset.borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  reciter.nameAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: preset.textColor,
                                  ),
                                ),
                                Text(
                                  audioState.isOfflineSource &&
                                          audioState.currentSurah != null
                                      ? 'تشغيل محلي بدون إنترنت • اضغط لتغيير القارئ'
                                      : '${reciter.styleAr} • اضغط للتحميل والتغيير',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: preset.mutedTextColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_up_rounded,
                            size: 19,
                            color: preset.accentColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // زر تبديل وضع التلاوة (آية فقط / مستمر) لقراء آية بآية
                if (reciter.mode == ReciterAudioMode.ayahByAyah &&
                    onTogglePlaybackScope != null) ...[
                  const SizedBox(width: 5),
                  Tooltip(
                    message: isSingleAyah
                        ? 'وضع الآية فقط — اضغط للتبديل إلى تلاوة مستمرة'
                        : 'وضع التلاوة المستمرة — اضغط للتبديل إلى آية فقط',
                    child: InkWell(
                      onTap: onTogglePlaybackScope,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSingleAyah
                              ? preset.accentColor.withValues(alpha: 0.16)
                              : preset.backgroundColor.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSingleAyah
                                ? preset.accentColor
                                : preset.borderColor,
                          ),
                        ),
                        child: Text(
                          isSingleAyah ? 'آية فقط' : 'مستمر',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: isSingleAyah
                                ? preset.accentColor
                                : preset.textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                // زر تكرار الآية للحفظ (لقراء آية بآية)
                if (reciter.mode == ReciterAudioMode.ayahByAyah) ...[
                  const SizedBox(width: 5),
                  InkWell(
                    onTap: onCycleRepeat,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: audioState.repeatPerAyah != 1
                            ? AppColors.gold.withValues(alpha: 0.2)
                            : preset.backgroundColor.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: audioState.repeatPerAyah != 1
                              ? AppColors.gold
                              : preset.borderColor,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.repeat_rounded,
                            size: 14,
                            color: audioState.repeatPerAyah != 1
                                ? AppColors.gold
                                : preset.mutedTextColor,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            repeatLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: preset.textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                if (audioState.currentSurah != null) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    constraints: const BoxConstraints.tightFor(
                      width: 34,
                      height: 36,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: 'إيقاف التلاوة',
                    onPressed: onStopAudio,
                    icon: Icon(
                      Icons.stop_circle_outlined,
                      color: preset.mutedTextColor,
                      size: 21,
                    ),
                  ),
                ],
              ],
            ),

            // شريط سرعة التمرير التلقائي (عند تفعيله)
            if (autoScrolling) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    autoScrollPaused
                        ? Icons.pause_rounded
                        : Icons.swap_vert_rounded,
                    size: 17,
                    color: preset.accentColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    autoScrollPaused
                        ? 'متوقف مؤقتاً'
                        : 'السرعة ${readerSettings.autoScrollSpeed.toStringAsFixed(1)}×',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: preset.textColor,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: readerSettings.autoScrollSpeed,
                      min: 0.5,
                      max: 3.0,
                      divisions: 10,
                      activeColor: preset.accentColor,
                      onChanged: onAutoScrollSpeedChanged,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 8),

            // صف الأدوات السريعة (التمرير التلقائي، التجويد الملوّن، المخطّط المكبّر، البحث، التسميع الصوتي)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _DockActionPill(
                    icon: autoScrolling
                        ? Icons.stop_rounded
                        : Icons.play_circle_outline_rounded,
                    label: autoScrolling ? 'إيقاف التمرير' : 'تمرير تلقائي',
                    active: autoScrolling,
                    preset: preset,
                    onTap: onToggleAutoScroll,
                  ),
                  const SizedBox(width: 7),
                  _DockActionPill(
                    icon: Icons.palette_outlined,
                    label: 'تلوين التجويد',
                    active: readerSettings.tajweedColorsEnabled &&
                        !readerSettings.tajweedLinedMode,
                    preset: preset,
                    onTap: onToggleTajweedColors,
                  ),
                  const SizedBox(width: 7),
                  _DockActionPill(
                    icon: Icons.view_headline_rounded,
                    label: 'تجويد مكبّر',
                    active: readerSettings.tajweedLinedMode,
                    preset: preset,
                    onTap: onToggleTajweedLined,
                  ),
                  const SizedBox(width: 7),
                  _DockActionPill(
                    icon: Icons.mic_none_rounded,
                    label: 'التسميع الصوتي',
                    active: false,
                    preset: preset,
                    onTap: onOpenVoiceHifz,
                  ),
                  const SizedBox(width: 7),
                  _DockActionPill(
                    icon: Icons.search_rounded,
                    label: 'بحث',
                    active: false,
                    preset: preset,
                    onTap: onOpenSearch,
                  ),
                  const SizedBox(width: 7),
                  _DockActionPill(
                    icon: Icons.menu_book_outlined,
                    label: 'أحكام التجويد',
                    active: false,
                    preset: preset,
                    onTap: onOpenTajweedBook,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DockActionPill extends StatelessWidget {
  const _DockActionPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.preset,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final MushafThemePreset preset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeBg = preset.accentColor.withValues(alpha: 0.18);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: active ? activeBg : preset.backgroundColor.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? preset.accentColor : preset.borderColor,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? preset.accentColor : preset.textColor,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: active ? preset.accentColor : preset.textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
