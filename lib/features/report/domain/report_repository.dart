import 'pollution_report.dart';

/// CRUD das denúncias. Não há exclusão: o histórico é preservado para que
/// infratores não apaguem registros (decisão do CRUD da Unidade I).
abstract interface class ReportRepository {
  /// Denúncias mais recentes, atualizadas em tempo real.
  Stream<List<PollutionReport>> watchReports();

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

  /// Sinaliza o foco como resolvido.
  Future<void> markResolved(String reportId);
}

/// Persistência local dos IDs de denúncias já confirmadas neste aparelho.
abstract interface class ConfirmedReportsRepository {
  Future<Set<String>> loadConfirmedIds();

  Future<void> saveConfirmedIds(Set<String> ids);
}
