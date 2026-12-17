import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/ride.dart';

enum RideSortOption { earliest, cheapest, mostSeats }

enum RideTimeSlot { all, morning, afternoon, evening }

/// Filtres et tri appliqués aux résultats de recherche (Écran 7).
class RideSearchFilter {
  const RideSearchFilter({
    this.sort = RideSortOption.earliest,
    this.timeSlot = RideTimeSlot.all,
    this.maxPriceTnd,
    this.minSeats = 1,
  });

  final RideSortOption sort;
  final RideTimeSlot timeSlot;
  final int? maxPriceTnd;
  final int minSeats;

  int get activeCount {
    var count = 0;
    if (sort != RideSortOption.earliest) count++;
    if (timeSlot != RideTimeSlot.all) count++;
    if (maxPriceTnd != null) count++;
    if (minSeats > 1) count++;
    return count;
  }

  RideSearchFilter copyWith({
    RideSortOption? sort,
    RideTimeSlot? timeSlot,
    int? maxPriceTnd,
    bool clearMaxPrice = false,
    int? minSeats,
  }) => RideSearchFilter(
    sort: sort ?? this.sort,
    timeSlot: timeSlot ?? this.timeSlot,
    maxPriceTnd: clearMaxPrice ? null : (maxPriceTnd ?? this.maxPriceTnd),
    minSeats: minSeats ?? this.minSeats,
  );

  List<Ride> apply(List<Ride> input) {
    final filtered = input.where((r) {
      if (r.seatsAvailable < minSeats) return false;
      if (maxPriceTnd != null && r.priceTnd > maxPriceTnd!) return false;
      final hour = r.departureAt.hour;
      return switch (timeSlot) {
        RideTimeSlot.all => true,
        RideTimeSlot.morning => hour >= 5 && hour < 12,
        RideTimeSlot.afternoon => hour >= 12 && hour < 18,
        RideTimeSlot.evening => hour >= 18 || hour < 5,
      };
    }).toList();

    switch (sort) {
      case RideSortOption.earliest:
        filtered.sort((a, b) => a.departureAt.compareTo(b.departureAt));
      case RideSortOption.cheapest:
        filtered.sort((a, b) => a.priceTnd.compareTo(b.priceTnd));
      case RideSortOption.mostSeats:
        filtered.sort((a, b) => b.seatsAvailable.compareTo(a.seatsAvailable));
    }
    return filtered;
  }
}

Future<RideSearchFilter?> showSearchFiltersSheet(
  BuildContext context, {
  required RideSearchFilter current,
}) => showModalBottomSheet<RideSearchFilter>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _SearchFiltersSheet(initial: current),
);

class _SearchFiltersSheet extends StatefulWidget {
  const _SearchFiltersSheet({required this.initial});

  final RideSearchFilter initial;

  @override
  State<_SearchFiltersSheet> createState() => _SearchFiltersSheetState();
}

class _SearchFiltersSheetState extends State<_SearchFiltersSheet> {
  late RideSortOption _sort = widget.initial.sort;
  late RideTimeSlot _timeSlot = widget.initial.timeSlot;
  late double _maxPrice = (widget.initial.maxPriceTnd ?? 80).toDouble();
  late bool _limitPrice = widget.initial.maxPriceTnd != null;
  late int _minSeats = widget.initial.minSeats;

  void _reset() => setState(() {
    _sort = RideSortOption.earliest;
    _timeSlot = RideTimeSlot.all;
    _limitPrice = false;
    _maxPrice = 80;
    _minSeats = 1;
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Filtrer et trier',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _reset,
                  child: const Text('Réinitialiser'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Trier par', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Départ le plus tôt'),
                  selected: _sort == RideSortOption.earliest,
                  onSelected: (_) =>
                      setState(() => _sort = RideSortOption.earliest),
                ),
                ChoiceChip(
                  label: const Text('Prix croissant'),
                  selected: _sort == RideSortOption.cheapest,
                  onSelected: (_) =>
                      setState(() => _sort = RideSortOption.cheapest),
                ),
                ChoiceChip(
                  label: const Text('Plus de places'),
                  selected: _sort == RideSortOption.mostSeats,
                  onSelected: (_) =>
                      setState(() => _sort = RideSortOption.mostSeats),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Créneau horaire',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Toute la journée'),
                  selected: _timeSlot == RideTimeSlot.all,
                  onSelected: (_) =>
                      setState(() => _timeSlot = RideTimeSlot.all),
                ),
                ChoiceChip(
                  label: const Text('Matin (05h-12h)'),
                  selected: _timeSlot == RideTimeSlot.morning,
                  onSelected: (_) =>
                      setState(() => _timeSlot = RideTimeSlot.morning),
                ),
                ChoiceChip(
                  label: const Text('Après-midi (12h-18h)'),
                  selected: _timeSlot == RideTimeSlot.afternoon,
                  onSelected: (_) =>
                      setState(() => _timeSlot = RideTimeSlot.afternoon),
                ),
                ChoiceChip(
                  label: const Text('Soirée (18h+)'),
                  selected: _timeSlot == RideTimeSlot.evening,
                  onSelected: (_) =>
                      setState(() => _timeSlot = RideTimeSlot.evening),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Budget maximum',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Switch(
                  value: _limitPrice,
                  onChanged: (v) => setState(() => _limitPrice = v),
                ),
              ],
            ),
            if (_limitPrice) ...[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    'Jusqu’à ${_maxPrice.round()} TND',
                    style: TextStyle(
                      color: AppColors.primaryInkOf(context),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '5 — 120 TND',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              Slider(
                min: 5,
                max: 120,
                divisions: 23,
                value: _maxPrice.clamp(5, 120),
                onChanged: (v) => setState(() => _maxPrice = v),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Places disponibles minimum',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in [1, 2, 3, 4])
                  ChoiceChip(
                    label: Text('$n+'),
                    selected: _minSeats == n,
                    onSelected: (_) => setState(() => _minSeats = n),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(
                RideSearchFilter(
                  sort: _sort,
                  timeSlot: _timeSlot,
                  maxPriceTnd: _limitPrice ? _maxPrice.round() : null,
                  minSeats: _minSeats,
                ),
              ),
              child: const Text('Appliquer les filtres'),
            ),
          ],
        ),
      ),
    );
  }
}
