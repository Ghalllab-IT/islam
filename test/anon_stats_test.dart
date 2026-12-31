import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:islam/core/services/app_update_service.dart';

void main() {
  group('Anonymous privacy-first install check-in helpers', () {
    test('generateAnonInstallId returns valid unique 32-char lowercase hex IDs', () {
      final a = AppUpdateService.generateAnonInstallId();
      final b = AppUpdateService.generateAnonInstallId();
      expect(AppUpdateService.isValidAnonInstallId(a), isTrue);
      expect(AppUpdateService.isValidAnonInstallId(b), isTrue);
      expect(a, isNot(equals(b)));
      expect(AppUpdateService.isValidAnonInstallId('invalid'), isFalse);
      expect(AppUpdateService.isValidAnonInstallId('A' * 32), isFalse);

      final deterministic = AppUpdateService.generateAnonInstallId(Random(42));
      expect(deterministic.length, 32);
      expect(AppUpdateService.isValidAnonInstallId(deterministic), isTrue);
    });

    test('primaryAbiShort maps Android ABI lists accurately', () {
      expect(AppUpdateService.primaryAbiShort(['arm64-v8a', 'armeabi-v7a']), 'arm64');
      expect(AppUpdateService.primaryAbiShort(['armeabi-v7a']), 'armv7');
      expect(AppUpdateService.primaryAbiShort(['x86_64']), 'other');
      expect(AppUpdateService.primaryAbiShort(const []), 'other');
    });
  });
}
