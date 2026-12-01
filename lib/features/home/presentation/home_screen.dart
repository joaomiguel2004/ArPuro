import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../camera/domain/captured_photo.dart';
import '../../camera/presentation/camera_screen.dart';
import '../../favorites/domain/favorite_place.dart';
import '../../favorites/presentation/favorites_providers.dart';
import '../../health/presentation/health_providers.dart';
import '../../health/presentation/health_screen.dart';
import '../../index_info/presentation/index_info_screen.dart';
import '../../map/presentation/map_screen.dart';
import '../../profile/presentation/profile_providers.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../profile/presentation/report_activity_tracker.dart';
import '../../profile/presentation/settings_providers.dart';
import '../../report/presentation/new_report_screen.dart';
import '../../report/presentation/report_providers.dart';
import '../domain/air_quality.dart';
import '../domain/home_location.dart';
import '../presentation/home_providers.dart';
import '../widgets/aqi_widget.dart';
import '../widgets/bottom_nav_bar.dart';
import '../widgets/dynamic_island_bar.dart';
import '../widgets/health_card.dart';
import '../widgets/home_header.dart';

class HomeScreen extends ConsumerStatefulWidget {
  /// Opens the camera and returns its captured photo. Replaceable in tests.
  final Future<CapturedPhoto?> Function(BuildContext context) openCamera;

  const HomeScreen({super.key, this.openCamera = CameraScreen.open});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentNavIndex = 0;
  CapturedPhoto? _capturedPhoto;
  Timer? _refreshTimer;
  int? _dismissedAlertIndex;

  /// O mapa só é montado na primeira visita à aba (RNF03): abrir o app não
  /// paga o custo dos tiles. Depois fica montado para reabrir na hora.
  bool _mapVisited = false;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(riskAlertServiceProvider).initialize());
    // Atualização automática: a cada 15 min a Home relê o índice. Dentro da
    // validade do cache (30 min) a leitura vem do aparelho, sem gastar dados.
    _refreshTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (mounted) unawaited(_refreshAirQuality(force: false));
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _onNavTap(int index) {
    if (index == 2) {
      _openCamera();
      return;
    }
    if (index == _currentNavIndex) return;
    setState(() {
      _currentNavIndex = index;
      if (index == 1) _mapVisited = true;
    });
  }

  Future<void> _openCamera() async {
    final photo = await widget.openCamera(context);
    if (photo == null || !mounted) return;
    setState(() {
      _capturedPhoto = photo;
      _currentNavIndex = 2;
    });
  }

  void _handleReportSubmitted() {
    setState(() {
      _capturedPhoto = null;
      _currentNavIndex = 0;
    });
  }

  void _openProfile() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  void _openIndexInfo() {
    IndexInfoSheet.show(context);
  }

  /// [force] (padrão em ações do usuário) ignora a validade do cache.
  Future<void> _refreshAirQuality({bool force = true}) async {
    if (force) ref.read(airQualityRefreshRequestProvider).requestForceRefresh();
    ref.invalidate(homeLocationProvider);
    ref.invalidate(monitoredLocationProvider);
    try {
      await ref.refresh(homeAirQualityProvider.future).then<void>((_) {});
    } catch (_) {
      // The provider renders the air quality or location error state.
    }
  }

  Widget _buildAqiWidget(AsyncValue<HomeAirQuality> state) {
    return state.when(
      data: (reading) => AqiWidget(
        aqiValue: reading.index,
        band: reading.band,
        classification: 'Qualidade ${reading.band.label}',
        description: reading.qualityDescription,
        isStale: reading.isStale,
        updatedAt: reading.observedAt,
        forecast: reading.forecast,
        onInfoTap: _openIndexInfo,
      ),
      loading: () => AqiWidget(isLoading: true, onInfoTap: _openIndexInfo),
      error: (error, stackTrace) {
        final permissionPermanentlyDenied =
            error is LocationPermissionPermanentlyDeniedException;
        final canOpenAppSettings = permissionPermanentlyDenied && !kIsWeb;
        final message = permissionPermanentlyDenied
            ? (kIsWeb
                  ? 'A permissão de localização está bloqueada no navegador. Libere o acesso à localização na barra de endereço e tente novamente.'
                  : 'A permissão de localização está bloqueada nas configurações do Android.')
            : error is LocationPermissionDeniedException
            ? 'Permita o acesso à localização para consultar a qualidade do ar da sua região.'
            : error is NoHomeLocationException
            ? 'Sem localização conhecida. Ative o GPS ou permita o acesso à localização para consultar o ar da sua região.'
            : kDebugMode
            ? 'Falha ao consultar a qualidade do ar: $error'
            : 'Não foi possível obter o índice agora. Verifique sua conexão e tente novamente.';
        return AqiWidget(
          errorMessage: message,
          onRetry: canOpenAppSettings
              ? null
              : () => unawaited(_refreshAirQuality()),
          onOpenSettings: canOpenAppSettings
              ? () => unawaited(
                  ref.read(homeLocationServiceProvider).openAppSettings(),
                )
              : null,
          onInfoTap: _openIndexInfo,
        );
      },
    );
  }

  Widget _buildRiskCard(AsyncValue<HomeAirQuality> state) {
    return state.when(
      data: (reading) => HealthCard(
        title: reading.risk.title,
        description: reading.riskGuidance,
        accentColor: Color(reading.risk.colorValue),
        iconBackgroundColor: Color(reading.risk.backgroundColorValue),
      ),
      loading: () => const HealthCard(
        title: 'Calculando risco respiratório',
        description: 'Aguarde o carregamento do índice e das recomendações.',
        accentColor: AppColors.textMuted,
        iconBackgroundColor: AppColors.subtleBg,
      ),
      error: (error, stackTrace) => const HealthCard(
        title: 'Risco respiratório indisponível',
        description: 'Tente atualizar o índice de qualidade do ar.',
        accentColor: AppColors.textMuted,
        iconBackgroundColor: AppColors.subtleBg,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    ref.watch(riskAlertMonitorProvider);
    ref.watch(reportMediaSyncControllerProvider);
    // Avisos e XP das confirmações recebidas pelas suas denúncias.
    ref.watch(reportActivityTrackerProvider);
    // Persiste o histórico diário de IQAr no aparelho para os gráficos de Saúde.
    ref.watch(healthHistoryRecorderProvider);
    // Começa a ouvir as denúncias já na abertura, para o mapa abrir com os
    // marcadores prontos. `listen` não reconstrói a Home a cada mudança.
    ref.listen(reportsProvider, (_, _) {});
    final airQualityState = ref.watch(homeAirQualityProvider);
    final reading = airQualityState.asData?.value;
    final favorites =
        ref.watch(favoritePlacesProvider).asData?.value ?? const [];
    final selectedFavorite = ref.watch(selectedFavoritePlaceProvider);
    final notificationsEnabled =
        ref.watch(appSettingsProvider).asData?.value.notificationsEnabled ??
        true;
    final showCriticalBanner =
        notificationsEnabled &&
        reading != null &&
        !reading.isStale &&
        reading.risk == RespiratoryRisk.critical &&
        _dismissedAlertIndex != reading.index;
    final locationState = ref.watch(monitoredLocationProvider);
    final locationLabel = locationState.when(
      data: (location) => location.label,
      loading: () => 'Buscando localização',
      error: (_, _) => 'Localização indisponível',
    );
    final locationPermissionNeedsSettings =
        locationState.asData?.value.permissionPermanentlyDenied == true;
    final statusText = reading == null
        ? (airQualityState.hasError ? 'Sem dados' : 'Atualizando')
        : reading.isStale
        ? 'Desatualizado'
        : 'Sincronizado';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            IndexedStack(
              index: _currentNavIndex,
              children: [
                Column(
                  children: [
                    DynamicIslandBar(
                      isSynced:
                          !airQualityState.hasError && reading?.isStale != true,
                      statusText: statusText,
                    ),
                    HomeHeader(
                      onProfileTap: _openProfile,
                      locationLabel: locationLabel,
                      updatedAt: reading?.lastUpdatedAt,
                      profileInitial:
                          ref
                              .watch(userProfileProvider)
                              .asData
                              ?.value
                              .initial ??
                          'U',
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _refreshAirQuality,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 110),
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          child: Column(
                            children: [
                              if (favorites.isNotEmpty)
                                _FavoritePlacesBar(
                                  favorites: favorites,
                                  selected: selectedFavorite,
                                  onSelect: (place) =>
                                      ref
                                              .read(
                                                selectedFavoritePlaceProvider
                                                    .notifier,
                                              )
                                              .state =
                                          place,
                                ),
                              if (locationPermissionNeedsSettings) ...[
                                Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF7ED),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.location_off_outlined,
                                        color: Color(0xFF9A3412),
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      const Expanded(
                                        child: Text(
                                          'A localização está bloqueada. O app continua usando a última posição salva.',
                                          style: TextStyle(
                                            color: Color(0xFF7C2D12),
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () => unawaited(
                                          kIsWeb
                                              ? _refreshAirQuality()
                                              : ref
                                                    .read(
                                                      homeLocationServiceProvider,
                                                    )
                                                    .openAppSettings(),
                                        ),
                                        child: Text(
                                          kIsWeb ? 'Atualizar' : 'Ativar',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (showCriticalBanner)
                                _CriticalAlertBanner(
                                  reading: reading,
                                  onGuideTap: () =>
                                      setState(() => _currentNavIndex = 3),
                                  onDismiss: () => setState(
                                    () => _dismissedAlertIndex = reading.index,
                                  ),
                                ),
                              _buildAqiWidget(airQualityState),
                              const SizedBox(height: 0),
                              _buildRiskCard(airQualityState),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                // Fora da aba, o mapa congela animações e tickers.
                TickerMode(
                  enabled: _currentNavIndex == 1,
                  child: _mapVisited
                      ? const MapScreen()
                      : const SizedBox.shrink(),
                ),
                NewReportScreen(
                  photo: _capturedPhoto,
                  onRetake: _openCamera,
                  onReportSubmitted: _handleReportSubmitted,
                ),
                const HealthScreen(),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: HomeBottomNavBar(
                currentIndex: _currentNavIndex,
                onTap: _onNavTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CriticalAlertBanner extends StatelessWidget {
  final HomeAirQuality reading;
  final VoidCallback onGuideTap;
  final VoidCallback onDismiss;

  const _CriticalAlertBanner({
    required this.reading,
    required this.onGuideTap,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Color(reading.risk.backgroundColorValue),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Color(reading.risk.colorValue).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.notifications_active_outlined,
            color: Color(reading.risk.colorValue),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Alerta Crítico de Qualidade do Ar',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(reading.risk.colorValue),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'IQAr ${reading.index} (${reading.band.label}). Evite exposição prolongada.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMain,
                  ),
                ),
                TextButton(
                  onPressed: onGuideTap,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    foregroundColor: Color(reading.risk.colorValue),
                  ),
                  child: const Text(
                    'Ver orientações',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            color: AppColors.textMuted,
            tooltip: 'Dispensar alerta',
          ),
        ],
      ),
    );
  }
}

class _FavoritePlacesBar extends StatelessWidget {
  final List<FavoritePlace> favorites;
  final FavoritePlace? selected;
  final ValueChanged<FavoritePlace?> onSelect;

  const _FavoritePlacesBar({
    required this.favorites,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _FavoriteChip(
            label: 'GPS atual',
            icon: Icons.my_location_rounded,
            active: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final place in favorites) ...[
            const SizedBox(width: 8),
            _FavoriteChip(
              label: place.name,
              icon: Icons.bookmark_rounded,
              active: selected?.id == place.id,
              onTap: () => onSelect(place),
            ),
          ],
        ],
      ),
    );
  }
}

class _FavoriteChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _FavoriteChip({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.textMain : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? AppColors.textMain : AppColors.surfaceBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? Colors.white : AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : AppColors.textMain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
