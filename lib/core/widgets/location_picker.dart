import 'package:flutter/material.dart';

import '../data/governorates.dart';
import '../theme/app_colors.dart';
import 'governorate_image.dart';

/// Lieu choisi dans la liste normalisée : gouvernorat + ville.
class PlaceSelection {
  const PlaceSelection({required this.governorateId, this.city});

  final String governorateId;

  /// Ville précise ; `null` = « toutes les villes du gouvernorat »
  /// (autorisé uniquement pour la recherche).
  final String? city;

  String get label => city ?? governorateName(governorateId);

  @override
  bool operator ==(Object other) =>
      other is PlaceSelection &&
      other.governorateId == governorateId &&
      other.city == city;

  @override
  int get hashCode => Object.hash(governorateId, city);
}

/// Champ de sélection d'un lieu avec vignette du gouvernorat.
class PlaceField extends StatelessWidget {
  const PlaceField({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    required this.onChanged,
    this.allowAnyCity = false,
    this.errorText,
  });

  final String label;
  final IconData icon;
  final PlaceSelection? value;
  final ValueChanged<PlaceSelection> onChanged;
  final bool allowAnyCity;
  final String? errorText;

  Future<void> _open(BuildContext context) async {
    final result = await showPlacePicker(
      context,
      title: label,
      initial: value,
      allowAnyCity: allowAnyCity,
    );
    if (result != null) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final v = value;
    final hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _open(context),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: hasError
                      ? AppColors.dangerTextOf(context)
                      : AppColors.fieldBorderOf(context),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  v == null
                      ? Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: AppColors.primaryTintOf(context),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            icon,
                            color: AppColors.primaryInkOf(context),
                          ),
                        )
                      : GovernorateImage(
                          governorateId: v.governorateId,
                          width: 54,
                          height: 54,
                          radius: 12,
                        ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          v == null ? 'Choisir une ville' : v.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            color: v == null
                                ? AppColors.mutedOf(context)
                                : AppColors.textOf(context),
                          ),
                        ),
                        if (v != null)
                          Text(
                            v.city == null
                                ? 'Toutes les villes'
                                : 'Gouvernorat de ${governorateName(v.governorateId)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.unfold_more_rounded,
                    color: AppColors.mutedOf(context),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(left: 14, top: 6),
            child: Text(
              errorText!,
              style: TextStyle(
                color: AppColors.dangerTextOf(context),
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}

/// Feuille de sélection en deux étapes : gouvernorat puis ville.
Future<PlaceSelection?> showPlacePicker(
  BuildContext context, {
  required String title,
  PlaceSelection? initial,
  bool allowAnyCity = false,
}) {
  return showModalBottomSheet<PlaceSelection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PlacePickerSheet(
      title: title,
      initial: initial,
      allowAnyCity: allowAnyCity,
    ),
  );
}

class _PlacePickerSheet extends StatefulWidget {
  const _PlacePickerSheet({
    required this.title,
    required this.initial,
    required this.allowAnyCity,
  });

  final String title;
  final PlaceSelection? initial;
  final bool allowAnyCity;

  @override
  State<_PlacePickerSheet> createState() => _PlacePickerSheetState();
}

class _PlacePickerSheetState extends State<_PlacePickerSheet> {
  Governorate? _selected;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selected = governorateById(widget.initial?.governorateId);
  }

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ûüù]'), 'u')
      .replaceAll(RegExp('[’\']'), '');

  List<Governorate> get _filtered {
    if (_query.isEmpty) return kGovernorates;
    final q = _norm(_query);
    return kGovernorates
        .where(
          (g) =>
              _norm(g.name).contains(q) ||
              g.cities.any((c) => _norm(c).contains(q)),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.85;
    return SizedBox(
      height: height,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: _selected == null ? _governorates() : _cities(_selected!),
      ),
    );
  }

  Widget _governorates() {
    final items = _filtered;
    return Column(
      key: const ValueKey('govs'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            widget.title,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Gouvernorat ou ville…',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('Aucun lieu ne correspond.'))
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.35,
                  ),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final g = items[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _selected = g),
                      child: GovernorateImage(
                        governorateId: g.id,
                        showLabel: true,
                        sublabel: g.region,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _cities(Governorate g) {
    final currentCity = widget.initial?.governorateId == g.id
        ? widget.initial?.city
        : null;
    return Column(
      key: ValueKey('cities-${g.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 20, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Retour aux gouvernorats',
                onPressed: () => setState(() => _selected = null),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Text(
                  g.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GovernorateImage(
            governorateId: g.id,
            height: 150,
            showLabel: true,
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            children: [
              if (widget.allowAnyCity)
                _cityTile(
                  title: 'Toutes les villes de ${g.name}',
                  icon: Icons.select_all_rounded,
                  selected:
                      widget.initial?.governorateId == g.id &&
                      widget.initial?.city == null,
                  onTap: () => Navigator.of(
                    context,
                  ).pop(PlaceSelection(governorateId: g.id)),
                ),
              for (final c in g.cities)
                _cityTile(
                  title: c,
                  icon: c == g.capital
                      ? Icons.location_city_rounded
                      : Icons.place_outlined,
                  subtitle: c == g.capital ? 'Chef-lieu' : null,
                  selected: c == currentCity,
                  onTap: () => Navigator.of(
                    context,
                  ).pop(PlaceSelection(governorateId: g.id, city: c)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cityTile({
    required String title,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    String? subtitle,
  }) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      selected: selected,
      selectedTileColor: AppColors.primaryTintOf(context),
      leading: Icon(icon, color: AppColors.primaryInkOf(context)),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      ),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Icon(
        selected ? Icons.check_rounded : Icons.chevron_right_rounded,
        color: selected
            ? AppColors.primaryInkOf(context)
            : AppColors.mutedOf(context),
      ),
      onTap: onTap,
    );
  }
}
