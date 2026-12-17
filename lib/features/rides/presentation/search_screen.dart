import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/governorate_image.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/state_views.dart';
import '../data/ride_repository.dart';

const String _kRecentSearchesKey = 'tawsila_recent_searches_v1';

/// Écran 6 — Recherche de trajet dédiée avec aperçu photo réel des gouvernorats
/// et historique local des recherches récentes.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  PlaceSelection? _from = const PlaceSelection(governorateId: 'tunis');
  PlaceSelection? _to = const PlaceSelection(governorateId: 'sousse');
  DateTime? _date;
  String? _error;

  static const _corridors = [
    ('tunis', 'sousse'),
    ('tunis', 'sfax'),
    ('sousse', 'monastir'),
    ('tunis', 'bizerte'),
    ('sfax', 'gabes'),
    ('tozeur', 'gafsa'),
  ];

  List<RideSearch> _loadRecents() {
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getStringList(_kRecentSearchesKey) ?? const [];
    final items = <RideSearch>[];
    for (final entry in raw) {
      try {
        final decoded = jsonDecode(entry);
        if (decoded is Map<String, dynamic>) {
          final map = decoded.map((k, v) => MapEntry(k, v.toString()));
          final s = RideSearch.fromQuery(map);
          if (s != null) items.add(s);
        }
      } catch (_) {}
    }
    return items;
  }

  Future<void> _saveRecent(RideSearch s) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final current = _loadRecents()
      ..removeWhere(
        (e) =>
            e.fromGovernorate == s.fromGovernorate &&
            e.toGovernorate == s.toGovernorate &&
            e.fromCity == s.fromCity &&
            e.toCity == s.toCity,
      );
    final updated = [s, ...current].take(5).toList();
    await prefs.setStringList(
      _kRecentSearchesKey,
      updated.map((e) => jsonEncode(e.toQuery())).toList(),
    );
  }

  Future<void> _clearRecents() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_kRecentSearchesKey);
    if (mounted) setState(() {});
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DayMath.dateOnly(now),
      lastDate: now.add(const Duration(days: 90)),
      helpText: 'Date du trajet',
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  void _swap() => setState(() {
    final tmp = _from;
    _from = _to;
    _to = tmp;
  });

  Future<void> _submit() async {
    if (_from == null || _to == null) {
      setState(() => _error = 'Choisissez un départ et une arrivée.');
      return;
    }
    if (_from!.governorateId == _to!.governorateId &&
        _from!.city != null &&
        _from!.city == _to!.city) {
      setState(() => _error = 'Le départ et l’arrivée sont identiques.');
      return;
    }
    setState(() => _error = null);
    final s = RideSearch(
      fromGovernorate: _from!.governorateId,
      toGovernorate: _to!.governorateId,
      fromCity: _from!.city,
      toCity: _to!.city,
      date: _date,
    );
    await _saveRecent(s);
    if (mounted) {
      await context.push(Routes.searchResults(s));
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final recents = _loadRecents();
    return Scaffold(
      appBar: AppBar(title: const Text('Rechercher un trajet')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          RouteImages(
            fromGovernorateId: _from?.governorateId,
            toGovernorateId: _to?.governorateId,
            fromCity: _from?.label,
            toCity: _to?.label,
            height: 142,
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    Column(
                      children: [
                        PlaceField(
                          label: 'Départ',
                          icon: Icons.trip_origin_rounded,
                          value: _from,
                          allowAnyCity: true,
                          onChanged: (p) => setState(() {
                            _from = p;
                            _error = null;
                          }),
                        ),
                        const SizedBox(height: 10),
                        PlaceField(
                          label: 'Arrivée',
                          icon: Icons.location_on_rounded,
                          value: _to,
                          allowAnyCity: true,
                          onChanged: (p) => setState(() {
                            _to = p;
                            _error = null;
                          }),
                        ),
                      ],
                    ),
                    Positioned(
                      right: 44,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Material(
                          color: AppColors.primary,
                          shape: const CircleBorder(),
                          elevation: 2,
                          child: IconButton(
                            tooltip: 'Inverser',
                            onPressed: _swap,
                            icon: const Icon(
                              Icons.swap_vert_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Toutes dates'),
                      selected: _date == null,
                      onSelected: (_) => setState(() => _date = null),
                    ),
                    ChoiceChip(
                      label: const Text('Aujourd’hui'),
                      selected:
                          _date != null &&
                          Fmt.dateKey(_date!) == Fmt.dateKey(DateTime.now()),
                      onSelected: (_) => setState(() => _date = DateTime.now()),
                    ),
                    ChoiceChip(
                      avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                      label: Text(
                        _date == null ? 'Choisir un jour…' : Fmt.date(_date!),
                      ),
                      selected:
                          _date != null &&
                          Fmt.dateKey(_date!) != Fmt.dateKey(DateTime.now()),
                      onSelected: (_) => _pickDate(),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  InlineMessage(message: _error!),
                ],
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Afficher les trajets',
                  icon: Icons.search_rounded,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
          if (recents.isNotEmpty) ...[
            const SizedBox(height: 18),
            SectionTitle(
              'Recherches récentes',
              action: TextButton(
                onPressed: _clearRecents,
                child: const Text('Effacer'),
              ),
            ),
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < recents.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.history_rounded,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        '${recents[i].fromCity ?? governorateName(recents[i].fromGovernorate)} → '
                        '${recents[i].toCity ?? governorateName(recents[i].toGovernorate)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        recents[i].date == null
                            ? 'Toutes les dates'
                            : Fmt.dateLong(recents[i].date!),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          context.push(Routes.searchResults(recents[i])),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          const SectionTitle('Suggestions en Tunisie'),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.55,
            ),
            itemCount: _corridors.length,
            itemBuilder: (_, i) {
              final (fromGov, toGov) = _corridors[i];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => context.push(
                  Routes.searchResults(
                    RideSearch(
                      fromGovernorate: fromGov,
                      toGovernorate: toGov,
                    ),
                  ),
                ),
                child: GovernorateImage(
                  governorateId: toGov,
                  radius: 16,
                  showLabel: true,
                  label: '${governorateName(fromGov)} → ${governorateName(toGov)}',
                  sublabel: 'Explorer l’axe',
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
