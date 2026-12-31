import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/core/utils/arabic_formatters.dart';
import 'package:islam/features/quran/domain/quran_models.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// نافذة توليد ومشاركة بطاقة آية فنية عالية الدقة (PNG) جاهزة لحالات واتساب وتيليجرام
Future<void> showAyahImageCardSheet({
  required BuildContext context,
  required QuranSurah surah,
  required QuranAyah ayah,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _AyahImageCardSheet(surah: surah, ayah: ayah),
  );
}

enum _CardStyle { emerald, parchment, night }

class _AyahImageCardSheet extends StatefulWidget {
  const _AyahImageCardSheet({required this.surah, required this.ayah});

  final QuranSurah surah;
  final QuranAyah ayah;

  @override
  State<_AyahImageCardSheet> createState() => _AyahImageCardSheetState();
}

class _AyahImageCardSheetState extends State<_AyahImageCardSheet> {
  final GlobalKey _cardKey = GlobalKey();
  _CardStyle _style = _CardStyle.emerald;
  bool _exporting = false;

  Future<void> _shareImage() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();

      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(
            text: widget.ayah.formattedWithTashkeel(widget.surah.nameAr),
          ),
        );
      } else {
        final dir = await getTemporaryDirectory();
        final file = File(
          '${dir.path}/islam_ayah_${widget.surah.number}_${widget.ayah.ayahNumber}.png',
        );
        await file.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            text: widget.ayah.formattedWithTashkeel(widget.surah.nameAr),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تصدير الصورة حالياً')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gradient = switch (_style) {
      _CardStyle.emerald => const [
          Color(0xFF073B31),
          Color(0xFF0D6E5B),
          Color(0xFF0A4D40),
        ],
      _CardStyle.parchment => const [
          Color(0xFFFBF5E6),
          Color(0xFFF3E7C9),
          Color(0xFFEAD9B3),
        ],
      _CardStyle.night => const [
          Color(0xFF081422),
          Color(0xFF132C46),
          Color(0xFF0A1B2E),
        ],
    };

    final isLightCard = _style == _CardStyle.parchment;
    final textColor = isLightCard ? const Color(0xFF211A11) : Colors.white;
    final accentColor = isLightCard ? AppColors.emerald : AppColors.goldDark;
    final ayahArNum = ArabicFormatters.formatInt(
      widget.ayah.ayahNumber,
      useArabicDigits: true,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'مشاركة الآية كبطاقة مصوّرة',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),

          // اختيار نمط البطاقة
          SegmentedButton<_CardStyle>(
            segments: const [
              ButtonSegment(value: _CardStyle.emerald, label: Text('زمردي')),
              ButtonSegment(value: _CardStyle.parchment, label: Text('ورقي')),
              ButtonSegment(value: _CardStyle.night, label: Text('ليلي')),
            ],
            selected: {_style},
            onSelectionChanged: (v) => setState(() => _style = v.first),
          ),
          const SizedBox(height: 16),

          // البطاقة الفنية القابلة للتصدير بدقة 3×
          RepaintBoundary(
            key: _cardKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: gradient,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.65),
                  width: 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.nights_stay_rounded,
                    color: accentColor,
                    size: 28,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '﴿ ${widget.ayah.uthmaniText} ﴾',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'KfgqpcHafs',
                      fontFamilyFallback: const ['AmiriQuran'],
                      fontSize: widget.ayah.uthmaniText.length > 180 ? 20 : 24,
                      height: 2.05,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      '${widget.surah.uiNameAr} • الآية $ayahArNum',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'تطبيق ${AppBranding.appNameAr} • ${AppBranding.developerNameAr}',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: textColor.withValues(alpha: 0.68),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _exporting ? null : _shareImage,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.share_rounded),
            label: const Text('مشاركة البطاقة المصوّرة'),
          ),
        ],
      ),
    );
  }
}
