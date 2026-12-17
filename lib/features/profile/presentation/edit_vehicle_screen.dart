import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/photo_picker.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/photo_widgets.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/data/auth_repository.dart';
import '../data/vehicle_repository.dart';
import '../domain/vehicle.dart';

/// Ajout ou modification du véhicule du conducteur (marque, modèle, couleur,
/// année, places et photo facultative).
class EditVehicleScreen extends ConsumerStatefulWidget {
  const EditVehicleScreen({super.key});

  @override
  ConsumerState<EditVehicleScreen> createState() => _EditVehicleScreenState();
}

class _EditVehicleScreenState extends ConsumerState<EditVehicleScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _make = TextEditingController();
  final TextEditingController _model = TextEditingController();
  final TextEditingController _color = TextEditingController();
  final TextEditingController _year = TextEditingController();

  int _seats = 4;
  String _photoData = '';
  bool _prefilled = false;
  bool _loading = false;
  String? _error;

  static const List<String> _popularColors = [
    'Blanc',
    'Gris',
    'Noir',
    'Bleu',
    'Rouge',
    'Argent',
  ];

  @override
  void dispose() {
    _make.dispose();
    _model.dispose();
    _color.dispose();
    _year.dispose();
    super.dispose();
  }

  void _prefill(Vehicle? v) {
    if (_prefilled || v == null) return;
    _prefilled = true;
    _make.text = v.make;
    _model.text = v.model;
    _color.text = v.color;
    _year.text = v.year > 0 ? '${v.year}' : '';
    _seats = v.seats.clamp(1, 8);
    _photoData = v.photoData;
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await PhotoPicker.pickWithSheet(
        context,
        hasPhoto: _photoData.isNotEmpty,
        maxSize: 640,
        maxBytes: 95000,
      );
      if (picked != null && mounted) {
        setState(() => _photoData = picked);
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _save(Vehicle? existing) async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) return;
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref
          .read(vehicleRepositoryProvider)
          .save(
            uid: uid,
            make: _make.text,
            model: _model.text,
            color: _color.text,
            year: int.parse(_year.text.trim()),
            seats: _seats,
            photoData: _photoData,
            isNew: existing == null,
          );
      if (!mounted) return;
      AppFeedback.success(context, 'Véhicule enregistré.');
      context.pop();
    } catch (e) {
      if (mounted) setState(() => _error = AppException.from(e).message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final ok = await AppFeedback.confirm(
      context,
      title: 'Supprimer le véhicule ?',
      message: 'Les informations du véhicule ne seront plus affichées.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _loading = true);
    try {
      await ref.read(vehicleRepositoryProvider).delete(uid);
      if (!mounted) return;
      AppFeedback.success(context, 'Véhicule supprimé.');
      context.pop();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicleAsync = ref.watch(myVehicleProvider);
    final existing = vehicleAsync.dataOrNull;
    _prefill(existing);

    return Scaffold(
      appBar: AppBar(
        title: Text(existing == null ? 'Mon véhicule' : 'Modifier le véhicule'),
        actions: [
          if (existing != null)
            IconButton(
              tooltip: 'Supprimer le véhicule',
              onPressed: _loading ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: vehicleAsync.isLoading && !vehicleAsync.hasValue
          ? const LoadingView()
          : SafeArea(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                  children: [
                    if (_error != null) ...[
                      InlineMessage(message: _error!),
                      const SizedBox(height: 14),
                    ],
                    const SectionTitle('Photo du véhicule (facultative)'),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _pickPhoto,
                      child: Container(
                        height: 168,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtleOf(context),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.borderOf(context),
                          ),
                        ),
                        child: _photoData.isNotEmpty
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  PhotoImage(
                                    source: _photoData,
                                    radius: 20,
                                  ),
                                  Positioned(
                                    right: 10,
                                    bottom: 10,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.65,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.camera_alt_outlined,
                                            color: Colors.white,
                                            size: 16,
                                          ),
                                          SizedBox(width: 6),
                                          Text(
                                            'Modifier',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 36,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Ajouter une photo du véhicule',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Aide les passagers à vous reconnaître',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionTitle('Caractéristiques'),
                    TextFormField(
                      controller: _make,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Indiquez la marque.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Marque',
                        hintText: 'ex. Peugeot, Volkswagen, Kia…',
                        prefixIcon: Icon(Icons.directions_car_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _model,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Indiquez le modèle.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Modèle',
                        hintText: 'ex. 208, Golf 7, Picanto…',
                        prefixIcon: Icon(Icons.local_taxi_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _color,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Indiquez la couleur.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Couleur',
                        hintText: 'ex. Blanc, Gris, Noir…',
                        prefixIcon: Icon(Icons.palette_outlined),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final c in _popularColors)
                          ChoiceChip(
                            label: Text(c),
                            selected:
                                _color.text.trim().toLowerCase() ==
                                c.toLowerCase(),
                            onSelected: (_) =>
                                setState(() => _color.text = c),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _year,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      validator: (v) {
                        final y = int.tryParse((v ?? '').trim());
                        if (y == null) return 'Indiquez l’année.';
                        final maxYear = DateTime.now().year + 1;
                        if (y < 1980 || y > maxYear) {
                          return 'Année entre 1980 et $maxYear.';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Année',
                        hintText: 'ex. 2021',
                        prefixIcon: Icon(Icons.calendar_today_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SectionCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_seat_rounded,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Nombre de places',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: _seats > 1
                                ? () => setState(() => _seats--)
                                : null,
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          SizedBox(
                            width: 36,
                            child: Text(
                              '$_seats',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: _seats < 8
                                ? () => setState(() => _seats++)
                                : null,
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    PrimaryButton(
                      label: 'Enregistrer le véhicule',
                      icon: Icons.check_rounded,
                      loading: _loading,
                      onPressed: () => _save(existing),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
