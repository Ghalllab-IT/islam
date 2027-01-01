import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بيانات حساب جوجل الموثّق اختيارياً عبر الخادم الآمن
class AppUserAccount {
  const AppUserAccount({
    required this.uid,
    required this.email,
    required this.name,
    required this.photoUrl,
    required this.isAdmin,
    required this.token,
  });

  final String uid;
  final String email;
  final String name;
  final String photoUrl;
  final bool isAdmin;
  final String token;

  factory AppUserAccount.fromJson(Map<String, dynamic> json, String token) {
    return AppUserAccount(
      uid: (json['uid'] as String? ?? '').trim(),
      email: (json['email'] as String? ?? '').trim().toLowerCase(),
      name: (json['name'] as String? ?? '').trim(),
      photoUrl: (json['photoUrl'] as String? ?? '').trim(),
      isAdmin: json['isAdmin'] == true,
      token: token,
    );
  }

  Map<String, dynamic> toStorageJson() => {
        'uid': uid,
        'email': email,
        'name': name,
        'photoUrl': photoUrl,
        'isAdmin': isAdmin,
        'token': token,
      };
}

class AuthState {
  const AuthState({
    this.user,
    this.isLoading = false,
    this.isSyncingBackup = false,
    this.lastBackupAtIso,
    this.statusMessage,
    this.errorMessage,
  });

  final AppUserAccount? user;
  final bool isLoading;
  final bool isSyncingBackup;
  final String? lastBackupAtIso;
  final String? statusMessage;
  final String? errorMessage;

  bool get isSignedIn => user != null;
  bool get isAdmin => user?.isAdmin == true;

  AuthState copyWith({
    AppUserAccount? user,
    bool clearUser = false,
    bool? isLoading,
    bool? isSyncingBackup,
    String? lastBackupAtIso,
    bool clearBackupTime = false,
    String? statusMessage,
    bool clearStatus = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      isSyncingBackup: isSyncingBackup ?? this.isSyncingBackup,
      lastBackupAtIso: clearBackupTime
          ? null
          : (lastBackupAtIso ?? this.lastBackupAtIso),
      statusMessage: clearStatus ? null : (statusMessage ?? this.statusMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// خدمة تسجيل الدخول الاختياري بحساب جوجل، المزامنة السحابية للعلامات والختمة، وحذف الحساب
class AuthNotifier extends Notifier<AuthState> {
  static const String apiOrigin = 'https://islam-app.cloud.run';
  static const String loginPageUrl = '$apiOrigin/auth/app-login';
  static const String accountDeletionUrl = '$apiOrigin/account-deletion';
  static const String privacyPolicyUrl = '$apiOrigin/privacy-policy.html';

  static const _kSessionKey = 'app_google_auth_session_v1';
  static const _kLastBackupKey = 'app_google_last_backup_iso_v1';

  static const _launcherChannel =
      MethodChannel('com.ghallab.muslimcompanion/launcher');
  static const _authChannel =
      MethodChannel('com.ghallab.muslimcompanion/auth');

  bool _channelInitialized = false;

  @override
  AuthState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    _initDeepLinkListener();
    final saved = _loadSavedUser(prefs);
    final lastBackup = prefs.getString(_kLastBackupKey);
    return AuthState(
      user: saved,
      lastBackupAtIso: lastBackup,
    );
  }

  void _initDeepLinkListener() {
    if (_channelInitialized || kIsWeb) return;
    _channelInitialized = true;
    try {
      _authChannel.setMethodCallHandler((call) async {
        if (call.method == 'onAuthCallback') {
          final token = call.arguments as String?;
          if (token != null && token.isNotEmpty) {
            await completeSignInWithToken(token);
          }
        }
      });
      unawaited(_checkPendingAuthToken());
    } catch (_) {}
  }

  Future<void> _checkPendingAuthToken() async {
    try {
      final token =
          await _authChannel.invokeMethod<String>('consumePendingToken');
      if (token != null && token.isNotEmpty) {
        await completeSignInWithToken(token);
      }
    } catch (_) {}
  }

  AppUserAccount? _loadSavedUser(SharedPreferences prefs) {
    final raw = prefs.getString(_kSessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final token = (map['token'] as String? ?? '').trim();
      if (token.isEmpty) return null;
      return AppUserAccount.fromJson(map, token);
    } catch (_) {
      return null;
    }
  }

  /// فتح صفحة تسجيل الدخول الرسمية بحساب جوجل في المتصفح الآمن
  Future<bool> startGoogleSignIn() async {
    state = state.copyWith(clearError: true, clearStatus: true);
    try {
      final opened = await _launcherChannel.invokeMethod<bool>(
            'openExternalUrl',
            {'url': loginPageUrl},
          ) ??
          false;
      if (!opened) {
        state = state.copyWith(
          errorMessage: 'تعذّر فتح المتصفح لإتمام تسجيل الدخول بحساب جوجل.',
        );
      }
      return opened;
    } catch (_) {
      state = state.copyWith(
        errorMessage: 'تعذّر فتح متصفح تسجيل الدخول على هذا الجهاز.',
      );
      return false;
    }
  }

  /// التحقق من الرمز الراجع من deep link (islamapp://auth-callback?token=...) عبر الخادم
  Future<bool> completeSignInWithToken(String token) async {
    state = state.copyWith(isLoading: true, clearError: true, clearStatus: true);
    try {
      final resp = await _requestJson(
        method: 'GET',
        path: '/api/auth/me',
        bearerToken: token,
      );
      final userMap = resp['user'] as Map<String, dynamic>?;
      if (userMap == null) {
        throw const HttpException('بيانات الجلسة غير مكتملة');
      }
      final account = AppUserAccount.fromJson(userMap, token);
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setString(_kSessionKey, jsonEncode(account.toStorageJson()));
      state = state.copyWith(
        user: account,
        isLoading: false,
        statusMessage: account.isAdmin
            ? 'مرحباً بك! تم تفعيل حساب المسؤول بنجاح.'
            : 'تم ربط حساب جوجل بنجاح.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'تعذّر التحقق من تسجيل الدخول. تأكد من الاتصال بالإنترنت.',
      );
      return false;
    }
  }

  /// تحديث حالة الجلسة بصمت عند فتح التطبيق للتأكد من صلاحية التوثيق
  Future<void> refreshSessionSilently() async {
    final user = state.user;
    if (user == null) return;
    try {
      final resp = await _requestJson(
        method: 'GET',
        path: '/api/auth/me',
        bearerToken: user.token,
      );
      final userMap = resp['user'] as Map<String, dynamic>?;
      if (userMap != null) {
        final refreshed = AppUserAccount.fromJson(userMap, user.token);
        final prefs = ref.read(sharedPreferencesProvider);
        await prefs.setString(
          _kSessionKey,
          jsonEncode(refreshed.toStorageJson()),
        );
        state = state.copyWith(user: refreshed);
      }
    } on _UnauthorizedException {
      await signOut();
    } catch (_) {
      // في حال عدم توفر إنترنت، نُبقي الجلسة المحلية كما هي
    }
  }

  /// رفع نسخة احتياطية سحابية اختيارية للعلامات المرجعية وموضع القراءة وخطة الختمة
  Future<bool> uploadCloudBackup(Map<String, dynamic> payload) async {
    final user = state.user;
    if (user == null) return false;
    state = state.copyWith(
      isSyncingBackup: true,
      clearError: true,
      clearStatus: true,
    );
    try {
      final resp = await _requestJson(
        method: 'PUT',
        path: '/api/user/backup',
        bearerToken: user.token,
        body: {'data': payload},
      );
      final updatedAt =
          resp['updatedAt'] as String? ?? DateTime.now().toIso8601String();
      await ref
          .read(sharedPreferencesProvider)
          .setString(_kLastBackupKey, updatedAt);
      state = state.copyWith(
        isSyncingBackup: false,
        lastBackupAtIso: updatedAt,
        statusMessage: 'تم حفظ نسختك الاحتياطية السحابية بنجاح.',
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isSyncingBackup: false,
        errorMessage: 'تعذّر حفظ النسخة السحابية. تأكد من الاتصال بالإنترنت.',
      );
      return false;
    }
  }

  /// تنزيل النسخة الاحتياطية السحابية إن وُجدت
  Future<Map<String, dynamic>?> downloadCloudBackup() async {
    final user = state.user;
    if (user == null) return null;
    state = state.copyWith(
      isSyncingBackup: true,
      clearError: true,
      clearStatus: true,
    );
    try {
      final resp = await _requestJson(
        method: 'GET',
        path: '/api/user/backup',
        bearerToken: user.token,
      );
      final exists = resp['exists'] == true;
      final data = resp['data'] as Map<String, dynamic>?;
      final updatedAt = resp['updatedAt'] as String?;
      if (updatedAt != null) {
        await ref
            .read(sharedPreferencesProvider)
            .setString(_kLastBackupKey, updatedAt);
      }
      state = state.copyWith(
        isSyncingBackup: false,
        lastBackupAtIso: updatedAt,
        statusMessage: exists
            ? 'تمت استعادة نسختك الاحتياطية بنجاح.'
            : 'لا توجد نسخة احتياطية سحابية محفوظة بعد لهذا الحساب.',
      );
      return exists ? data : null;
    } catch (_) {
      state = state.copyWith(
        isSyncingBackup: false,
        errorMessage: 'تعذّرت قراءة النسخة السحابية حالياً.',
      );
      return null;
    }
  }

  /// حذف النسخة الاحتياطية السحابية وفصل الحساب نهائياً (متطلب Google Play)
  Future<bool> deleteAccountAndCloudData() async {
    final user = state.user;
    if (user == null) return false;
    state = state.copyWith(isLoading: true, clearError: true, clearStatus: true);
    try {
      await _requestJson(
        method: 'DELETE',
        path: '/api/user/account',
        bearerToken: user.token,
      );
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.remove(_kSessionKey);
      await prefs.remove(_kLastBackupKey);
      state = const AuthState(
        statusMessage: 'تم حذف بياناتك السحابية وفصل حساب جوجل نهائياً.',
      );
      return true;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'تعذّر حذف البيانات من الخادم. تأكد من الاتصال بالإنترنت.',
      );
      return false;
    }
  }

  Future<void> signOut() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_kSessionKey);
    state = const AuthState(statusMessage: 'تم تسجيل الخروج من حساب جوجل.');
  }

  /// دالة مساعدة لطلبات الـ API الموثّقة (يستخدمها قسم المسؤول أيضاً)
  Future<Map<String, dynamic>> adminRequest({
    required String method,
    required String path,
    Map<String, dynamic>? body,
  }) async {
    final user = state.user;
    if (user == null || !user.isAdmin) {
      throw const HttpException('غير مصرّح — للمسؤول فقط');
    }
    return _requestJson(
      method: method,
      path: path,
      bearerToken: user.token,
      body: body,
    );
  }

  static Future<Map<String, dynamic>> _requestJson({
    required String method,
    required String path,
    String? bearerToken,
    Map<String, dynamic>? body,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final uri = Uri.parse('$apiOrigin$path');
      final req = await client.openUrl(method, uri);
      req.headers.set('Accept', 'application/json');
      if (bearerToken != null && bearerToken.isNotEmpty) {
        req.headers.set('Authorization', 'Bearer $bearerToken');
      }
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        req.headers.set('Content-Type', 'application/json; charset=utf-8');
        req.headers.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(const Duration(seconds: 20));
      final text = await res.transform(utf8.decoder).join();
      final decoded =
          text.trim().isEmpty ? <String, dynamic>{} : jsonDecode(text);
      final map = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{'data': decoded};
      if (res.statusCode == 401 || res.statusCode == 403) {
        throw _UnauthorizedException(
          map['error'] as String? ?? 'غير مصرّح (${res.statusCode})',
        );
      }
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw HttpException(
          map['error'] as String? ?? 'خطأ في الخادم (${res.statusCode})',
        );
      }
      return map;
    } finally {
      client.close(force: true);
    }
  }
}

class _UnauthorizedException implements Exception {
  const _UnauthorizedException(this.message);
  final String message;

  @override
  String toString() => message;
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
