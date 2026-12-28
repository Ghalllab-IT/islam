import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/home/presentation/home_screen.dart';
import 'package:islam/features/khatmah/presentation/khatmah_screen.dart';
import 'package:islam/features/onboarding/presentation/onboarding_screen.dart';
import 'package:islam/features/quran/presentation/mushaf_reader_screen.dart';
import 'package:islam/features/quran/presentation/quran_home_screen.dart';
import 'package:islam/features/settings/presentation/settings_screen.dart';
import 'package:islam/features/upcoming/presentation/upcoming_feature_screen.dart';
import 'package:islam/l10n/app_localizations.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final onboardingCompleted = ref.read(settingsProvider).onboardingCompleted;

  return GoRouter(
    initialLocation: onboardingCompleted ? '/home' : '/onboarding',
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/quran/read',
        builder: (context, state) {
          final page = int.tryParse(state.uri.queryParameters['page'] ?? '') ?? 1;
          final surah = int.tryParse(state.uri.queryParameters['surah'] ?? '');
          final wirdEnd =
              int.tryParse(state.uri.queryParameters['wirdEnd'] ?? '');
          return MushafReaderScreen(
            initialPage: page,
            initialSurah: surah,
            khatmahWirdEndPage: wirdEnd,
          );
        },
      ),
      GoRoute(
        path: '/khatmah',
        builder: (context, state) => const KhatmahScreen(),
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
                builder: (context, state) => const UpcomingFeatureScreen(
                  title: 'الأذكار والسبحة والأدعية',
                  phaseBadge: 'قادم في المرحلة الثالثة',
                  description:
                      'أذكار الصباح والمساء وبعد الصلاة مع عدّاد ذكي وسبحة إلكترونية مريحة.',
                  highlights: [
                    'أذكار الصباح والمساء والنوم وبعد الصلاة',
                    'سبحة إلكترونية بالاهتزاز وأذكار مخصصة',
                    'أدعية مأثورة مصنّفة وسهلة المشاركة',
                  ],
                  icon: Icons.wb_sunny_outlined,
                  accentColor: AppColors.serviceAdhkar,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/qibla',
                builder: (context, state) => const UpcomingFeatureScreen(
                  title: 'اتجاه القبلة والتقويم',
                  phaseBadge: 'قادم في المرحلة الرابعة',
                  description:
                      'بوصلة قبلة دقيقة تعمل بدون إنترنت مع تقويم هجري شهري وتذكير بالمناسبات الإسلامية.',
                  highlights: [
                    'بوصلة قبلة دقيقة باستخدام مستشعر الهاتف',
                    'تقويم هجري وميلادي شهري متكامل',
                    'تذكير بالأيام البيض والمناسبات الإسلامية',
                  ],
                  icon: Icons.explore_rounded,
                  accentColor: AppColors.serviceQibla,
                ),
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
