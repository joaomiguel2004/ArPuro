import 'package:flutter/material.dart';

import '../domain/report_models.dart';

/// Mapeamento visual (ícone e cor) separado do domínio para manter `domain/`
/// livre de dependências de UI (`flutter/material.dart`).
extension ReportCategoryUi on ReportCategory {
  IconData get icon => switch (this) {
    ReportCategory.queimada => Icons.local_fire_department_outlined,
    ReportCategory.aguaEsgoto => Icons.water_drop_outlined,
    ReportCategory.lixoEntulho => Icons.delete_outline,
    ReportCategory.industria => Icons.factory_outlined,
    ReportCategory.outros => Icons.report_problem_outlined,
  };

  Color get markerColor => Color(markerColorHex);
}
