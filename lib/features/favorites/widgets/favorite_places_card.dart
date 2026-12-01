import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/favorite_place.dart';
import '../presentation/favorites_providers.dart';
import '../presentation/region_comparison_screen.dart';

/// Card de locais favoritos salvos no dispositivo para troca rápida da Home.
class FavoritePlacesCard extends ConsumerWidget {
  const FavoritePlacesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites =
        ref.watch(favoritePlacesProvider).asData?.value ?? const [];
    final selected = ref.watch(selectedFavoritePlaceProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            'LOCAIS FAVORITOS',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textMain,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: favorites.isEmpty
              ? const Row(
                  children: [
                    Icon(
                      Icons.bookmark_border_rounded,
                      color: AppColors.textMuted,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Busque um bairro ou cidade no Mapa e toque no ícone de marcador para acompanhar a qualidade do ar por lá.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    for (var i = 0; i < favorites.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 16, color: AppColors.subtleBg),
                      _FavoriteTile(
                        place: favorites[i],
                        isSelected: selected?.id == favorites[i].id,
                        onSelect: () {
                          final current = ref.read(
                            selectedFavoritePlaceProvider,
                          );
                          ref
                              .read(selectedFavoritePlaceProvider.notifier)
                              .state = current?.id == favorites[i].id
                              ? null
                              : favorites[i];
                        },
                        onDelete: () => ref
                            .read(favoritePlacesProvider.notifier)
                            .remove(favorites[i].id),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RegionComparisonScreen(),
                          ),
                        ),
                        icon: const Icon(
                          Icons.compare_arrows_rounded,
                          size: 18,
                        ),
                        label: const Text('Comparar regiões'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _FavoriteTile extends StatelessWidget {
  final FavoritePlace place;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  const _FavoriteTile({
    required this.place,
    required this.isSelected,
    required this.onSelect,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onSelect,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    isSelected ? Icons.bookmark_rounded : Icons.place_outlined,
                    size: 18,
                    color: isSelected ? AppColors.primary : AppColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          place.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textMain,
                          ),
                        ),
                        Text(
                          isSelected
                              ? 'Ativo na Home · Toque para voltar ao GPS'
                              : (place.subtitle.isNotEmpty
                                    ? place.subtitle
                                    : 'Toque para monitorar na Home'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          onPressed: onDelete,
          tooltip: 'Remover favorito',
          icon: const Icon(
            Icons.delete_outline,
            size: 18,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}
