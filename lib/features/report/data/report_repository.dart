import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/pollution_report.dart';
import '../domain/report_repository.dart';
import 'report_model.dart';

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
  Future<void> attachPhoto({
    required String reportId,
    required String photoUrl,
  }) async {
    _sync(
      _reports.doc(reportId).update({
        'midiaGeo.fotoUrl': photoUrl,
        'midiaGeo.semExif': true,
      }),
      'anexar foto em $reportId',
    );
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

class LocalConfirmedReportsRepository implements ConfirmedReportsRepository {
  static const _key = 'confirmed_report_ids';

  const LocalConfirmedReportsRepository();

  @override
  Future<Set<String>> loadConfirmedIds() async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getStringList(_key) ?? const []).toSet();
  }

  @override
  Future<void> saveConfirmedIds(Set<String> ids) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_key, ids.toList());
  }
}
