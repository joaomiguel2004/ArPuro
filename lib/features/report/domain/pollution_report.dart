import 'report_models.dart';

enum ReportStatus { ativa, resolvida }

/// Denúncia de foco de poluição (`DenunciaFoco + MidiaGeo` no mapeamento
/// de domínio). Não guarda UID nem nome: a denúncia é sempre anônima.
class PollutionReport {
  final String id;
  final ReportCategory category;
  final DateTime createdAt;
  final double latitude;
  final double longitude;
  final String geohash;
  final String? photoUrl;
  final bool exifRemoved;

  /// Quantas pessoas relataram o foco (quem criou + "Eu também vi isso").
  final int confirmations;
  final ReportStatus status;

  /// `true` enquanto a denúncia só existe no aparelho (sem conexão).
  final bool isPendingSync;

  const PollutionReport({
    required this.id,
    required this.category,
    required this.createdAt,
    required this.latitude,
    required this.longitude,
    required this.geohash,
    this.photoUrl,
    this.exifRemoved = false,
    this.confirmations = 1,
    this.status = ReportStatus.ativa,
    this.isPendingSync = false,
  });

  bool get isResolved => status == ReportStatus.resolvida;
}

/// Dados que a tela Nova Denúncia envia ao repositório.
class NewReportInput {
  final ReportCategory category;
  final DateTime createdAt;
  final double latitude;
  final double longitude;
  final String? photoUrl;
  final bool exifRemoved;

  const NewReportInput({
    required this.category,
    required this.createdAt,
    required this.latitude,
    required this.longitude,
    this.photoUrl,
    this.exifRemoved = false,
  });
}
