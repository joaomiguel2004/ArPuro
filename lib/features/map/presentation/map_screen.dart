import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/network/connectivity_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/geo_distance.dart';
import '../../favorites/presentation/favorites_providers.dart';
import '../../report/domain/report_models.dart';
import '../../report/presentation/report_providers.dart';
import '../domain/map_place.dart';
import '../widgets/map_filter_chips.dart';
import '../widgets/region_alert_card.dart';
import '../widgets/report_detail_sheet.dart';
import '../widgets/reports_map.dart';
import '../widgets/wind_badge_card.dart';
import 'map_location_providers.dart';
import 'map_providers.dart';

/// Observa os próprios providers: mudanças na Home (índice do ar, GPS...)
/// não reconstroem o mapa.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const _placeRadiusMeters = 3000.0;

  /// Raio do card "Atenção na Região" em volta do usuário. Focos mais longe
  /// continuam no mapa, mas não geram alerta.
  static const _regionRadiusMeters = 10000.0;
  static const _approximateAccuracyMeters = 500.0;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final MapController _mapController = MapController();
  ReportCategory? _selectedCategory;
  ReportTimeRange _selectedTimeRange = ReportTimeRange.all;
  bool _mapReady = false;
  bool _userMovedMap = false;

  bool _searching = false;
  String? _searchMessage;
  List<MapPlace>? _searchResults;
  MapPlace? _selectedPlace;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _openFilters() {
    _searchFocus.unfocus();
    MapFilterSheet.show(
      context,
      category: _selectedCategory,
      timeRange: _selectedTimeRange,
      onCategoryChanged: (category) =>
          setState(() => _selectedCategory = category),
      onTimeRangeChanged: (range) => setState(() => _selectedTimeRange = range),
    );
  }

  List<MapReport> _filter(List<MapReport> reports) {
    final maxAge = _selectedTimeRange.maxAge;
    final now = DateTime.now();
    return [
      for (final report in reports)
        if ((_selectedCategory == null ||
                report.category == _selectedCategory) &&
            (maxAge == null || now.difference(report.createdAt) <= maxAge))
          report,
    ];
  }

  LatLng _latLngOf(MapCenter c) => LatLng(c.latitude, c.longitude);

  void _move(LatLng point, double zoom) {
    if (_mapReady) _mapController.move(point, zoom);
  }

  void _recenter() {
    _userMovedMap = false;
    setState(() {
      _selectedPlace = null;
      _searchResults = null;
      _searchMessage = null;
      _searchController.clear();
    });
    _move(_latLngOf(ref.read(mapCenterProvider)), ReportsMap.initialZoom);
    ref.invalidate(mapUserPositionProvider);
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.length < 3) {
      setState(() {
        _searchResults = null;
        _searchMessage = 'Digite ao menos 3 letras.';
      });
      return;
    }
    final center = ref.read(mapCenterProvider);
    setState(() {
      _searching = true;
      _searchMessage = null;
      _searchResults = null;
    });
    try {
      final results = await ref
          .read(placeSearchDataSourceProvider)
          .search(
            query,
            nearLatitude: center.latitude,
            nearLongitude: center.longitude,
          );
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searchMessage = results.isEmpty
            ? 'Nenhum lugar encontrado para "$query".'
            : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _searchMessage =
            'Não foi possível buscar agora. Verifique a conexão.',
      );
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _selectPlace(MapPlace place) {
    _searchFocus.unfocus();
    _userMovedMap = true;
    setState(() {
      _selectedPlace = place;
      _searchResults = null;
      _searchMessage = null;
      _searchController.text = place.name;
    });
    _move(LatLng(place.latitude, place.longitude), 15);
  }

  Future<void> _toggleFavoritePlace(MapPlace place) async {
    final added = await ref
        .read(favoritePlacesProvider.notifier)
        .toggleMapPlace(place);
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(20, 0, 20, 96),
          content: Text(
            added
                ? '${place.name} salvo em Locais Favoritos.'
                : '${place.name} removido dos Locais Favoritos.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _clearSearch() {
    setState(() {
      _searchController.clear();
      _selectedPlace = null;
      _searchResults = null;
      _searchMessage = null;
    });
  }

  void _openReport(MapReport report) {
    if (_mapReady) {
      _mapController.move(
        LatLng(report.latitude, report.longitude),
        _mapController.camera.zoom,
      );
    }
    ReportDetailSheet.show(context, report);
  }

  ({String title, String description, MapReport? fire}) _regionSummary(
    List<MapReport> reports,
    MapCenter center,
  ) {
    final place = _selectedPlace;
    if (place == null) {
      // Só focos a até 10 km contam como "na região": antes o card mostrava
      // o primeiro foco do banco, mesmo a milhares de km do usuário.
      final nearby = [
        for (final report in reports)
          if (distanceBetweenMeters(
                center.latitude,
                center.longitude,
                report.latitude,
                report.longitude,
              ) <=
              _regionRadiusMeters)
            report,
      ];
      final fire = nearby.where((r) => r.hasPlume).firstOrNull;
      return (
        title: nearby.isEmpty ? 'Sem focos por perto' : 'Atenção na Região',
        description: fire != null
            ? 'Foco de fumaça a ${fire.distanceText}.'
            : reports.isEmpty
            ? 'Nenhuma ocorrência encontrada para este filtro.'
            : nearby.isEmpty
            ? 'Nenhuma ocorrência a até 10 km de você.'
            : '${nearby.length} ocorrência(s) ativa(s) na região.',
        fire: fire,
      );
    }
    final nearby = [
      for (final report in reports)
        if (distanceBetweenMeters(
              place.latitude,
              place.longitude,
              report.latitude,
              report.longitude,
            ) <=
            _placeRadiusMeters)
          report,
    ];
    final fire = nearby.where((r) => r.hasPlume).firstOrNull;
    return (
      title: 'Atenção em ${place.name}',
      description: fire != null
          ? 'Foco de fumaça a até 3 km de ${place.name}.'
          : nearby.isEmpty
          ? 'Nenhuma ocorrência a até 3 km de ${place.name}.'
          : '${nearby.length} ocorrência(s) a até 3 km de ${place.name}.',
      fire: fire,
    );
  }

  String? _locationNotice(MapCenter center, bool locating, bool isOffline) {
    if (isOffline) {
      return 'Modo offline: exibindo focos salvos no aparelho.';
    }
    if (!center.isUserLocation) {
      return locating
          ? 'Buscando sua localização...'
          : 'Sem localização GPS: ative o GPS ou busque seu bairro acima.';
    }
    final accuracy = center.accuracyMeters;
    if (accuracy != null && accuracy > _approximateAccuracyMeters) {
      final km = (accuracy / 1000).toStringAsFixed(1).replaceAll('.', ',');
      return 'Localização aproximada (± $km km). Ative o GPS para precisão.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final center = ref.watch(mapCenterProvider);
    final locating = ref.watch(mapUserPositionProvider).isLoading;
    final isOffline = ref.watch(isOnlineProvider).asData?.value == false;
    final showTiles = ref.watch(mapTilesEnabledProvider) && !isOffline;
    final visibleReports = _filter(ref.watch(mapReportsProvider));
    final summary = _regionSummary(visibleReports, center);
    final activeFilters =
        (_selectedCategory == null ? 0 : 1) +
        (_selectedTimeRange == ReportTimeRange.all ? 0 : 1);
    final notice = _locationNotice(center, locating, isOffline);
    final place = _selectedPlace;
    ref.watch(favoritePlacesProvider);
    final favoritesNotifier = ref.read(favoritePlacesProvider.notifier);

    ref.listen(mapCenterProvider, (previous, next) {
      if (!_userMovedMap && previous != next) {
        _move(
          _latLngOf(next),
          _mapReady ? _mapController.camera.zoom : ReportsMap.initialZoom,
        );
      }
    });

    return Stack(
      children: [
        Positioned.fill(
          child: ReportsMap(
            controller: _mapController,
            reports: visibleReports,
            center: _latLngOf(center),
            showUserLocation: center.isUserLocation,
            userAccuracyMeters: center.accuracyMeters,
            searchedPlace: place == null
                ? null
                : LatLng(place.latitude, place.longitude),
            showTiles: showTiles,
            onMarkerTap: _openReport,
            onMapReady: () => _mapReady = true,
            onUserMovedMap: () => _userMovedMap = true,
          ),
        ),
        Positioned(
          top: 12,
          left: 0,
          right: 0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _MapSearchBar(
                            controller: _searchController,
                            focusNode: _searchFocus,
                            searching: _searching,
                            selectedPlaceFavorite: place == null
                                ? null
                                : favoritesNotifier.containsPlace(place),
                            onToggleFavorite: place == null
                                ? null
                                : () => _toggleFavoritePlace(place),
                            onSubmitted: (_) => _search(),
                            onClear: _clearSearch,
                          ),
                        ),
                        const SizedBox(width: 10),
                        MapFilterButton(
                          activeCount: activeFilters,
                          onPressed: _openFilters,
                        ),
                      ],
                    ),
                    if (activeFilters > 0) ...[
                      const SizedBox(height: 8),
                      MapActiveFiltersPill(
                        category: _selectedCategory,
                        timeRange: _selectedTimeRange,
                        onTap: _openFilters,
                        onClear: () => setState(() {
                          _selectedCategory = null;
                          _selectedTimeRange = ReportTimeRange.all;
                        }),
                      ),
                    ],
                    if (_searchResults != null && _searchResults!.isNotEmpty)
                      _SearchResultsList(
                        places: _searchResults!,
                        isFavorite: favoritesNotifier.containsPlace,
                        onToggleFavorite: _toggleFavoritePlace,
                        onSelected: _selectPlace,
                      ),
                    if (_searchMessage != null)
                      _SearchMessage(text: _searchMessage!),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 20),
                child: WindBadgeCard(wind: ref.watch(windProvider).valueOrNull),
              ),
            ],
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 108,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (notice != null) ...[
                _LocationNotice(
                  text: notice,
                  loading: locating && !isOffline,
                  isOffline: isOffline,
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const _OsmAttribution(),
                  const Spacer(),
                  _RecenterButton(onPressed: _recenter, loading: locating),
                ],
              ),
              const SizedBox(height: 10),
              RegionAlertCard(
                title: summary.title,
                description: summary.description,
                onTap: summary.fire != null
                    ? () => _openReport(summary.fire!)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Crédito obrigatório pela licença dos dados do OpenStreetMap (ODbL).
class _OsmAttribution extends StatelessWidget {
  const _OsmAttribution();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        '© OpenStreetMap',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _LocationNotice extends StatelessWidget {
  final String text;
  final bool loading;
  final bool isOffline;

  const _LocationNotice({
    required this.text,
    required this.loading,
    this.isOffline = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Row(
        children: [
          loading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  isOffline
                      ? Icons.cloud_off_outlined
                      : Icons.location_searching,
                  size: 16,
                  color: AppColors.warning,
                ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textMain,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecenterButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool loading;

  const _RecenterButton({required this.onPressed, required this.loading});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(
        side: BorderSide(color: AppColors.surfaceBorder),
      ),
      elevation: 2,
      shadowColor: const Color(0x330F172A),
      child: IconButton(
        tooltip: 'Centralizar na minha localização',
        onPressed: onPressed,
        icon: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.2),
              )
            : const Icon(Icons.my_location, color: AppColors.primary, size: 22),
      ),
    );
  }
}

class _SearchResultsList extends StatelessWidget {
  final List<MapPlace> places;
  final bool Function(MapPlace) isFavorite;
  final ValueChanged<MapPlace> onToggleFavorite;
  final ValueChanged<MapPlace> onSelected;

  const _SearchResultsList({
    required this.places,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          for (final place in places)
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onSelected(place),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.place_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMain,
                            ),
                          ),
                          if (place.subtitle.isNotEmpty)
                            Text(
                              place.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: isFavorite(place)
                          ? 'Remover dos favoritos'
                          : 'Salvar nos favoritos',
                      onPressed: () => onToggleFavorite(place),
                      icon: Icon(
                        isFavorite(place)
                            ? Icons.bookmark
                            : Icons.bookmark_border,
                        size: 20,
                        color: isFavorite(place)
                            ? AppColors.primary
                            : AppColors.textMuted,
                      ),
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

class _SearchMessage extends StatelessWidget {
  final String text;

  const _SearchMessage({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
    );
  }
}

class _MapSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool searching;
  final bool? selectedPlaceFavorite;
  final VoidCallback? onToggleFavorite;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  const _MapSearchBar({
    required this.controller,
    required this.focusNode,
    required this.searching,
    required this.onSubmitted,
    required this.onClear,
    this.selectedPlaceFavorite,
    this.onToggleFavorite,
  });

  @override
  Widget build(BuildContext context) {
    // Só a barra reage à digitação; a tela (e o mapa) não é reconstruída a
    // cada letra.
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _buildBar(),
    );
  }

  Widget _buildBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.surfaceBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D0F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textMain,
        ),
        decoration: InputDecoration(
          hintText: 'Buscar região ou bairro...',
          hintStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textLight,
          ),
          prefixIcon: const Icon(
            Icons.search,
            color: AppColors.textLight,
            size: 20,
          ),
          suffixIcon: searching
              ? const Padding(
                  padding: EdgeInsets.all(15),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : controller.text.isNotEmpty
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selectedPlaceFavorite != null &&
                        onToggleFavorite != null)
                      IconButton(
                        tooltip: selectedPlaceFavorite!
                            ? 'Remover dos favoritos'
                            : 'Salvar local favorito',
                        onPressed: onToggleFavorite,
                        icon: Icon(
                          selectedPlaceFavorite!
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                          size: 20,
                          color: selectedPlaceFavorite!
                              ? AppColors.primary
                              : AppColors.textMuted,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Buscar',
                      onPressed: () => onSubmitted(controller.text),
                      icon: const Icon(
                        Icons.arrow_forward_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Limpar busca',
                      onPressed: onClear,
                      icon: const Icon(
                        Icons.close,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
        ),
      ),
    );
  }
}
