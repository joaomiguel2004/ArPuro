import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/geohash.dart';
import '../domain/pollution_report.dart';
import '../domain/report_models.dart';

/// Conversão entre [PollutionReport] e o documento `/denuncias_focos/{id}`
/// (`DenunciaFocoModel` no mapeamento Dart ↔ Firestore).
///
/// O documento nunca recebe UID, nome ou apelido do usuário (escopo, 5.1).
class ReportModel {
  static const collection = 'denuncias_focos';

  static Map<String, dynamic> newDocument(NewReportInput input) => {
    'tipoPoluicao': input.category.name,
    'dataHoraCriacao': Timestamp.fromDate(input.createdAt),
    'midiaGeo': {
      'fotoUrl': input.photoUrl,
      'lat': input.latitude,
      'lng': input.longitude,
      'geohash': encodeGeohash(input.latitude, input.longitude),
      'semExif': input.exifRemoved,
    },
    'confirmacoes': 1,
    'status': ReportStatus.ativa.name,
  };

  /// Retorna `null` para documentos incompletos ou de versões desconhecidas,
  /// para que um dado inválido não derrube o mapa inteiro.
  static PollutionReport? fromDocument(
    String id,
    Map<String, dynamic> data, {
    bool isPendingSync = false,
  }) {
    final category = ReportCategory.values.asNameMap()[data['tipoPoluicao']];
    final createdAt = data['dataHoraCriacao'];
    final midiaGeo = data['midiaGeo'];
    if (category == null || createdAt is! Timestamp || midiaGeo is! Map) {
      return null;
    }
    final lat = midiaGeo['lat'];
    final lng = midiaGeo['lng'];
    if (lat is! num || lng is! num) return null;

    final confirmations = data['confirmacoes'];
    return PollutionReport(
      id: id,
      category: category,
      createdAt: createdAt.toDate(),
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      geohash:
          midiaGeo['geohash'] as String? ??
          encodeGeohash(lat.toDouble(), lng.toDouble()),
      photoUrl: midiaGeo['fotoUrl'] as String?,
      exifRemoved: midiaGeo['semExif'] == true,
      confirmations: confirmations is int && confirmations > 0
          ? confirmations
          : 1,
      photoFlags: switch (data['denunciasFoto']) {
        final int flags when flags > 0 => flags,
        _ => 0,
      },
      photoModeration:
          PhotoModeration.values.asNameMap()[data['fotoModeracao']] ??
          PhotoModeration.pendente,
      resolutionVotes: switch (data['votosResolucao']) {
        final int votes when votes > 0 => votes,
        _ => 0,
      },
      spamFlags: switch (data['denunciasSpam']) {
        final int flags when flags > 0 => flags,
        _ => 0,
      },
      status:
          ReportStatus.values.asNameMap()[data['status']] ??
          ReportStatus.ativa,
      isPendingSync: isPendingSync,
    );
  }

  static Map<String, Object?> toCacheJson(PollutionReport report) => {
    'id': report.id,
    'category': report.category.name,
    'createdAt': report.createdAt.millisecondsSinceEpoch,
    'lat': report.latitude,
    'lng': report.longitude,
    'geohash': report.geohash,
    'photoUrl': report.photoUrl,
    'exifRemoved': report.exifRemoved,
    'confirmations': report.confirmations,
    'resolutionVotes': report.resolutionVotes,
    'spamFlags': report.spamFlags,
    'photoFlags': report.photoFlags,
    'photoModeration': report.photoModeration.name,
    'status': report.status.name,
  };

  static PollutionReport? fromCacheJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final category = ReportCategory.values.asNameMap()[raw['category']];
    final createdAtMs = raw['createdAt'];
    final lat = raw['lat'];
    final lng = raw['lng'];
    if (id is! String ||
        category == null ||
        createdAtMs is! int ||
        lat is! num ||
        lng is! num) {
      return null;
    }
    return PollutionReport(
      id: id,
      category: category,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      geohash:
          raw['geohash'] as String? ??
          encodeGeohash(lat.toDouble(), lng.toDouble()),
      photoUrl: raw['photoUrl'] as String?,
      exifRemoved: raw['exifRemoved'] == true,
      confirmations: (raw['confirmations'] as int?) ?? 1,
      resolutionVotes: (raw['resolutionVotes'] as int?) ?? 0,
      spamFlags: (raw['spamFlags'] as int?) ?? 0,
      photoFlags: (raw['photoFlags'] as int?) ?? 0,
      photoModeration:
          PhotoModeration.values.asNameMap()[raw['photoModeration']] ??
          PhotoModeration.pendente,
      status:
          ReportStatus.values.asNameMap()[raw['status']] ??
          ReportStatus.ativa,
    );
  }
}
