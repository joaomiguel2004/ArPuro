import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../../../core/theme/app_colors.dart';
import '../../report/domain/report_models.dart';
import '../../report/widgets/report_category_ui.dart';
import '../presentation/map_providers.dart';

/// Mapa real (OpenStreetMap via `flutter_map`) com os focos denunciados.
/// Focos próximos são agrupados num círculo com o total; tocar no grupo
/// aproxima o mapa até separar os marcadores.
///
/// Desempenho (RNF03, aparelhos antigos): os marcadores só são recriados
/// quando as denúncias mudam de verdade; reconstruir a tela não reagrupa.
class ReportsMap extends StatefulWidget {
  static const initialZoom = 14.0;

  final MapController controller;
  final List<MapReport> reports;
  final LatLng center;
  final bool showUserLocation;

  /// Margem de erro da posição do usuário, desenhada como um círculo.
  final double? userAccuracyMeters;

  /// Lugar escolhido na busca, marcado com um pino próprio.
  final LatLng? searchedPlace;
  final bool showTiles;
  final ValueChanged<MapReport> onMarkerTap;
  final VoidCallback? onMapReady;
  final VoidCallback? onUserMovedMap;

  const ReportsMap({
    super.key,
    required this.controller,
    required this.reports,
    required this.center,
    required this.onMarkerTap,
    this.showUserLocation = true,
    this.userAccuracyMeters,
    this.searchedPlace,
    this.showTiles = true,
    this.onMapReady,
    this.onUserMovedMap,
  });

  @override
  State<ReportsMap> createState() => _ReportsMapState();
}

class _ReportsMapState extends State<ReportsMap> {
  late List<Marker> _markers;
  late Map<String, int> _reportCountById;
  late Map<String, MapReport> _reportById;
  late List<CircleMarker> _plumes;

  /// Um único provedor de tiles (e um único cliente HTTP) por mapa. Criar um
  /// `NetworkTileProvider` a cada `build` abria um cliente HTTP novo a cada
  /// reconstrução da tela, sem fechar os anteriores: as conexões acumulavam
  /// até o carregamento dos tiles travar. O `TileLayer` descarta o provedor
  /// quando sai da árvore, então ele é recriado se os tiles voltarem.
  NetworkTileProvider? _tileProvider;

  @override
  void initState() {
    super.initState();
    _rebuildLayers();
  }

  @override
  void didUpdateWidget(covariant ReportsMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.showTiles) _tileProvider = null;
    if (identical(oldWidget.reports, widget.reports)) return;
    _reportById = {for (final report in widget.reports) report.id: report};
    // Reagrupar os marcadores é a parte cara: só refaz quando algo que
    // aparece no pino muda (não a cada "há 5 min" ou leitura do Firestore).
    if (!_sameMarkers(oldWidget.reports, widget.reports)) _rebuildLayers();
  }

  static bool _sameMarkers(List<MapReport> a, List<MapReport> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.latitude != y.latitude ||
          x.longitude != y.longitude ||
          x.category != y.category ||
          x.reportCount != y.reportCount ||
          x.hasPlume != y.hasPlume) {
        return false;
      }
    }
    return true;
  }

  /// Abre sempre a versão mais recente do foco, mesmo que o pino não tenha
  /// sido recriado.
  void _openReport(String id) {
    final report = _reportById[id];
    if (report != null) widget.onMarkerTap(report);
  }

  void _rebuildLayers() {
    final reports = widget.reports;
    _reportById = {for (final report in reports) report.id: report};
    _reportCountById = {
      for (final report in reports) report.id: report.reportCount,
    };
    _markers = [
      for (final report in reports)
        Marker(
          key: ValueKey(report.id),
          point: LatLng(report.latitude, report.longitude),
          width: 56,
          height: 58,
          // A ponta do pino fica sobre a coordenada.
          alignment: Alignment.topCenter,
          child: _MapPinMarker(
            report: report,
            onTap: () => _openReport(report.id),
          ),
        ),
    ];
    // Área aproximada da fumaça em volta de cada queimada.
    _plumes = [
      for (final report in reports)
        if (report.hasPlume)
          CircleMarker(
            point: LatLng(report.latitude, report.longitude),
            radius: 300,
            useRadiusInMeter: true,
            color: report.category.markerColor.withValues(alpha: 0.12),
            borderColor: report.category.markerColor.withValues(alpha: 0.35),
            borderStrokeWidth: 1.5,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final widget = this.widget;
    return FlutterMap(
      mapController: widget.controller,
      options: MapOptions(
        initialCenter: widget.center,
        initialZoom: ReportsMap.initialZoom,
        minZoom: 4,
        maxZoom: 18,
        backgroundColor: const Color(0xFFF6F8FA),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: widget.onMapReady,
        onPositionChanged: (_, hasGesture) {
          if (hasGesture) widget.onUserMovedMap?.call();
        },
      ),
      children: [
        if (widget.showTiles)
          TileLayer(
            urlTemplate: osmTileUrl,
            userAgentPackageName: osmUserAgentPackageName,
            tileProvider: _tileProvider ??= NetworkTileProvider(),
            maxNativeZoom: 19,
            // Sem animação de fade: cada tile aparece pronto, sem custo extra
            // de quadro em aparelhos fracos.
            tileDisplay: const TileDisplay.instantaneous(),
            // Baixa só os tiles visíveis (o padrão busca um anel a mais).
            panBuffer: 0,
            // Mantém 2 anéis já decodificados: ir e voltar no mapa não baixa
            // nem decodifica os mesmos tiles de novo.
            keepBuffer: 2,
          ),
        if (_plumes.isNotEmpty) CircleLayer(circles: _plumes),
        if (widget.showUserLocation && widget.userAccuracyMeters != null)
          CircleLayer(
            circles: [
              CircleMarker(
                point: widget.center,
                radius: widget.userAccuracyMeters!,
                useRadiusInMeter: true,
                color: const Color(0xFF3B82F6).withValues(alpha: 0.10),
                borderColor: const Color(0xFF3B82F6).withValues(alpha: 0.35),
                borderStrokeWidth: 1,
              ),
            ],
          ),
        if (widget.showUserLocation || widget.searchedPlace != null)
          MarkerLayer(
            markers: [
              if (widget.showUserLocation)
                Marker(
                  point: widget.center,
                  width: 40,
                  height: 40,
                  child: const _UserLocationDot(),
                ),
              if (widget.searchedPlace != null)
                Marker(
                  point: widget.searchedPlace!,
                  width: 36,
                  height: 36,
                  alignment: Alignment.topCenter,
                  child: const Icon(
                    Icons.location_on,
                    size: 36,
                    color: AppColors.textMain,
                    semanticLabel: 'Lugar buscado',
                  ),
                ),
            ],
          ),
        MarkerClusterLayerWidget(
          options: MarkerClusterLayerOptions(
            maxClusterRadius: 45,
            size: const Size(48, 48),
            disableClusteringAtZoom: 17,
            markerChildBehavior: true,
            showPolygon: false,
            spiderfyCluster: true,
            // Sem a animação de abrir/fechar grupos a cada nível de zoom:
            // ela anima todos os pinos visíveis ao mesmo tempo e engasga o
            // movimento de pinça em aparelhos de entrada.
            animationsOptions: const AnimationsOptions(
              zoom: Duration.zero,
              fitBound: Duration(milliseconds: 300),
              centerMarker: Duration(milliseconds: 300),
              spiderfy: Duration(milliseconds: 250),
            ),
            padding: const EdgeInsets.all(60),
            markers: _markers,
            builder: (context, markers) =>
                _ClusterBadge(count: _countReports(markers)),
          ),
        ),
      ],
    );
  }

  /// Soma os relatos dos focos agrupados, como no selo de cada pino.
  int _countReports(List<Marker> markers) {
    var total = 0;
    for (final marker in markers) {
      final key = marker.key;
      total += key is ValueKey<String> ? _reportCountById[key.value] ?? 1 : 1;
    }
    return total;
  }
}

class _ClusterBadge extends StatelessWidget {
  final int count;

  const _ClusterBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count relatos agrupados. Toque para aproximar.',
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.textMain,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x400F172A),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          '$count',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Sua localização',
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: const Color(0xFF3B82F6).withValues(alpha: 0.22),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x332563EB),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapPinMarker extends StatelessWidget {
  final MapReport report;
  final VoidCallback onTap;

  const _MapPinMarker({required this.report, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final pinColor = report.category.markerColor;

    // Rótulo e ícone por categoria, não só a cor (RNF06).
    return Semantics(
      button: true,
      label:
          '${report.category.label}, ${report.reportCount} relato(s), '
          '${report.distanceText}',
      child: GestureDetector(
        onTap: onTap,
        // Cada pino vira uma camada própria: mover o mapa não o redesenha.
        child: RepaintBoundary(
          child: SizedBox(
            width: 56,
            height: 58,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                CustomPaint(
                  size: const Size(44, 52),
                  painter: _TeardropPinPainter(color: pinColor),
                ),
                Positioned(
                  top: 6,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      report.category.icon,
                      size: 18,
                      color: pinColor,
                    ),
                  ),
                ),
                if (report.reportCount > 1)
                  Positioned(
                    top: -2,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.textMain,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '${report.reportCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TeardropPinPainter extends CustomPainter {
  final Color color;

  _TeardropPinPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.width / 2);
    final radius = size.width / 2 - 2;

    final path = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..moveTo(center.dx - radius * 0.65, center.dy + radius * 0.65)
      ..lineTo(center.dx, size.height)
      ..lineTo(center.dx + radius * 0.65, center.dy + radius * 0.65)
      ..close();

    // Contorno branco no lugar de `drawShadow`, que desfoca a cada quadro
    // e pesa em aparelhos antigos.
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _TeardropPinPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
