import 'pollution_report.dart';

/// CRUD das denúncias. Não há exclusão pelo usuário: o histórico é preservado
/// para que infratores não apaguem registros (decisão do CRUD da Unidade I).
abstract interface class ReportRepository {
  /// Gera um ID único antes do envio, para que a fila offline e a foto
  /// compartilhem o mesmo identificador sem condição de corrida.
  String allocateId();

  /// Denúncias mais recentes, atualizadas em tempo real.
  Stream<List<PollutionReport>> watchReports();

  /// Acompanha só as denúncias com os [ids] informados (as enviadas por este
  /// aparelho). A consulta usa apenas os IDs dos documentos, sem dado do
  /// usuário (RNF02).
  Stream<List<PollutionReport>> watchReportsByIds(Set<String> ids);

  /// Cria a denúncia e devolve o id. Quando [awaitServerCommit] é `true`,
  /// aguarda a confirmação do servidor para garantir existência antes da foto.
  Future<String> create(
    NewReportInput input, {
    String? reportId,
    bool awaitServerCommit = false,
  });

  /// Anexa a referência da foto já comprimida e limpa de EXIF ao registro.
  Future<void> attachPhoto({
    required String reportId,
    required String photoUrl,
    bool awaitServerCommit = false,
  });

  /// "Eu também vi isso": soma 1 confirmação travando repetição por sessão.
  Future<void> confirm(String reportId, {required String sessionUid});

  /// "Foi resolvido": soma 1 em `votosResolucao`. O foco só sai do mapa
  /// com [PollutionReport.resolutionVoteLimit] votos de sessões diferentes.
  Future<void> voteResolved(String reportId, {required String sessionUid});

  /// "Denunciar foto": soma 1 em `denunciasFoto`.
  Future<void> flagPhoto(String reportId, {required String sessionUid});

  /// "Foco falso / spam": soma 1 em `denunciasSpam`. Com 3 sinalizações de
  /// sessões diferentes o foco sai do mapa.
  Future<void> flagSpam(String reportId, {required String sessionUid});
}

/// Persistência local dos IDs de denúncias já confirmadas neste aparelho.
abstract interface class ConfirmedReportsRepository {
  Future<Set<String>> loadConfirmedIds();

  Future<void> saveConfirmedIds(Set<String> ids);
}

/// Persistência local de ações comunitárias deste aparelho (moderação,
/// resolução e sinalização de spam), desacoplando `SharedPreferences` da UI.
abstract interface class ReportActionsRepository {
  Future<Set<String>> loadFlaggedPhotoIds();
  Future<void> saveFlaggedPhotoIds(Set<String> ids);

  Future<Set<String>> loadResolutionVoteIds();
  Future<void> saveResolutionVoteIds(Set<String> ids);

  Future<Set<String>> loadSpamFlagIds();
  Future<void> saveSpamFlagIds(Set<String> ids);
}

/// Fila local de denúncias completas aguardando Wi-Fi e sessão autenticada
/// para sincronização (RNF04).
abstract interface class PendingReportsRepository {
  Future<List<QueuedReportDraft>> loadPending();
  Future<void> enqueue(QueuedReportDraft draft);
  Future<void> remove(String reportId);
}

/// Cache local do último snapshot de denúncias para exibição offline no mapa.
abstract interface class ReportsCacheRepository {
  Future<List<PollutionReport>> loadCached();
  Future<void> saveCached(List<PollutionReport> reports);
}
