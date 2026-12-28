import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/adhkar/domain/adhkar_models.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// نافذة توليد ومشاركة بطاقة ذكر أو دعاء كصورة فنية عالية الدقة (PNG)
Future<void> showDhikrImageCardSheet({
  required BuildContext context,
  required String categoryTitle,
  required DhikrItem item,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _DhikrImageCardSheet(
      categoryTitle: categoryTitle,
      item: item,
    ),
  );
}

enum _DhikrCardTheme { emerald, parchment, night }

class _DhikrImageCardSheet extends StatefulWidget {
  const _DhikrImageCardSheet({
    required this.categoryTitle,
    required this.item,
  });

  final String categoryTitle;
  final DhikrItem item;

  @override
  State<_DhikrImageCardSheet> createState() => _DhikrImageCardSheetState();
}

class _DhikrImageCardSheetState extends State<_DhikrImageCardSheet> {
  final GlobalKey _cardKey = GlobalKey();
  _DhikrCardTheme _style = _DhikrCardTheme.emerald;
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
            text: widget.item.formattedWithTashkeel(widget.categoryTitle),
          ),
        );
      } else {
        final dir = await getTemporaryDirectory();
        final file = File(
          '${dir.path}/islam_dhikr_${DateTime.now().millisecondsSinceEpoch}.png',
        );
        await file.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            text: widget.item.formattedWithTashkeel(widget.categoryTitle),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تصدير البطاقة حالياً')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gradient = switch (_style) {
      _DhikrCardTheme.emerald => const [
          Color(0xFF073B31),
          Color(0xFF0D6E5B),
          Color(0xFF0A4D40),
        ],
      _DhikrCardTheme.parchment => const [
          Color(0xFFFBF5E6),
          Color(0xFFF3E7C9),
          Color(0xFFEAD9B3),
        ],
      _DhikrCardTheme.night => const [
          Color(0xFF081422),
          Color(0xFF132C46),
          Color(0xFF0A1B2E),
        ],
    };

    final isLight = _style == _DhikrCardTheme.parchment;
    final textColor = isLight ? const Color(0xFF211A11) : Colors.white;
    final accentColor = isLight ? AppColors.emerald : AppColors.goldDark;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'مشاركة الذكر كبطاقة مصوّرة',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          SegmentedButton<_DhikrCardTheme>(
            segments: const [
              ButtonSegment(
                value: _DhikrCardTheme.emerald,
                label: Text('زمردي'),
              ),
              ButtonSegment(
                value: _DhikrCardTheme.parchment,
                label: Text('ورقي'),
              ),
              ButtonSegment(
                value: _DhikrCardTheme.night,
                label: Text('ليلي'),
              ),
            ],
            selected: {_style},
            onSelectionChanged: (v) => setState(() => _style = v.first),
          ),
          const SizedBox(height: 16),
          RepaintBoundary(
            key: _cardKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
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
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      widget.categoryTitle,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accentColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.item.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: widget.item.text.length > 220 ? 18 : 22,
                      height: 1.95,
                      color: textColor,
                    ),
                  ),
                  if (widget.item.evidence.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      widget.item.evidence,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: textColor.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'تطبيق ${AppBranding.appNameAr} • ${AppBranding.developerNameAr}',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: textColor.withValues(alpha: 0.65),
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
