import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/config/app_branding.dart';
import 'package:islam/core/services/auth_service.dart';
import 'package:islam/core/services/dynamic_content_service.dart';
import 'package:islam/core/theme/app_colors.dart';

/// لوحة المسؤول الخاصة بحساب ghalab8989@gmail.com فقط:
/// 1. إدارة الأذكار المتجددة (إضافة / تعديل / حذف — تتزامن بالكيلوبايت لكل المستخدمين)
/// 2. إرسال إشعارات فورية عبر FCM
/// 3. إرسال إشعار بوجود تحديث جديد
/// 4. متابعة إحصائيات المستخدمين والأجهزة النشطة والتنزيلات
class AdminPanelScreen extends ConsumerStatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  ConsumerState<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends ConsumerState<AdminPanelScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;

    if (!auth.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('لوحة المسؤول')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, size: 48, color: Colors.grey),
                SizedBox(height: 12),
                Text(
                  'هذه الواجهة مخصّصة لحساب المسؤول الموثّق فقط.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة المسؤول'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: primary,
          labelColor: primary,
          tabs: const [
            Tab(icon: Icon(Icons.auto_awesome_rounded, size: 18), text: 'الأذكار'),
            Tab(icon: Icon(Icons.notifications_active_rounded, size: 18), text: 'إشعار عام'),
            Tab(icon: Icon(Icons.system_update_rounded, size: 18), text: 'إشعار تحديث'),
            Tab(icon: Icon(Icons.analytics_rounded, size: 18), text: 'الإحصائيات'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _AdminAdhkarTab(),
          _AdminNotificationsTab(mode: 'general'),
          _AdminNotificationsTab(mode: 'update'),
          _AdminStatsTab(),
        ],
      ),
    );
  }
}

const _kAdminCategoryLabels = <String, String>{
  'morning': 'أذكار الصباح',
  'evening': 'أذكار المساء',
  'after_prayer': 'أذكار بعد الصلاة',
  'sleep': 'أذكار النوم',
  'waking': 'أذكار الاستيقاظ',
  'dynamic': 'قسم «أذكار متجدّدة»',
};

/// تبويب 1: إدارة الأذكار المتجددة (تُضاف وتُعدّل وتُحذف وتتزامن بالكيلوبايت)
class _AdminAdhkarTab extends ConsumerStatefulWidget {
  const _AdminAdhkarTab();

  @override
  ConsumerState<_AdminAdhkarTab> createState() => _AdminAdhkarTabState();
}

class _AdminAdhkarTabState extends ConsumerState<_AdminAdhkarTab> {
  List<DynamicDhikrItem> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final resp = await ref.read(authProvider.notifier).adminRequest(
            method: 'GET',
            path: '/api/admin/adhkar',
          );
      final raw = resp['items'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _items = raw
            .whereType<Map<String, dynamic>>()
            .map(DynamicDhikrItem.fromJson)
            .toList(growable: false);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _openEditor({DynamicDhikrItem? existing}) async {
    String categoryId = existing?.categoryId ?? 'dynamic';
    if (!_kAdminCategoryLabels.containsKey(categoryId)) categoryId = 'dynamic';
    final textCtrl = TextEditingController(text: existing?.text ?? '');
    final countCtrl =
        TextEditingController(text: (existing?.count ?? 1).toString());
    final virtueCtrl = TextEditingController(text: existing?.virtue ?? '');
    final refCtrl = TextEditingController(text: existing?.reference ?? '');
    bool sendPush = false;
    bool saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                4,
                18,
                MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null ? 'إضافة ذكر جديد' : 'تعديل الذكر',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: categoryId,
                      decoration: const InputDecoration(
                        labelText: 'القسم',
                        border: OutlineInputBorder(),
                      ),
                      items: _kAdminCategoryLabels.entries
                          .map(
                            (e) => DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => categoryId = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: textCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'نص الذكر *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: countCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'عدد التكرار',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: refCtrl,
                            decoration: const InputDecoration(
                              labelText: 'المصدر / التخريج (اختياري)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: virtueCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'الفضل أو الفائدة (اختياري)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (existing == null) ...[
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('إرسال إشعار فوري للمستخدمين'),
                        subtitle: const Text(
                          'افتراضياً يتزامن الذكر بصمت بالكيلوبايت عند فتح الإنترنت',
                        ),
                        value: sendPush,
                        onChanged: (v) => setSheetState(() => sendPush = v),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: saving
                          ? null
                          : () async {
                              final txt = textCtrl.text.trim();
                              if (txt.length < 3) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text('يرجى كتابة نص الذكر أولاً'),
                                  ),
                                );
                                return;
                              }
                              setSheetState(() => saving = true);
                              try {
                                final body = {
                                  'categoryId': categoryId,
                                  'text': txt,
                                  'count': int.tryParse(countCtrl.text.trim()) ?? 1,
                                  'virtue': virtueCtrl.text.trim(),
                                  'reference': refCtrl.text.trim(),
                                  'sendPush': sendPush,
                                };
                                if (existing == null) {
                                  await ref.read(authProvider.notifier).adminRequest(
                                        method: 'POST',
                                        path: '/api/admin/adhkar',
                                        body: body,
                                      );
                                } else {
                                  await ref.read(authProvider.notifier).adminRequest(
                                        method: 'PUT',
                                        path: '/api/admin/adhkar/${existing.id}',
                                        body: body,
                                      );
                                }
                                if (ctx.mounted) Navigator.of(ctx).pop(true);
                              } catch (e) {
                                setSheetState(() => saving = false);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text('خطأ: $e')),
                                  );
                                }
                              }
                            },
                      icon: saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_upload_rounded),
                      label: Text(existing == null ? 'نشر الذكر الآن' : 'حفظ التعديلات'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true) {
      await _load();
      await ref.read(dynamicContentProvider.notifier).syncNow();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم الحفظ والمزامنة! سيظهر الذكر تلقائياً لدى المستخدمين.'),
          ),
        );
      }
    }
  }

  Future<void> _deleteItem(DynamicDhikrItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الذكر'),
        content: const Text('هل تريد حذف هذا الذكر من القائمة المتجددة لدى الجميع؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(authProvider.notifier).adminRequest(
            method: 'DELETE',
            path: '/api/admin/adhkar/${item.id}',
          );
      await _load();
      await ref.read(dynamicContentProvider.notifier).syncNow();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تعذّر الحذف: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('إضافة ذكر'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: const [
                            SizedBox(height: 60),
                            Icon(Icons.auto_awesome_outlined, size: 48, color: Colors.grey),
                            SizedBox(height: 12),
                            Text(
                              'لا توجد أذكار متجددة بعد.\nاضغط «إضافة ذكر» لإضافة ذكر جديد يصل لكل المستخدمين بالكيلوبايت.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
                          itemCount: _items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (_, idx) {
                            final item = _items[idx];
                            final catLabel =
                                _kAdminCategoryLabels[item.categoryId] ??
                                    item.categoryId;
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Chip(
                                          label: Text(
                                            '$catLabel • ${item.count}×',
                                            style: const TextStyle(fontSize: 11.5),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          tooltip: 'تعديل',
                                          onPressed: () =>
                                              _openEditor(existing: item),
                                          icon: const Icon(Icons.edit_outlined, size: 20),
                                        ),
                                        IconButton(
                                          tooltip: 'حذف',
                                          onPressed: () => _deleteItem(item),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 20,
                                            color: Colors.redAccent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.text,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        height: 1.7,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (item.virtue.isNotEmpty ||
                                        item.reference.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        [item.virtue, item.reference]
                                            .where((s) => s.isNotEmpty)
                                            .join(' • '),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.color,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

/// تبويبا 2 و 3: إرسال إشعار عام أو إشعار تحديث عبر FCM + السجل
class _AdminNotificationsTab extends ConsumerStatefulWidget {
  const _AdminNotificationsTab({required this.mode});
  final String mode; // 'general' | 'update'

  @override
  ConsumerState<_AdminNotificationsTab> createState() =>
      _AdminNotificationsTabState();
}

class _AdminNotificationsTabState
    extends ConsumerState<_AdminNotificationsTab> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _versionCtrl = TextEditingController(text: AppBranding.appVersion);

  List<Map<String, dynamic>> _history = const [];
  bool _loading = true;
  bool _sending = false;

  bool get _isUpdate => widget.mode == 'update';

  @override
  void initState() {
    super.initState();
    if (_isUpdate) {
      _titleCtrl.text = 'تحديث جديد متاح لتطبيق إسلام';
      _bodyCtrl.text =
          'يتوفر الآن الإصدار ${AppBranding.appVersion} بميزات وتحسينات جديدة. افتح التطبيق للتحديث بضغطة واحدة.';
    }
    unawaited(_load());
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _versionCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final resp = await ref.read(authProvider.notifier).adminRequest(
            method: 'GET',
            path: '/api/admin/notifications',
          );
      final raw = resp['items'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _history = raw
            .whereType<Map<String, dynamic>>()
            .where((m) => (m['type'] ?? 'general') == widget.mode)
            .toList(growable: false);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.length < 2 || body.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى كتابة عنوان ونص الإشعار')),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      final resp = await ref.read(authProvider.notifier).adminRequest(
            method: 'POST',
            path: '/api/admin/notifications',
            body: {
              'type': widget.mode,
              'title': title,
              'body': body,
              'targetVersion': _isUpdate ? _versionCtrl.text.trim() : '',
            },
          );
      final fcm = resp['fcm'] as Map<String, dynamic>?;
      final fcmSent = fcm?['sent'] == true;
      if (!_isUpdate) {
        _titleCtrl.clear();
        _bodyCtrl.clear();
      }
      await _load();
      // مزامنة فورية ليصل الإشعار مباشرة دون انتظار
      unawaited(
        ref
            .read(dynamicContentProvider.notifier)
            .syncNow(notifyNewAnnouncements: true),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              fcmSent
                  ? 'تم نشر الإشعار وإرساله فوراً لجميع الأجهزة بنجاح.'
                  : 'تم نشر الإشعار بنجاح — سيصل تلقائياً لهواتف المستخدمين عبر المزامنة الذكية.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل الإرسال: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(String id) async {
    try {
      await ref.read(authProvider.notifier).adminRequest(
            method: 'DELETE',
            path: '/api/admin/notifications/$id',
          );
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isUpdate
                      ? 'إرسال إشعار بوجود تحديث جديد'
                      : 'إرسال إشعار فوري لجميع المستخدمين',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (_isUpdate) ...[
                  TextField(
                    controller: _versionCtrl,
                    decoration: const InputDecoration(
                      labelText: 'رقم الإصدار المستهدف (مثال 1.5.0)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'عنوان الإشعار',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'نص الإشعار',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded),
                  label: Text(
                    _isUpdate ? 'إرسال إشعار التحديث الآن' : 'إرسال الإشعار الآن',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          _isUpdate ? 'سجل إشعارات التحديث' : 'سجل الإشعارات المرسلة',
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_history.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('لا توجد إشعارات مرسلة في هذا القسم بعد.'),
          )
        else
          for (final item in _history)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  item['title'] as String? ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item['body'] as String? ?? ''),
                    const SizedBox(height: 4),
                    Text(
                      item['fcmSent'] == true
                          ? '✓ أُرسل عبر FCM + محفوظ للمزامنة'
                          : '• محفوظ للمزامنة عند فتح التطبيق',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ],
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  onPressed: () => _delete(item['id'] as String? ?? ''),
                ),
              ),
            ),
      ],
    );
  }
}

/// تبويب 4: ملخص إحصائيات المستخدمين المباشر من الخادم
class _AdminStatsTab extends ConsumerStatefulWidget {
  const _AdminStatsTab();

  @override
  ConsumerState<_AdminStatsTab> createState() => _AdminStatsTabState();
}

class _AdminStatsTabState extends ConsumerState<_AdminStatsTab> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(authProvider.notifier).adminRequest(
            method: 'GET',
            path: '/api/admin/stats',
          );
      if (!mounted) return;
      setState(() {
        _stats = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null || _stats == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'تعذّر جلب الإحصائيات'),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('تحديث')),
            ],
          ),
        ),
      );
    }

    final totals = _stats!['totals'] as Map<String, dynamic>? ?? const {};
    final versions = _stats!['versions'] as List<dynamic>? ?? const [];
    final abis = _stats!['abis'] as Map<String, dynamic>? ?? const {};

    Widget kpi(String label, Object? val, IconData icon) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: AppColors.emerald),
              const SizedBox(height: 8),
              Text(
                '${val ?? 0}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.45,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: [
              kpi('الأجهزة الفريدة', totals['uniqueDevices'], Icons.devices_rounded),
              kpi('النشطون اليوم', totals['activeToday'], Icons.today_rounded),
              kpi('نشطون (7 أيام)', totals['active7d'], Icons.date_range_rounded),
              kpi('نشطون (30 يوماً)', totals['active30d'], Icons.calendar_month_rounded),
              kpi('تنزيلات APK', totals['apkDownloads'], Icons.download_rounded),
              kpi('فحوصات قديمة', totals['legacyChecksTotal'], Icons.history_rounded),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'توزيع الإصدارات',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  if (versions.isEmpty)
                    const Text('لا توجد بيانات إصدارات مسجّلة بعد.')
                  else
                    for (final v in versions.whereType<Map<String, dynamic>>())
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('الإصدار ${v['version']}'),
                            Text(
                              '${v['count']} جهاز',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                  const Divider(height: 20),
                  Text(
                    'المعالجات: arm64 (${abis['arm64'] ?? 0}) • armv7 (${abis['armv7'] ?? 0}) • أخرى (${abis['other'] ?? 0})',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
