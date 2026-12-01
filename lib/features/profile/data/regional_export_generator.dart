import 'dart:convert';
import 'dart:typed_data';

import '../../health/domain/daily_health_entry.dart';
import '../../home/domain/air_quality.dart';
import '../../report/domain/pollution_report.dart';
import '../domain/regional_export_service.dart';
import 'export_file_saver.dart';

/// Implementação pura (sem dependências externas) que gera planilhas `.csv`
/// (UTF-8 com BOM) e relatórios `.pdf` (%PDF-1.4 válido com WinAnsiEncoding).
class RegionalExportGenerator implements RegionalExportService {
  final ExportFileSaver _saver;

  RegionalExportGenerator({ExportFileSaver? saver})
    : _saver = saver ?? createExportFileSaver();

  @override
  Future<RegionalExportResult> generate({
    required ExportFormat format,
    required HomeAirQuality? airQuality,
    required List<PollutionReport> reports,
    required List<DailyHealthEntry> healthHistory,
    required DateTime now,
  }) async {
    final stamp = _dateStamp(now);
    final activeReports = [
      for (final report in reports)
        if (report.isVisibleOnMap(now)) report,
    ];

    final csvContent = buildCsvContent(
      airQuality: airQuality,
      reports: activeReports,
      healthHistory: healthHistory,
      now: now,
    );

    if (format == ExportFormat.csv) {
      final bytes = Uint8List.fromList([
        0xEF,
        0xBB,
        0xBF,
        ...utf8.encode(csvContent),
      ]);
      final filename = 'arpuro_relatorio_$stamp.csv';
      final savedPath = await _saver.saveFile(filename: filename, bytes: bytes);
      return RegionalExportResult(
        format: ExportFormat.csv,
        filename: filename,
        bytes: bytes,
        textPreview: csvContent,
        savedPath: savedPath,
      );
    }

    final summaryLines = buildSummaryLines(
      airQuality: airQuality,
      reports: activeReports,
      healthHistory: healthHistory,
      now: now,
    );
    final pdfBytes = buildPdfBytes(summaryLines);
    final filename = 'arpuro_relatorio_$stamp.pdf';
    final savedPath = await _saver.saveFile(filename: filename, bytes: pdfBytes);
    return RegionalExportResult(
      format: ExportFormat.pdf,
      filename: filename,
      bytes: pdfBytes,
      textPreview: summaryLines.join('\n'),
      savedPath: savedPath,
    );
  }

  static String buildCsvContent({
    required HomeAirQuality? airQuality,
    required List<PollutionReport> reports,
    required List<DailyHealthEntry> healthHistory,
    required DateTime now,
  }) {
    final out = StringBuffer();
    out.writeln('secao,campo_ou_id,valor_ou_categoria,detalhe,data,extras');
    out.writeln(
      _csvRow([
        'RESUMO',
        'gerado_em',
        now.toIso8601String(),
        airQuality?.locationLabel ?? 'Região atual',
        '',
        'RNF02_SEM_DADOS_PESSOAIS',
      ]),
    );
    if (airQuality != null) {
      out.writeln(
        _csvRow([
          'QUALIDADE_AR',
          'IQAr',
          '${airQuality.index}',
          airQuality.band.label,
          airQuality.observedAt.toIso8601String(),
          airQuality.dominantPollutant,
        ]),
      );
    }
    for (final entry in healthHistory) {
      out.writeln(
        _csvRow([
          'HISTORICO_SAUDE',
          entry.dateKey,
          'IQAr_max=${entry.maxIqar}',
          entry.breathingStatus?.label ?? 'sem_checkin',
          entry.locationLabel,
          entry.dominantPollutant,
        ]),
      );
    }
    for (final report in reports) {
      out.writeln(
        _csvRow([
          'FOCO_POLUICAO',
          report.id,
          report.category.name,
          'confirmacoes=${report.confirmations}',
          report.createdAt.toIso8601String(),
          '${report.latitude.toStringAsFixed(3)},${report.longitude.toStringAsFixed(3)}',
        ]),
      );
    }
    return out.toString();
  }

  static List<String> buildSummaryLines({
    required HomeAirQuality? airQuality,
    required List<PollutionReport> reports,
    required List<DailyHealthEntry> healthHistory,
    required DateTime now,
  }) {
    final lines = <String>[
      'ArPuro - Relatorio Regional de Qualidade do Ar',
      'Gerado em: ${_humanDate(now)} | Privacidade: anonimo (RNF02)',
      '------------------------------------------------------------',
    ];
    if (airQuality != null) {
      lines.add(
        'Local monitorado: ${airQuality.locationLabel} | IQAr: ${airQuality.index} (${airQuality.band.label})',
      );
      lines.add(
        'Poluente principal: ${airQuality.dominantPollutant} | Risco: ${airQuality.risk.title}',
      );
    } else {
      lines.add('Qualidade do ar atual indisponivel offline.');
    }

    lines.add('');
    lines.add('Focos comunitarios ativos (ultimos 30 dias): ${reports.length}');
    for (final report in reports.take(12)) {
      lines.add(
        '- ${report.category.name} | ${_humanDate(report.createdAt)} | '
        '${report.confirmations} confirmacoes | '
        'lat ${report.latitude.toStringAsFixed(2)}, lng ${report.longitude.toStringAsFixed(2)}',
      );
    }

    lines.add('');
    lines.add('Historico diario registrado no aparelho: ${healthHistory.length} dia(s)');
    for (final entry in healthHistory.reversed.take(10)) {
      final symptom = entry.breathingStatus?.label ?? 'sem check-in';
      lines.add(
        '- ${entry.dateKey} | IQAr max ${entry.maxIqar} | Poluente: ${entry.dominantPollutant} | Sintoma: $symptom',
      );
    }
    return lines;
  }

  /// Gera um PDF-1.4 válido de múltiplas linhas sem dependências externas.
  static Uint8List buildPdfBytes(List<String> lines) {
    final pages = <List<String>>[];
    const linesPerPage = 42;
    for (var i = 0; i < lines.length; i += linesPerPage) {
      final end = (i + linesPerPage) > lines.length
          ? lines.length
          : i + linesPerPage;
      pages.add(lines.sublist(i, end));
    }
    if (pages.isEmpty) {
      pages.add(const ['ArPuro - Sem dados disponiveis']);
    }

    // Objetos PDF:
    // 1: Catalog, 2: Pages, 3: Font (Helvetica WinAnsi),
    // 4..(4+N*2-1): pares Page + Content stream.
    final objects = <String>[
      '<< /Type /Catalog /Pages 2 0 R >>',
      '', // placeholder para Pages
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    ];

    final pageObjectIds = <int>[];
    for (final pageLines in pages) {
      final pageObjId = objects.length + 1;
      final contentObjId = objects.length + 2;
      pageObjectIds.add(pageObjId);

      final stream = StringBuffer()..writeln('BT')..writeln('/F1 10 Tf');
      var y = 760;
      for (final rawLine in pageLines) {
        final escaped = _pdfEscape(rawLine);
        stream.writeln('1 0 0 1 44 $y Tm ($escaped) Tj');
        y -= 16;
      }
      stream.writeln('ET');
      final streamText = stream.toString();
      final streamLength = latin1.encode(streamText).length;

      objects.add(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 3 0 R >> >> '
        '/Contents $contentObjId 0 R >>',
      );
      objects.add('<< /Length $streamLength >>\nstream\n${streamText}endstream');
    }

    final kids = pageObjectIds.map((id) => '$id 0 R').join(' ');
    objects[1] = '<< /Type /Pages /Kids [$kids] /Count ${pageObjectIds.length} >>';

    final out = <int>[...latin1.encode('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n')];
    final offsets = <int>[0];

    for (var i = 0; i < objects.length; i++) {
      offsets.add(out.length);
      final body = '${i + 1} 0 obj\n${objects[i]}\nendobj\n';
      out.addAll(latin1.encode(body));
    }

    final xrefOffset = out.length;
    final xref = StringBuffer()
      ..writeln('xref')
      ..writeln('0 ${objects.length + 1}')
      ..writeln('0000000000 65535 f ');
    for (var i = 1; i < offsets.length; i++) {
      xref.writeln('${offsets[i].toString().padLeft(10, '0')} 00000 n ');
    }
    xref
      ..writeln('trailer')
      ..writeln('<< /Size ${objects.length + 1} /Root 1 0 R >>')
      ..writeln('startxref')
      ..writeln('$xrefOffset')
      ..writeln('%%EOF');
    out.addAll(latin1.encode(xref.toString()));

    return Uint8List.fromList(out);
  }

  static String _pdfEscape(String input) {
    final normalized = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 0x5C) {
        normalized.write(r'\\');
      } else if (rune == 0x28) {
        normalized.write(r'\(');
      } else if (rune == 0x29) {
        normalized.write(r'\)');
      } else if (rune >= 0x20 && rune <= 0xFF) {
        normalized.writeCharCode(rune);
      } else {
        normalized.write(' ');
      }
    }
    return normalized.toString();
  }

  static String _csvRow(List<String> fields) => fields.map(_csvEscape).join(',');

  static String _csvEscape(String value) {
    final clean = value.replaceAll('\r', ' ').replaceAll('\n', ' ');
    if (clean.contains(',') || clean.contains('"')) {
      return '"${clean.replaceAll('"', '""')}"';
    }
    return clean;
  }

  static String _dateStamp(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year}${l.month.toString().padLeft(2, '0')}${l.day.toString().padLeft(2, '0')}_${l.hour.toString().padLeft(2, '0')}${l.minute.toString().padLeft(2, '0')}';
  }

  static String _humanDate(DateTime dt) {
    final l = dt.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year} '
        '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }
}
