import 'report_models.dart';

enum ReportStatus { ativa, resolvida }

/// Revisão da foto feita pelo time no Console (docs/moderacao.md).
enum PhotoModeration {
  /// Ainda não revisada: some com [PollutionReport.photoFlagLimit] denúncias.
  pendente,

  /// Revisada e liberada: não pode mais ser denunciada.
  aprovada,

  /// Imprópria: fica oculta para sempre.
  removida,
}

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

  /// `resolvida` só em denúncias antigas, de antes da votação. Hoje o foco é
  /// resolvido quando [resolutionVotes] chega a [resolutionVoteLimit].
  final ReportStatus status;

  /// Quantas pessoas tocaram em "Foi resolvido".
  final int resolutionVotes;

  /// Mesmo limite das regras do Firestore (`resolutionVoteLimit`).
  static const resolutionVoteLimit = 3;

  /// Quantas pessoas denunciaram a foto como imprópria.
  final int photoFlags;
  final PhotoModeration photoModeration;

  /// Mesmo limite das regras do Firestore (`photoFlagLimit`).
  static const photoFlagLimit = 3;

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
    this.resolutionVotes = 0,
    this.photoFlags = 0,
    this.photoModeration = PhotoModeration.pendente,
    this.isPendingSync = false,
  });

  bool get isResolved =>
      status == ReportStatus.resolvida ||
      resolutionVotes >= resolutionVoteLimit;

  /// A foto está oculta pela comunidade ou pelo time (as regras do Firestore
  /// também recusam a leitura nesses casos).
  bool get isPhotoHidden =>
      photoModeration == PhotoModeration.removida ||
      (photoModeration == PhotoModeration.pendente &&
          photoFlags >= photoFlagLimit);

  /// Ainda pode receber "Denunciar foto".
  bool get canFlagPhoto =>
      photoUrl != null &&
      photoModeration == PhotoModeration.pendente &&
      !isPhotoHidden;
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
