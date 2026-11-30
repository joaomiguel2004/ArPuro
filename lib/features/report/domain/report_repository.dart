import 'pollution_report.dart';

/// CRUD das denúncias. Não há exclusão: o histórico é preservado para que
/// infratores não apaguem registros (decisão do CRUD da Unidade I).
abstract interface class ReportRepository {
  /// Denúncias mais recentes, atualizadas em tempo real.
  Stream<List<PollutionReport>> watchReports();

  /// Acompanha só as denúncias com os [ids] informados (as enviadas por este
  /// aparelho). A consulta usa apenas os IDs dos documentos, sem dado do
  /// usuário (RNF02).
  Stream<List<PollutionReport>> watchReportsByIds(Set<String> ids);

  /// Cria a denúncia e devolve o id. Sem internet, ela fica salva no
  /// aparelho e é enviada automaticamente quando a conexão voltar.
  Future<String> create(NewReportInput input);

  /// Anexa a URL da foto já comprimida e limpa de EXIF ao registro existente.
  Future<void> attachPhoto({
    required String reportId,
    required String photoUrl,
  });

  /// "Eu também vi isso": soma uma confirmação.
  Future<void> confirm(String reportId);

  /// "Foi resolvido": soma 1 em `votosResolucao`. O foco só sai do mapa
  /// com [PollutionReport.resolutionVoteLimit] votos de sessões diferentes.
  /// [sessionUid] só gera o hash que impede voto repetido; não é gravado.
  Future<void> voteResolved(String reportId, {required String sessionUid});

  /// "Denunciar foto": soma 1 em `denunciasFoto`. [sessionUid] é o UID
  /// anônimo, usado só para gerar o hash que impede denúncia repetida; ele
  /// não é gravado.
  Future<void> flagPhoto(String reportId, {required String sessionUid});
}

/// Persistência local dos IDs de denúncias já confirmadas neste aparelho.
abstract interface class ConfirmedReportsRepository {
  Future<Set<String>> loadConfirmedIds();

  Future<void> saveConfirmedIds(Set<String> ids);
}
