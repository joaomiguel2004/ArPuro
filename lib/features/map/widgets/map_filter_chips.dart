import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../report/domain/report_models.dart';

/// Botão redondo ao lado da busca que abre os filtros do mapa. Mostra um
/// selo com a quantidade de filtros ativos, sem ocupar a tela com chips.
class MapFilterButton extends StatelessWidget {
  final int activeCount;
  final VoidCallback onPressed;

  const MapFilterButton({
    super.key,
    required this.activeCount,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final active = activeCount > 0;
    return Tooltip(
      message: 'Filtrar focos',
      child: Material(
        color: active ? AppColors.textMain : AppColors.surface,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: const Color(0x33000000),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.tune_rounded,
                  color: active ? Colors.white : AppColors.textMain,
                ),
                if (active)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$activeCount',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Resumo dos filtros ativos logo abaixo da busca, com um "x" para limpar.
/// Só aparece quando há filtro, para o mapa ficar limpo por padrão.
class MapActiveFiltersPill extends StatelessWidget {
  final ReportCategory? category;
  final ReportTimeRange timeRange;
  final VoidCallback onTap;
  final VoidCallback onClear;

  const MapActiveFiltersPill({
    super.key,
    required this.category,
    required this.timeRange,
    required this.onTap,
    required this.onClear,
  });

  static String describe(ReportCategory? category, ReportTimeRange range) {
    final parts = [
      if (category != null) '${category.emoji} ${category.filterLabel}',
      if (range != ReportTimeRange.all) range.label,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        color: AppColors.textMain,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    describe(category, timeRange),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onClear,
                  tooltip: 'Limpar filtros',
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Painel inferior com os filtros por categoria e período. Os chips quebram
/// linha (Wrap), então nada fica cortado em telas estreitas. Cada toque já
/// aplica o filtro no mapa por trás do painel.
class MapFilterSheet extends StatefulWidget {
  final ReportCategory? category;
  final ReportTimeRange timeRange;
  final ValueChanged<ReportCategory?> onCategoryChanged;
  final ValueChanged<ReportTimeRange> onTimeRangeChanged;

  const MapFilterSheet({
    super.key,
    required this.category,
    required this.timeRange,
    required this.onCategoryChanged,
    required this.onTimeRangeChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required ReportCategory? category,
    required ReportTimeRange timeRange,
    required ValueChanged<ReportCategory?> onCategoryChanged,
    required ValueChanged<ReportTimeRange> onTimeRangeChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => MapFilterSheet(
        category: category,
        timeRange: timeRange,
        onCategoryChanged: onCategoryChanged,
        onTimeRangeChanged: onTimeRangeChanged,
      ),
    );
  }

  @override
  State<MapFilterSheet> createState() => _MapFilterSheetState();
}

class _MapFilterSheetState extends State<MapFilterSheet> {
  late ReportCategory? _category = widget.category;
  late ReportTimeRange _timeRange = widget.timeRange;

  void _setCategory(ReportCategory? category) {
    setState(() => _category = category);
    widget.onCategoryChanged(category);
  }

  void _setTimeRange(ReportTimeRange range) {
    setState(() => _timeRange = range);
    widget.onTimeRangeChanged(range);
  }

  @override
  Widget build(BuildContext context) {
    final hasFilter = _category != null || _timeRange != ReportTimeRange.all;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Filtrar focos',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textMain,
              ),
            ),
            const SizedBox(height: 16),
            const _SectionLabel('Tipo de foco'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _OptionChip(
                  label: 'Todos',
                  selected: _category == null,
                  onTap: () => _setCategory(null),
                ),
                for (final category in ReportCategory.values)
                  _OptionChip(
                    label: '${category.emoji} ${category.filterLabel}',
                    selected: _category == category,
                    onTap: () =>
                        _setCategory(_category == category ? null : category),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const _SectionLabel('Período'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final range in ReportTimeRange.values)
                  _OptionChip(
                    label: range.label,
                    selected: _timeRange == range,
                    onTap: () => _setTimeRange(range),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (hasFilter) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        _setCategory(null);
                        _setTimeRange(ReportTimeRange.all);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textMain,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Limpar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Pronto'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textMuted,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.textMain : AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? AppColors.textMain : AppColors.surfaceBorder,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textMain,
            ),
          ),
        ),
      ),
    );
  }
}
