import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/services/auth_service.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/features/adhkar/presentation/adhkar_hub_screen.dart';
import 'package:islam/features/adhkar/presentation/adhkar_reader_screen.dart';
import 'package:islam/features/adhkar/presentation/duas_screen.dart';
import 'package:islam/features/adhkar/presentation/hisn_muslim_screen.dart';
import 'package:islam/features/adhkar/presentation/kunooz_screen.dart';
import 'package:islam/features/admin/presentation/admin_panel_screen.dart';
import 'package:islam/features/calendar/presentation/calendar_screen.dart';
import 'package:islam/features/home/presentation/home_screen.dart';
import 'package:islam/features/khatmah/presentation/khatmah_screen.dart';
import 'package:islam/features/library/presentation/library_hub_screen.dart';
import 'package:islam/features/library/presentation/library_reader_screen.dart';
import 'package:islam/features/notifications/presentation/smart_reminders_screen.dart';
import 'package:islam/features/onboarding/presentation/onboarding_screen.dart';
import 'package:islam/features/qibla/presentation/qibla_screen.dart';
import 'package:islam/features/quran/presentation/hifz_recitation_screen.dart';
import 'package:islam/features/quran/presentation/mushaf_reader_screen.dart';
import 'package:islam/features/quran/presentation/quran_home_screen.dart';
import 'package:islam/features/search/presentation/unified_search_screen.dart';
import 'package:islam/features/settings/presentation/settings_screen.dart';
import 'package:islam/features/taatak/presentation/taatak_screen.dart';
import 'package:islam/features/tasbih/presentation/tasbih_screen.dart';
import 'package:islam/features/traveler/presentation/traveler_screen.dart';
import 'package:islam/features/tajweed/presentation/tajweed_book_screen.dart';
import 'package:islam/features/zakat/presentation/zakat_screen.dart';
import 'package:islam/l10n/app_localizations.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final onboardingCompleted = ref.read(settingsProvider).onboardingCompleted;

  return GoRouter(
    initialLocation: onboardingCompleted ? '/home' : '/onboarding',
    redirect: (context, state) {
      final uri = state.uri;
      final isAuthCallback = uri.scheme == 'islamapp' ||
          uri.host == 'auth-callback' ||
          uri.path.contains('auth-callback');
      if (isAuthCallback) {
        final token = uri.queryParameters['token'];
        if (token != null && token.isNotEmpty) {
          unawaited(
            ref.read(authProvider.notifier).completeSignInWithToken(token),
          );
        }
        return '/settings';
      }
      return null;
    },
    errorBuilder: (context, state) {
      final uri = state.uri;
      final token = uri.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        unawaited(
          ref.read(authProvider.notifier).completeSignInWithToken(token),
        );
      }
      return _SafeRouteFallback(
        targetPath: onboardingCompleted ? '/settings' : '/home',
      );
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminPanelScreen(),
      ),
      GoRoute(
        path: '/quran/read',
        builder: (context, state) {
          final page = int.tryParse(state.uri.queryParameters['page'] ?? '') ?? 1;
          final surah = int.tryParse(state.uri.queryParameters['surah'] ?? '');
          final ayah = int.tryParse(state.uri.queryParameters['ayah'] ?? '');
          final wirdEnd =
              int.tryParse(state.uri.queryParameters['wirdEnd'] ?? '');
          return MushafReaderScreen(
            initialPage: page,
            initialSurah: surah,
            initialAyah: ayah,
            khatmahWirdEndPage: wirdEnd,
          );
        },
      ),
      GoRoute(
        path: '/khatmah',
        builder: (context, state) => const KhatmahScreen(),
      ),
      GoRoute(
        path: '/library',
        builder: (context, state) => const LibraryHubScreen(),
      ),
      GoRoute(
        path: '/library/:bookId',
        builder: (context, state) {
          final item = int.tryParse(state.uri.queryParameters['item'] ?? '');
          return LibraryReaderScreen(
            bookId: state.pathParameters['bookId'] ?? 'al_jazariyyah',
            initialItemNumber: item,
          );
        },
      ),
      GoRoute(
        path: '/tajweed-book',
        builder: (context, state) => TajweedBookScreen(
          initialChapterId: state.uri.queryParameters['chapter'],
        ),
      ),
      GoRoute(
        path: '/hifz-recitation',
        builder: (context, state) {
          final page = int.tryParse(state.uri.queryParameters['page'] ?? '');
          final surah = int.tryParse(state.uri.queryParameters['surah'] ?? '');
          return HifzRecitationScreen(
            initialPage: page,
            initialSurah: surah,
          );
        },
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const UnifiedSearchScreen(),
      ),
      GoRoute(
        path: '/adhkar/read/:categoryId',
        builder: (context, state) => AdhkarReaderScreen(
          categoryId: state.pathParameters['categoryId'] ?? 'morning',
        ),
      ),
      GoRoute(
        path: '/adhkar/hisn',
        builder: (context, state) => const HisnMuslimScreen(),
      ),
      GoRoute(
        path: '/adhkar/kunooz',
        builder: (context, state) => const KunoozScreen(),
      ),
      GoRoute(
        path: '/adhkar/duas',
        builder: (context, state) => const DuasScreen(),
      ),
      GoRoute(
        path: '/tasbih',
        builder: (context, state) => const TasbihScreen(),
      ),
      GoRoute(
        path: '/calendar',
        builder: (context, state) => const CalendarScreen(),
      ),
      GoRoute(
        path: '/zakat',
        builder: (context, state) => const ZakatScreen(),
      ),
      GoRoute(
        path: '/taatak',
        builder: (context, state) => const TaatakScreen(),
      ),
      GoRoute(
        path: '/traveler',
        builder: (context, state) => const TravelerScreen(),
      ),
      GoRoute(
        path: '/smart-reminders',
        builder: (context, state) => const SmartRemindersScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/quran',
                builder: (context, state) => const QuranHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/adhkar',
                builder: (context, state) => const AdhkarHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/qibla',
                builder: (context, state) => const QiblaScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _AppShell extends StatelessWidget {
  const _AppShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: l10n.tabHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.menu_book_outlined),
            selectedIcon: const Icon(Icons.menu_book_rounded),
            label: l10n.tabQuran,
          ),
          NavigationDestination(
            icon: const Icon(Icons.auto_awesome_outlined),
            selectedIcon: const Icon(Icons.auto_awesome_rounded),
            label: l10n.tabAdhkar,
          ),
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            selectedIcon: const Icon(Icons.explore_rounded),
            label: l10n.tabQibla,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: l10n.tabSettings,
          ),
        ],
      ),
    );
  }
}

class _SafeRouteFallback extends StatefulWidget {
  const _SafeRouteFallback({required this.targetPath});

  final String targetPath;

  @override
  State<_SafeRouteFallback> createState() => _SafeRouteFallbackState();
}

class _SafeRouteFallbackState extends State<_SafeRouteFallback> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.go(widget.targetPath);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}
