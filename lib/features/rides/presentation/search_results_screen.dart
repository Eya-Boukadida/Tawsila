import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../data/ride_repository.dart';
import 'search_filters_sheet.dart';
import 'widgets/ride_card.dart';

/// Écrans 8 & 22 — Résultats de recherche « Tawsila Clair » : trajet dans
/// l'en-tête, une barre unique « Filtres & tri », cartes comparables et état
/// vide illustré. Aucune logique de recherche n'est modifiée.
class SearchResultsScreen extends ConsumerStatefulWidget {
  const SearchResultsScreen({super.key, required this.search});

  final RideSearch? search;

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen> {
  RideSearchFilter _filter = const RideSearchFilter();

  Future<void> _openFilters() async {
    final updated = await showSearchFiltersSheet(context, current: _filter);
    if (updated != null && mounted) {
      setState(() => _filter = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.search;
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Résultats')),
        body: EmptyView(
          icon: Icons.search_off_rounded,
          title: 'Recherche incomplète',
          message: 'Choisissez un départ et une arrivée.',
          actionLabel: 'Retour',
          onAction: () => context.pop(),
        ),
      );
    }

    final fromLabel = s.fromCity ?? governorateName(s.fromGovernorate);
    final toLabel = s.toCity ?? governorateName(s.toGovernorate);
    final results = ref.watch(rideSearchProvider(s));

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: _headerHeight(context),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$fromLabel → $toLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 2),
            Text(
              s.date == null ? 'Toutes les dates' : Fmt.dateLong(s.date!),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: CustomScrollView(
        slivers: [
          ...results.when<List<Widget>>(
            loading: () => [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                sliver: SliverToBoxAdapter(
                  child: _ResultsToolbar(
                    countLabel: null,
                    filter: _filter,
                    onOpenFilters: _openFilters,
                  ),
                ),
              ),
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    children: [
                      RideCardSkeleton(),
                      SizedBox(height: 12),
                      RideCardSkeleton(),
                    ],
                  ),
                ),
              ),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  error: e,
                  onRetry: () => ref.invalidate(rideSearchProvider(s)),
                ),
              ),
            ],
            data: (rawRides) {
              final rides = _filter.apply(rawRides);
              return [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  sliver: SliverToBoxAdapter(
                    child: _ResultsToolbar(
                      countLabel: _countLabel(rides.length, rawRides.length),
                      filter: _filter,
                      onOpenFilters: _openFilters,
                    ),
                  ),
                ),
                if (rides.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _emptyState(s, rawRides.length, fromLabel, toLabel),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    sliver: SliverList.separated(
                      itemCount: rides.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => RideCard(
                        ride: rides[i],
                        onTap: () => context.push(Routes.ride(rides[i].id)),
                      ),
                    ),
                  ),
              ];
            },
          ),
        ],
      ),
    );
  }

  /// Hauteur d'en-tête adaptée aux grandes tailles de texte (2 lignes).
  double _headerHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return (56 + (scale - 1) * 40).clamp(56, 120);
  }

  String _countLabel(int count, int total) {
    if (count == 0) return 'Aucun trajet';
    final base = count == 1 ? '1 trajet' : '$count trajets';
    if (_filter.activeCount > 0 && total > count) return '$base sur $total';
    return base;
  }

  Widget _emptyState(
    RideSearch s,
    int total,
    String fromLabel,
    String toLabel,
  ) {
    final hasFilter = total > 0 && _filter.activeCount > 0;
    return EmptyView(
      icon: Icons.directions_car_filled_outlined,
      governorateId: s.toGovernorate,
      title: 'Aucun trajet trouvé',
      message: hasFilter
          ? 'Aucun trajet ne correspond à vos filtres actifs ($total disponible${total > 1 ? 's' : ''} sans filtre).'
          : (s.date == null
                ? 'Aucun trajet à venir ne correspond à $fromLabel → '
                      '$toLabel. Revenez plus tard ou publiez ce '
                      'trajet si vous conduisez.'
                : 'Aucun trajet le ${Fmt.dateLong(s.date!)}. '
                      'Essayez sans date pour voir les autres jours.'),
      actionLabel: hasFilter
          ? 'Réinitialiser les filtres'
          : (s.date == null ? 'Publier ce trajet' : 'Voir toutes les dates'),
      onAction: () {
        if (hasFilter) {
          setState(() => _filter = const RideSearchFilter());
        } else if (s.date == null) {
          context.push(Routes.publish);
        } else {
          context.replace(
            Routes.searchResults(
              RideSearch(
                fromGovernorate: s.fromGovernorate,
                toGovernorate: s.toGovernorate,
                fromCity: s.fromCity,
                toCity: s.toCity,
              ),
            ),
          );
        }
      },
    );
  }
}

/// Barre de résultats : compteur à gauche, unique accès aux filtres à droite.
///
/// En grande taille de texte, le bouton passe sous le compteur pour rester
/// lisible et garder une cible de 48 dp.
class _ResultsToolbar extends StatelessWidget {
  const _ResultsToolbar({
    required this.countLabel,
    required this.filter,
    required this.onOpenFilters,
  });

  final String? countLabel;
  final RideSearchFilter filter;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
    final label = filter.activeCount == 0
        ? 'Filtres & tri'
        : 'Filtres (${filter.activeCount})';

    final count = Text(
      countLabel ?? 'Recherche…',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 15,
        height: 20 / 15,
        fontWeight: FontWeight.w700,
        color: countLabel == null
            ? AppColors.mutedOf(context)
            : AppColors.textOf(context),
      ),
    );

    final button = OutlinedButton.icon(
      onPressed: onOpenFilters,
      icon: const Icon(Icons.tune_rounded, size: 18),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        backgroundColor: filter.activeCount > 0
            ? AppColors.primaryTintOf(context)
            : AppColors.surfaceOf(context),
        foregroundColor: AppColors.primaryInkOf(context),
        side: BorderSide(
          color: filter.activeCount > 0
              ? AppColors.primaryInkOf(context)
              : AppColors.borderOf(context),
        ),
      ),
    );

    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [count, const SizedBox(height: 8), button],
      );
    }
    return Row(
      children: [
        Expanded(child: count),
        const SizedBox(width: 12),
        button,
      ],
    );
  }
}
