import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../health/presentation/health_providers.dart';
import '../../home/presentation/home_providers.dart';
import '../../report/presentation/report_providers.dart';
import '../domain/regional_export_service.dart';
import '../presentation/export_providers.dart';

class ExportButton extends ConsumerWidget {
  final VoidCallback? onTap;
  const ExportButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: onTap ?? () => _showExportPicker(context, ref),
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: const Color(0xFFCBD5E1),
          strokeWidth: 2,
          dashWidth: 8,
          dashSpace: 5,
          borderRadius: 16,
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.download_outlined, size: 18, color: AppColors.textMuted),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Exportar Dados Regionais (.PDF / .CSV)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showExportPicker(BuildContext context, WidgetRef ref) async {
    final format = await showModalBottomSheet<ExportFormat>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Exportar Dados Regionais',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMain,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Relatório anônimo com IQAr, histórico de saúde e focos ativos (RNF02).',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: AppColors.danger,
                ),
                title: const Text(
                  'Relatório em .PDF',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Documento pronto para leitura ou impressão'),
                onTap: () => Navigator.of(sheetContext).pop(ExportFormat.pdf),
              ),
              const SizedBox(height: 6),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                leading: const Icon(
                  Icons.table_chart_outlined,
                  color: AppColors.primary,
                ),
                title: const Text(
                  'Planilha em .CSV',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Tabela compatível com Excel e LibreOffice'),
                onTap: () => Navigator.of(sheetContext).pop(ExportFormat.csv),
              ),
            ],
          ),
        ),
      ),
    );
    if (format == null || !context.mounted) return;

    final result = await ref.read(regionalExportServiceProvider).generate(
      format: format,
      airQuality: ref.read(homeAirQualityProvider).asData?.value,
      reports: ref.read(reportsProvider).asData?.value ?? const [],
      healthHistory: ref.read(healthHistoryProvider).asData?.value ?? const [],
      now: DateTime.now(),
    );
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          result.format == ExportFormat.pdf
              ? 'Relatório PDF Gerado'
              : 'Planilha CSV Gerada',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Arquivo: ${result.filename} (${result.bytes.length} bytes)',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (result.savedPath != null) ...[
                const SizedBox(height: 6),
                Text(
                  result.savedPath!.startsWith('Download/')
                      ? 'Salvo na pasta Downloads do celular.'
                      : defaultTargetPlatform == TargetPlatform.iOS
                      ? 'Salvo no app Arquivos, em No meu iPhone > ArPuro > arpuro_exports.'
                      : 'Salvo em: ${result.savedPath}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.subtleBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  result.textPreview,
                  maxLines: 10,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: result.textPreview));
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
              if (context.mounted) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(
                    content: Text('Conteúdo copiado para a área de transferência.'),
                  ),
                );
              }
            },
            child: const Text('Copiar texto'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;
  final double borderRadius;
  _DashedBorderPainter({required this.color, required this.strokeWidth, required this.dashWidth, required this.dashSpace, required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color..strokeWidth = strokeWidth..style = PaintingStyle.stroke;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width, size.height), Radius.circular(borderRadius)));
    final dashedPath = Path();
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + dashWidth).clamp(0.0, metric.length);
        dashedPath.addPath(metric.extractPath(distance, end), Offset.zero);
        distance += dashWidth + dashSpace;
      }
    }
    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter old) => old.color != color || old.strokeWidth != strokeWidth;
}
