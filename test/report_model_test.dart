import 'package:arpuro/core/utils/geohash.dart';
import 'package:arpuro/features/report/data/report_model.dart';
import 'package:arpuro/features/report/domain/pollution_report.dart';
import 'package:arpuro/features/report/domain/report_models.dart';
import 'package:arpuro/features/report/presentation/report_providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final input = NewReportInput(
    category: ReportCategory.queimada,
    createdAt: DateTime(2026, 11, 29, 9, 30),
    latitude: -10.9472,
    longitude: -37.0731,
  );

  test('documento novo segue o mapeamento e não guarda identidade', () {
    final doc = ReportModel.newDocument(input);

    expect(doc.keys, {
      'tipoPoluicao',
      'dataHoraCriacao',
      'midiaGeo',
      'confirmacoes',
      'status',
    });
    expect(doc['tipoPoluicao'], 'queimada');
    expect(doc['confirmacoes'], 1);
    expect(doc['status'], 'ativa');
    final midiaGeo = doc['midiaGeo'] as Map<String, dynamic>;
    expect(midiaGeo['lat'], -10.9472);
    expect(midiaGeo['lng'], -37.0731);
    expect(midiaGeo['geohash'], encodeGeohash(-10.9472, -37.0731));

    // Critério de aceite do escopo: nenhum dado que identifique o usuário.
    final allKeys = {...doc.keys, ...midiaGeo.keys};
    for (final key in ['usuarioId', 'uid', 'nome', 'apelido']) {
      expect(allKeys, isNot(contains(key)));
    }
  });

  test('documento do Firestore volta como denúncia', () {
    final report = ReportModel.fromDocument('abc', {
      ...ReportModel.newDocument(input),
      'confirmacoes': 4,
      'status': 'resolvida',
    }, isPendingSync: true);

    expect(report, isNotNull);
    expect(report!.id, 'abc');
    expect(report.category, ReportCategory.queimada);
    expect(report.createdAt, DateTime(2026, 11, 29, 9, 30));
    expect(report.confirmations, 4);
    expect(report.isResolved, isTrue);
    expect(report.isPendingSync, isTrue);
  });

  test('foco só é resolvido com 3 votos "Foi resolvido"', () {
    PollutionReport? withVotes(Object? votes) =>
        ReportModel.fromDocument('abc', {
          ...ReportModel.newDocument(input),
          'votosResolucao': votes,
        });

    expect(withVotes(null)!.resolutionVotes, 0);
    expect(withVotes(2)!.resolutionVotes, 2);
    expect(withVotes(2)!.isResolved, isFalse);
    expect(withVotes(3)!.isResolved, isTrue);
    expect(withVotes('x')!.resolutionVotes, 0);
  });

  test('documento inválido é ignorado em vez de quebrar o mapa', () {
    expect(ReportModel.fromDocument('x', {'tipoPoluicao': 'outro'}), isNull);
    expect(
      ReportModel.fromDocument('y', {
        'tipoPoluicao': 'queimada',
        'dataHoraCriacao': Timestamp.now(),
      }),
      isNull,
    );
  });

  test('geohash bate com a referência', () {
    // Valor de referência do algoritmo padrão (geohash.org).
    expect(encodeGeohash(57.64911, 10.40744, precision: 11), 'u4pruydqqvj');
  });

  test('distância e tempo ficam legíveis no mapa', () {
    expect(formatDistance(803), '800 m');
    expect(formatDistance(1202), '1,2 km');
    expect(formatDistance(10313400), '10.313 km');
    expect(formatElapsed(const Duration(seconds: 20)), 'Agora');
    expect(formatElapsed(const Duration(minutes: 12)), 'Há 12 min');
    expect(formatElapsed(const Duration(hours: 3)), 'Há 3 h');
    expect(formatElapsed(const Duration(days: 2)), 'Há 2 dias');
  });
}
