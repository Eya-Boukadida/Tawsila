import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/governorate_image.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/data/vehicle_repository.dart';
import '../data/ride_repository.dart';
import '../domain/ride.dart';
import '../domain/ride_draft.dart';

/// Écran 6 — Publier (ou modifier) un trajet : formulaire validé et
/// récapitulatif (F-06, F-07, F-09).
class PublishRideScreen extends ConsumerStatefulWidget {
  const PublishRideScreen({super.key, this.editRideId});

  final String? editRideId;

  bool get isEdit => editRideId != null;

  @override
  ConsumerState<PublishRideScreen> createState() => _PublishRideScreenState();
}

class _PublishRideScreenState extends ConsumerState<PublishRideScreen> {
  final _form = GlobalKey<FormState>();
  final _price = TextEditingController();
  final _meeting = TextEditingController();
  final _description = TextEditingController();

  PlaceSelection? _from;
  PlaceSelection? _to;
  DateTime? _date;
  TimeOfDay? _time;
  int _seats = 3;
  int _seatsTaken = 0;
  bool _loading = false;
  bool _prefilled = false;
  List<String> _errors = const [];

  /// Identifiant fixé dès l'ouverture : réessayer ne crée pas de doublon.
  late final String _rideId =
      widget.editRideId ?? ref.read(rideRepositoryProvider).newRideId();

  @override
  void dispose() {
    _price.dispose();
    _meeting.dispose();
    _description.dispose();
    super.dispose();
  }

  bool get _routeLocked => widget.isEdit && _seatsTaken > 0;

  void _prefill(Ride r) {
    if (_prefilled) return;
    _prefilled = true;
    _from = PlaceSelection(governorateId: r.fromGovernorate, city: r.fromCity);
    _to = PlaceSelection(governorateId: r.toGovernorate, city: r.toCity);
    _date = DayMath.dateOnly(r.departureAt);
    _time = TimeOfDay.fromDateTime(r.departureAt);
    _seats = r.seatsTotal;
    _seatsTaken = r.seatsTaken;
    _price.text = r.priceTnd.toStringAsFixed(2);
    _meeting.text = r.meetingPoint;
    _description.text = r.description;
  }

  void _setPrice(double value) {
    final clamped = value.clamp(0, 500).toDouble();
    setState(() {
      _price.text = clamped.toStringAsFixed(2);
    });
  }

  void _stepPrice(double delta) {
    final current = Validators.parsePrice(_price.text) ?? 0;
    final stepped = ((current + delta) * 2).round() / 2;
    _setPrice(stepped);
  }

  DateTime? get _departureAt => (_date == null || _time == null)
      ? null
      : DateTime(
          _date!.year,
          _date!.month,
          _date!.day,
          _time!.hour,
          _time!.minute,
        );

  RideDraft get _draft => RideDraft(
    fromGovernorate: _from?.governorateId,
    fromCity: _from?.city,
    toGovernorate: _to?.governorateId,
    toCity: _to?.city,
    departureAt: _departureAt,
    seats: _seats,
    priceTnd: Validators.parsePrice(_price.text),
    meetingPoint: _meeting.text,
    description: _description.text,
  );

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DayMath.dateOnly(now),
      lastDate: now.add(const Duration(days: 90)),
      helpText: 'Date de départ',
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? const TimeOfDay(hour: 8, minute: 0),
      helpText: 'Heure de départ',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final parsed = Validators.parsePrice(_price.text);
    if (parsed != null && Validators.price(_price.text) == null) {
      _price.text = parsed.toStringAsFixed(2);
    }
    final formOk = _form.currentState!.validate();
    final errors = _draft.validate(acceptedSeats: _seatsTaken);
    setState(() => _errors = errors);
    if (!formOk || errors.isNotEmpty) return;

    final confirmed = await _showRecap();
    if (confirmed != true || !mounted) return;

    setState(() => _loading = true);
    try {
      final repo = ref.read(rideRepositoryProvider);
      if (widget.isEdit) {
        await repo.update(_rideId, _draft);
      } else {
        await repo.create(_rideId, _draft);
      }
      if (!mounted) return;
      AppFeedback.success(
        context,
        widget.isEdit ? 'Trajet mis à jour.' : 'Trajet publié avec succès !',
      );
      if (widget.isEdit) {
        context.pop();
      } else {
        context.pushReplacement(Routes.manageRide(_rideId));
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool?> _showRecap() {
    final d = _draft;
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Récapitulatif', style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            RouteImages(
              fromGovernorateId: d.fromGovernorate,
              toGovernorateId: d.toGovernorate,
              fromCity: d.fromCity,
              toCity: d.toCity,
              height: 110,
            ),
            const SizedBox(height: 8),
            InfoRow(
              icon: Icons.calendar_today_rounded,
              label: 'Départ',
              value:
                  '${Fmt.dateLong(d.departureAt!)} à ${Fmt.time(d.departureAt!)}',
            ),
            InfoRow(
              icon: Icons.place_rounded,
              label: 'Point de rencontre',
              value: d.meetingPoint.trim(),
            ),
            InfoRow(
              icon: Icons.event_seat_rounded,
              label: 'Places proposées',
              value: Fmt.seats(d.seats!),
            ),
            InfoRow(
              icon: Icons.payments_rounded,
              label: 'Contribution par passager',
              value: Fmt.tnd(d.priceTnd!),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(widget.isEdit ? 'Enregistrer' : 'Publier le trajet'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Modifier'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEdit) {
      final rideAsync = ref.watch(rideProvider(widget.editRideId!));
      return rideAsync.when(
        loading: () => const Scaffold(body: LoadingView()),
        error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(error: e)),
        data: (ride) {
          final uid = ref.watch(currentUidProvider);
          if (ride == null || ride.driverId != uid) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyView(
                icon: Icons.block_rounded,
                title: 'Modification impossible',
                message: 'Seul le conducteur peut modifier ce trajet.',
              ),
            );
          }
          if (!ride.isEditable) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyView(
                icon: Icons.lock_clock_rounded,
                title: 'Trajet non modifiable',
                message: 'Un trajet annulé ou passé ne peut plus être modifié.',
              ),
            );
          }
          _prefill(ride);
          return _scaffold();
        },
      );
    }
    return _scaffold();
  }

  Widget _scaffold() {
    final vehicle = ref.watch(myVehicleProvider).dataOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Modifier le trajet' : 'Publier un trajet'),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              RouteImages(
                fromGovernorateId: _from?.governorateId,
                toGovernorateId: _to?.governorateId,
                fromCity: _from?.city ?? 'Départ',
                toCity: _to?.city ?? 'Arrivée',
                height: 120,
              ),
              const SizedBox(height: 16),
              if (_routeLocked) ...[
                const InlineMessage(
                  type: InlineMessageType.info,
                  message:
                      'Des passagers sont déjà acceptés : l’itinéraire, la date '
                      'et la contribution ne peuvent plus être modifiés. Vous '
                      'pouvez ajuster le point de rencontre, la description et '
                      'le nombre de places.',
                ),
                const SizedBox(height: 14),
              ],
              const SectionTitle('Itinéraire'),
              IgnorePointer(
                ignoring: _routeLocked,
                child: Opacity(
                  opacity: _routeLocked ? 0.55 : 1,
                  child: Column(
                    children: [
                      PlaceField(
                        label: 'Ville de départ',
                        icon: Icons.trip_origin_rounded,
                        value: _from,
                        onChanged: (p) => setState(() => _from = p),
                      ),
                      const SizedBox(height: 10),
                      PlaceField(
                        label: 'Ville d’arrivée',
                        icon: Icons.location_on_rounded,
                        value: _to,
                        onChanged: (p) => setState(() => _to = p),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _PickerTile(
                              icon: Icons.calendar_today_rounded,
                              label: 'Date',
                              value: _date == null ? null : Fmt.date(_date!),
                              onTap: _pickDate,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _PickerTile(
                              icon: Icons.schedule_rounded,
                              label: 'Heure',
                              value: _time == null
                                  ? null
                                  : '${_time!.hour.toString().padLeft(2, '0')}:'
                                        '${_time!.minute.toString().padLeft(2, '0')}',
                              onTap: _pickTime,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const SectionTitle('Places et contribution'),
              SectionCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.event_seat_rounded, color: AppColors.primary),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Places proposées',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Retirer une place',
                      onPressed: _seats > 1 && _seats > _seatsTaken
                          ? () => setState(() => _seats--)
                          : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        '$_seats',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Ajouter une place',
                      onPressed: _seats < 8
                          ? () => setState(() => _seats++)
                          : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _price,
                enabled: !_routeLocked,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  TextInputFormatter.withFunction((oldValue, newValue) {
                    if (newValue.text.isEmpty) return newValue;
                    final valid = RegExp(
                      r'^\d{0,3}([.,]\d{0,2})?$',
                    ).hasMatch(newValue.text);
                    return valid ? newValue : oldValue;
                  }),
                ],
                onEditingComplete: () {
                  final parsed = Validators.parsePrice(_price.text);
                  if (parsed != null) _setPrice(parsed);
                  FocusScope.of(context).unfocus();
                },
                validator: Validators.price,
                decoration: InputDecoration(
                  labelText: 'Contribution par passager',
                  hintText: '15.00',
                  suffixText: 'TND',
                  helperText: '2 décimales fixes après la virgule (ex. 15.00 TND)',
                  prefixIcon: const Icon(Icons.payments_outlined),
                  suffixIcon: _routeLocked
                      ? null
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: '- 0,50 TND',
                              onPressed: () => _stepPrice(-0.5),
                              icon: const Icon(Icons.remove_circle_outline_rounded),
                            ),
                            IconButton(
                              tooltip: '+ 0,50 TND',
                              onPressed: () => _stepPrice(0.5),
                              icon: const Icon(Icons.add_circle_outline_rounded),
                            ),
                          ],
                        ),
                ),
              ),
              if (!_routeLocked) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final preset in const [5.0, 10.0, 15.0, 20.0, 30.0])
                      ChoiceChip(
                        label: Text(Fmt.tnd(preset)),
                        selected: Validators.parsePrice(_price.text) == preset,
                        onSelected: (_) => _setPrice(preset),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SectionCard(
                title: 'Véhicule affiché sur l’annonce',
                trailing: TextButton(
                  onPressed: () => context.push(Routes.editVehicle),
                  child: Text(vehicle == null ? 'Configurer' : 'Modifier'),
                ),
                onTap: () => context.push(Routes.editVehicle),
                child: vehicle == null
                    ? Text(
                        'Ajoutez la marque et le modèle de votre voiture pour '
                        'rassurer les passagers.',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    : Row(
                        children: [
                          const Icon(
                            Icons.directions_car_rounded,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              vehicle.summary,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
              const SectionTitle('Rendez-vous'),
              TextFormField(
                controller: _meeting,
                textCapitalization: TextCapitalization.sentences,
                validator: Validators.meetingPoint,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Point de rencontre',
                  hintText: 'ex. Station de métro Tunis Marine',
                  prefixIcon: Icon(Icons.place_outlined),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _description,
                textCapitalization: TextCapitalization.sentences,
                validator: Validators.description,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Description (facultatif)',
                  hintText: 'Bagages acceptés, pauses prévues, climatisation…',
                  alignLabelWithHint: true,
                ),
              ),
              if (_errors.isNotEmpty) ...[
                const SizedBox(height: 8),
                InlineMessage(message: _errors.join('\n')),
              ],
              const SizedBox(height: 20),
              PrimaryButton(
                label: widget.isEdit ? 'Vérifier et enregistrer' : 'Vérifier et publier',
                icon: Icons.check_rounded,
                loading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: 10),
              Text(
                'Les trajets sont visibles par tous les membres connectés. '
                'Votre numéro reste masqué jusqu’à l’acceptation d’un passager.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: Theme.of(context).textTheme.bodySmall),
                    Text(
                      value ?? 'Choisir',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: value == null
                            ? AppColors.textMuted
                            : AppColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
