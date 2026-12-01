import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../report/domain/report_models.dart';

class MapFilterChips extends StatelessWidget {
  final ReportCategory? selectedCategory;
  final ValueChanged<ReportCategory?> onSelected;
  final ReportTimeRange selectedTimeRange;
  final ValueChanged<ReportTimeRange>? onTimeRangeSelected;

  const MapFilterChips({
    super.key,
    required this.selectedCategory,
    required this.onSelected,
    this.selectedTimeRange = ReportTimeRange.all,
    this.onTimeRangeSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            physics: const BouncingScrollPhysics(),
            children: [
              _FilterChipItem(
                label: 'Todos',
                isSelected: selectedCategory == null,
                onTap: () => onSelected(null),
              ),
              const SizedBox(width: 8),
              ...ReportCategory.values.map((category) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterChipItem(
                    label: '${category.emoji} ${category.filterLabel}',
                    isSelected: selectedCategory == category,
                    onTap: () => onSelected(
                      selectedCategory == category ? null : category,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        if (onTimeRangeSelected != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              physics: const BouncingScrollPhysics(),
              children: [
                for (final range in ReportTimeRange.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _TimeFilterChipItem(
                      label: range.label,
                      isSelected: selectedTimeRange == range,
                      onTap: () => onTimeRangeSelected!(range),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChipItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.textMain : AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? AppColors.textMain : AppColors.surfaceBorder,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : AppColors.textMain,
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeFilterChipItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TimeFilterChipItem({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary
              : AppColors.surface.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.surfaceBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.schedule,
              size: 13,
              color: isSelected ? Colors.white : AppColors.textMuted,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : AppColors.textMain,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
