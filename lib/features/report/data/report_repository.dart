import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/pollution_report.dart';
import '../domain/report_models.dart';
import '../domain/report_repository.dart';
import 'report_model.dart';

class FirestoreReportRepository implements ReportRepository {
  static const _limit = 300;
  static const _writeTimeout = Duration(seconds: 20);

  final FirebaseFirestore _firestore;

  FirestoreReportRepository([FirebaseFirestore? firestore])
    : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reports =>
      _firestore.collection(ReportModel.collection);

  @override
  String allocateId() => _reports.doc().id;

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

  static const _whereInLimit = 30;

  @override
  Stream<List<PollutionReport>> watchReportsByIds(Set<String> ids) {
    if (ids.isEmpty) return Stream.value(const []);
    final idList = ids.toList();
    final chunks = [
      for (var i = 0; i < idList.length; i += _whereInLimit)
        idList.sublist(i, (i + _whereInLimit).clamp(0, idList.length)),
    ];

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

  @override
  Future<String> create(
    NewReportInput input, {
    String? reportId,
    bool awaitServerCommit = false,
  }) async {
    final doc = reportId == null ? _reports.doc() : _reports.doc(reportId);
    final write = doc.set(ReportModel.newDocument(input));
    if (awaitServerCommit) {
      await write.timeout(_writeTimeout);
    } else {
      _sync(write, 'criar ${doc.id}');
    }
    return doc.id;
  }

  @override
  Future<void> attachPhoto({
    required String reportId,
    required String photoUrl,
    bool awaitServerCommit = false,
  }) async {
    final write = _reports.doc(reportId).update({
      'midiaGeo.fotoUrl': photoUrl,
      'midiaGeo.semExif': true,
    });
    if (awaitServerCommit) {
      await write.timeout(_writeTimeout);
    } else {
      _sync(write, 'anexar foto em $reportId');
    }
  }

  @override
  Future<void> confirm(String reportId, {required String sessionUid}) async {
    final report = _reports.doc(reportId);
    final batch = _firestore.batch()
      ..set(
        report.collection(confirmationsSubcollection).doc(
          sessionHashId(sessionUid, reportId),
        ),
        <String, Object?>{},
      )
      ..update(report, {'confirmacoes': FieldValue.increment(1)});
    await batch.commit().timeout(_writeTimeout);
  }

  static const confirmationsSubcollection = 'confirmacoes_sessao';

  @override
  Future<void> voteResolved(
    String reportId, {
    required String sessionUid,
  }) async {
    final report = _reports.doc(reportId);
    final batch = _firestore.batch()
      ..set(
        report.collection(resolutionVotesSubcollection).doc(
          sessionHashId(sessionUid, reportId),
        ),
        <String, Object?>{},
      )
      ..update(report, {'votosResolucao': FieldValue.increment(1)});
    await batch.commit().timeout(_writeTimeout);
  }

  static const resolutionVotesSubcollection = 'votos_resolucao';

  @override
  Future<void> flagPhoto(String reportId, {required String sessionUid}) async {
    final report = _reports.doc(reportId);
    final batch = _firestore.batch()
      ..set(
        report.collection(photoFlagsSubcollection).doc(
          sessionHashId(sessionUid, reportId),
        ),
        <String, Object?>{},
      )
      ..update(report, {'denunciasFoto': FieldValue.increment(1)});
    await batch.commit().timeout(_writeTimeout);
  }

  static const photoFlagsSubcollection = 'sinalizacoes_foto';

  @override
  Future<void> flagSpam(String reportId, {required String sessionUid}) async {
    final report = _reports.doc(reportId);
    final batch = _firestore.batch()
      ..set(
        report.collection(spamFlagsSubcollection).doc(
          sessionHashId(sessionUid, reportId),
        ),
        <String, Object?>{},
      )
      ..update(report, {'denunciasSpam': FieldValue.increment(1)});
    await batch.commit().timeout(_writeTimeout);
  }

  static const spamFlagsSubcollection = 'sinalizacoes_spam';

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

class LocalReportActionsRepository implements ReportActionsRepository {
  static const _flaggedPhotosKey = 'flagged_photo_report_ids';
  static const _resolutionVotesKey = 'resolution_voted_report_ids';
  static const _spamFlagsKey = 'spam_flagged_report_ids';

  const LocalReportActionsRepository();

  Future<Set<String>> _load(String key) async {
    final preferences = await SharedPreferences.getInstance();
    return (preferences.getStringList(key) ?? const []).toSet();
  }

  Future<void> _save(String key, Set<String> ids) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(key, ids.toList());
  }

  @override
  Future<Set<String>> loadFlaggedPhotoIds() => _load(_flaggedPhotosKey);

  @override
  Future<void> saveFlaggedPhotoIds(Set<String> ids) =>
      _save(_flaggedPhotosKey, ids);

  @override
  Future<Set<String>> loadResolutionVoteIds() => _load(_resolutionVotesKey);

  @override
  Future<void> saveResolutionVoteIds(Set<String> ids) =>
      _save(_resolutionVotesKey, ids);

  @override
  Future<Set<String>> loadSpamFlagIds() => _load(_spamFlagsKey);

  @override
  Future<void> saveSpamFlagIds(Set<String> ids) => _save(_spamFlagsKey, ids);
}

/// Fila local de denúncias completas (texto + referência de foto) aguardando
/// Wi-Fi e sessão anônima no Firebase para sincronização (RNF04).
class LocalPendingReportsRepository implements PendingReportsRepository {
  static const _key = 'pending_report_drafts_v1';

  Future<void> _lock = Future.value();

  Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _lock.then((_) => action());
    _lock = next.then((_) {}, onError: (_) {});
    return next;
  }

  @override
  Future<List<QueuedReportDraft>> loadPending() =>
      _serialized(_readRaw);

  @override
  Future<void> enqueue(QueuedReportDraft draft) => _serialized(() async {
    final current = await _readRaw();
    final updated = [
      for (final item in current)
        if (item.id != draft.id) item,
      draft,
    ];
    await _writeRaw(updated);
  });

  @override
  Future<void> remove(String reportId) => _serialized(() async {
    final current = await _readRaw();
    final updated = [
      for (final item in current)
        if (item.id != reportId) item,
    ];
    await _writeRaw(updated);
  });

  Future<List<QueuedReportDraft>> _readRaw() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final item in decoded) ?_fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _writeRaw(List<QueuedReportDraft> drafts) async {
    final preferences = await SharedPreferences.getInstance();
    if (drafts.isEmpty) {
      await preferences.remove(_key);
      return;
    }
    await preferences.setString(
      _key,
      jsonEncode([for (final d in drafts) _toJson(d)]),
    );
  }

  static Map<String, Object?> _toJson(QueuedReportDraft d) => {
    'id': d.id,
    'category': d.category.name,
    'createdAt': d.createdAt.millisecondsSinceEpoch,
    'lat': d.latitude,
    'lng': d.longitude,
    'hasPhoto': d.hasPhoto,
    'exifRemoved': d.exifRemoved,
  };

  static QueuedReportDraft? _fromJson(Object? raw) {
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
    return QueuedReportDraft(
      id: id,
      category: category,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      hasPhoto: raw['hasPhoto'] == true,
      exifRemoved: raw['exifRemoved'] == true,
    );
  }
}

/// Snapshot offline dos focos do mapa para exibir marcadores sem rede
/// (`mapa_focos_offline`).
class LocalReportsCacheRepository implements ReportsCacheRepository {
  static const _key = 'cached_map_reports_v1';
  static const _maxCached = 200;

  const LocalReportsCacheRepository();

  @override
  Future<List<PollutionReport>> loadCached() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [
        for (final entry in decoded) ?ReportModel.fromCacheJson(entry),
      ];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> saveCached(List<PollutionReport> reports) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final payload = [
        for (final report in reports.take(_maxCached))
          ReportModel.toCacheJson(report),
      ];
      await preferences.setString(_key, jsonEncode(payload));
    } catch (_) {
      // Cache secundário: falha não crítica.
    }
  }
}
