import 'dart:async';

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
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

  /// O Firestore aceita no máximo 30 valores num `whereIn`.
  static const _whereInLimit = 30;

  @override
  Stream<List<PollutionReport>> watchReportsByIds(Set<String> ids) {
    if (ids.isEmpty) return Stream.value(const []);
    final idList = ids.toList();
    final chunks = [
      for (var i = 0; i < idList.length; i += _whereInLimit)
        idList.sublist(i, (i + _whereInLimit).clamp(0, idList.length)),
    ];

    // Um listener por bloco de 30 IDs; a lista emitida junta todos os blocos.
    final latest = List<List<PollutionReport>?>.filled(chunks.length, null);
    final subscriptions = <StreamSubscription<void>>[];
    late final StreamController<List<PollutionReport>> controller;
    controller = StreamController<List<PollutionReport>>(
      onListen: () {
        for (var i = 0; i < chunks.length; i++) {
          final subscription = _reports
              .where(FieldPath.documentId, whereIn: chunks[i])
              .snapshots(includeMetadataChanges: true)
              .listen((snapshot) {
                latest[i] = [
                  for (final doc in snapshot.docs)
                    ?ReportModel.fromDocument(
                      doc.id,
                      doc.data(),
                      isPendingSync: doc.metadata.hasPendingWrites,
                    ),
                ];
                if (latest.every((chunk) => chunk != null)) {
                  controller.add([for (final chunk in latest) ...chunk!]);
                }
              }, onError: controller.addError);
          subscriptions.add(subscription);
        }
      },
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      },
    );
    return controller.stream;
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
  Future<void> voteResolved(
    String reportId, {
    required String sessionUid,
  }) async {
    final report = _reports.doc(reportId);
    // Mesmo esquema da denúncia de foto: registro anônimo + o +1 no mesmo
    // lote, e as regras recusam um segundo voto da mesma sessão.
    final batch = _firestore.batch()
      ..set(
        report.collection(resolutionVotesSubcollection).doc(
          sessionHashId(sessionUid, reportId),
        ),
        <String, Object?>{},
      )
      ..update(report, {'votosResolucao': FieldValue.increment(1)});
    _sync(batch.commit(), 'votar resolução de $reportId');
  }

  static const resolutionVotesSubcollection = 'votos_resolucao';

  @override
  Future<void> flagPhoto(String reportId, {required String sessionUid}) async {
    final report = _reports.doc(reportId);
    // O registro e o +1 vão no mesmo lote: as regras só aceitam os dois
    // juntos, e recusam se esta sessão já denunciou.
    final batch = _firestore.batch()
      ..set(
        report.collection(photoFlagsSubcollection).doc(
          sessionHashId(sessionUid, reportId),
        ),
        <String, Object?>{},
      )
      ..update(report, {'denunciasFoto': FieldValue.increment(1)});
    _sync(batch.commit(), 'denunciar foto de $reportId');
  }

  static const photoFlagsSubcollection = 'sinalizacoes_foto';

  /// SHA-256 de "uid/denúncia" em hexadecimal: o mesmo cálculo das regras
  /// (`sessionHashFor`). Não dá para voltar ao UID a partir dele.
  static String sessionHashId(String sessionUid, String reportId) =>
      sha256.convert(utf8.encode('$sessionUid/$reportId')).toString();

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
