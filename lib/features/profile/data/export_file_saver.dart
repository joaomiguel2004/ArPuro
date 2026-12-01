import 'export_file_saver_interface.dart';
import 'export_file_saver_web.dart'
    if (dart.library.io) 'export_file_saver_io.dart'
    as impl;

export 'export_file_saver_interface.dart';

ExportFileSaver createExportFileSaver() => impl.createExportFileSaver();
