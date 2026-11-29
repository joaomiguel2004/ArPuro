import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../domain/pollution_report.dart';
import 'report_model.dart';

/// CRUD das denúncias. Não há exclusão: o histórico é preservado para que
/// infratores não apaguem registros (decisão do CRUD da Unidade I).
abstract interface class ReportRepository {
  /// Denúncias mais recentes, atualizadas em tempo real.
  Stream<List<PollutionReport>> watchReports();

  /// Cria a denúncia e devolve o id. Sem internet, ela fica salva no
  /// aparelho e é enviada automaticamente quando a conexão voltar.
  Future<String> create(NewReportInput input);

  /// "Eu também vi isso": soma uma confirmação.
  Future<void> confirm(String reportId);

  /// Sinaliza o foco como resolvido.
  Future<void> markResolved(String reportId);
}

class FirestoreReportRepository implements ReportRepository {
  static const _limit = 200;

  final FirebaseFirestore _firestore;

  FirestoreReportRepository([FirebaseFirestore? firestore])
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reports =>
      _firestore.collection(ReportModel.collection);

  @override
  Stream<List<PollutionReport>> watchReports() {
    return _reports
        .orderBy('dataHoraCriacao', descending: true)
        .limit(_limit)
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              ?ReportModel.fromDocument(
                doc.id,
                doc.data(),
                isPendingSync: doc.metadata.hasPendingWrites,
              ),
          ],
        );
  }

  // As escritas não são aguardadas: o Firestore aplica a mudança no cache
  // local na hora e só conclui o Future quando o servidor confirma, o que
  // nunca aconteceria sem internet.

  @override
  Future<String> create(NewReportInput input) async {
    final doc = _reports.doc();
    _sync(doc.set(ReportModel.newDocument(input)), 'criar ${doc.id}');
    return doc.id;
  }

  @override
  Future<void> confirm(String reportId) async {
    _sync(
      _reports.doc(reportId).update({'confirmacoes': FieldValue.increment(1)}),
      'confirmar $reportId',
    );
  }

  @override
  Future<void> markResolved(String reportId) async {
    _sync(
      _reports.doc(reportId).update({
        'status': ReportStatus.resolvida.name,
        'resolvidaEm': FieldValue.serverTimestamp(),
      }),
      'resolver $reportId',
    );
  }

  void _sync(Future<void> write, String action) {
    unawaited(
      write.catchError((Object error) {
        debugPrint('Falha ao $action no Firestore: $error');
      }),
    );
  }
}
