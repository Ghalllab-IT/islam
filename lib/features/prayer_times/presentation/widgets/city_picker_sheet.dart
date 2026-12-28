import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:islam/core/storage/settings_provider.dart';
import 'package:islam/core/theme/app_colors.dart';
import 'package:islam/features/prayer_times/domain/prayer_models.dart';
import 'package:islam/features/prayer_times/presentation/prayer_times_provider.dart';
import 'package:islam/l10n/app_localizations.dart';

/// نافذة اختيار المدينة محلياً بدون إنترنت أو عبر GPS
Future<CityLocation?> showCityPickerSheet(BuildContext context) {
  return showModalBottomSheet<CityLocation>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _CityPickerSheet(),
  );
}

class _CityPickerSheet extends ConsumerStatefulWidget {
  const _CityPickerSheet();

  @override
  ConsumerState<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends ConsumerState<_CityPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _detectingGps = false;
  String? _gpsError;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _detectGps() async {
    setState(() {
      _detectingGps = true;
      _gpsError = null;
    });

    final result =
        await ref.read(locationServiceProvider).detectCurrentLocation();

    if (!mounted) return;
    if (result.isSuccess && result.location != null) {
      await ref.read(settingsProvider.notifier).setLocation(result.location!);
      if (!mounted) return;
      Navigator.of(context).pop(result.location);
    } else {
      setState(() {
        _detectingGps = false;
        _gpsError = result.errorMessage;
      });
    }
  }

  Future<void> _selectCity(CityLocation city) async {
    await ref.read(settingsProvider.notifier).setLocation(city);
    if (!mounted) return;
    Navigator.of(context).pop(city);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.emeraldLight : AppColors.emerald;
    final currentCity = ref.watch(settingsProvider).location;
    final citiesAsync = ref.watch(citiesListProvider);
    final repo = ref.watch(citiesRepositoryProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    Text(
                      l10n.selectCity,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),

              // زر التحديد التلقائي عبر GPS
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  color: primary.withValues(alpha: isDark ? 0.16 : 0.08),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: primary.withValues(alpha: 0.35)),
                  ),
                  child: ListTile(
                    onTap: _detectingGps ? null : _detectGps,
                    leading: _detectingGps
                        ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: primary,
                            ),
                          )
                        : Icon(Icons.my_location_rounded, color: primary),
                    title: Text(
                      _detectingGps
                          ? l10n.detectingLocation
                          : l10n.useCurrentLocation,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: primary,
                      ),
                    ),
                    subtitle: _gpsError != null
                        ? Text(
                            _gpsError!,
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.error,
                            ),
                          )
                        : null,
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // حقل البحث الفوري (يدعم العربية المرنة والإنجليزية)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: l10n.searchCityHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.clear_rounded, size: 20),
                          )
                        : null,
                    filled: true,
                    fillColor:
                        isDark ? AppColors.darkCard : AppColors.lightCard,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // قائمة المدن المحلية
              Expanded(
                child: citiesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(child: Text(l10n.noCitiesFound)),
                  data: (cities) {
                    final filtered = repo.search(cities, _query);
                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          l10n.noCitiesFound,
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                      );
                    }
                    return ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final city = filtered[index];
                        final selected = city.id == currentCity.id;
                        return ListTile(
                          onTap: () => _selectCity(city),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: selected
                                ? primary.withValues(alpha: 0.16)
                                : (isDark
                                    ? AppColors.navySurfaceElevated
                                    : AppColors.lightBackground),
                            child: Icon(
                              Icons.location_city_rounded,
                              size: 18,
                              color: selected
                                  ? primary
                                  : (isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary),
                            ),
                          ),
                          title: Text(
                            city.nameAr,
                            style: TextStyle(
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                              color: selected ? primary : null,
                            ),
                          ),
                          subtitle: Text(
                            city.countryAr,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                          trailing: selected
                              ? Icon(Icons.check_circle_rounded, color: primary)
                              : null,
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
