import 'dart:typed_data';

import '../../health/domain/daily_health_entry.dart';
import '../../home/domain/air_quality.dart';
import '../../report/domain/pollution_report.dart';

enum ExportFormat { csv, pdf }

/// Resultado pronto de exportação regional, sem dados pessoais (RNF02).
class RegionalExportResult {
  final ExportFormat format;
  final String filename;
  final Uint8List bytes;
  final String textPreview;
  final String? savedPath;

  const RegionalExportResult({
    required this.format,
    required this.filename,
    required this.bytes,
    required this.textPreview,
    this.savedPath,
  });
}

/// Contrato de persistência/entrega do arquivo exportado por plataforma.
abstract interface class RegionalExportSaver {
  Future<String?> saveFile({
    required String filename,
    required Uint8List bytes,
  });
}

/// Contrato de geração do relatório regional em PDF ou CSV.
abstract interface class RegionalExportService {
  Future<RegionalExportResult> generate({
    required ExportFormat format,
    required HomeAirQuality? airQuality,
    required List<PollutionReport> reports,
    required List<DailyHealthEntry> healthHistory,
    required DateTime now,
  });
}
