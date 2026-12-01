import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/export_file_saver.dart';
import '../data/regional_export_generator.dart';
import '../domain/regional_export_service.dart';

final exportFileSaverProvider = Provider<ExportFileSaver>(
  (ref) => createExportFileSaver(),
);

final regionalExportServiceProvider = Provider<RegionalExportService>(
  (ref) => RegionalExportGenerator(saver: ref.watch(exportFileSaverProvider)),
);
