import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/photo_picker.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/data/auth_repository.dart';
import '../data/profile_repository.dart';
import '../domain/user_profile.dart';

/// Création (après inscription) ou modification du profil (F-03).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key, this.isOnboarding = false});

  final bool isOnboarding;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();
  PlaceSelection? _place;
  String? _placeError;
  String _photoData = '';
  bool _loading = false;
  bool _prefilled = false;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _prefill(UserProfile? p) {
    if (_prefilled || p == null) return;
    _prefilled = true;
    _first.text = p.firstName;
    _last.text = p.lastName;
    _phone.text = p.phone.isEmpty
        ? ''
        : Fmt.phone(p.phone).replaceFirst('+216 ', '');
    _photoData = p.photoData;
    if (p.governorate.isNotEmpty && p.city.isNotEmpty) {
      _place = PlaceSelection(governorateId: p.governorate, city: p.city);
    }
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await PhotoPicker.pickWithSheet(
        context,
        hasPhoto: _photoData.isNotEmpty,
        maxSize: 300,
        maxBytes: 55000,
      );
      if (picked != null && mounted) {
        setState(() => _photoData = picked);
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _save(UserProfile? existing) async {
    FocusScope.of(context).unfocus();
    final formOk = _form.currentState!.validate();
    setState(() => _placeError = _place?.city == null ? 'Choisissez votre ville.' : null);
    if (!formOk || _placeError != null) return;

    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(profileRepositoryProvider)
          .saveProfile(
            uid: user.uid,
            email: user.email ?? '',
            firstName: _first.text,
            lastName: _last.text,
            governorate: _place!.governorateId,
            city: _place!.city!,
            phone: Validators.normalizePhone(_phone.text)!,
            isNew: existing == null,
            photoData: _photoData,
          );
      if (!mounted) return;
      if (!widget.isOnboarding) {
        AppFeedback.success(context, 'Profil mis à jour.');
        context.pop();
      }
      // En mode onboarding, le routeur redirige vers l'accueil.
    } catch (e) {
      if (mounted) setState(() => _error = AppException.from(e).message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(currentProfileProvider);
    final existing = profileAsync.dataOrNull;
    _prefill(existing);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isOnboarding,
        title: Text(
          widget.isOnboarding ? 'Complétez votre profil' : 'Modifier le profil',
        ),
        actions: [
          if (widget.isOnboarding)
            TextButton(
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
              child: const Text('Déconnexion'),
            ),
        ],
      ),
      body: profileAsync.isLoading && !profileAsync.hasValue
          ? const LoadingView()
          : SafeArea(
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    if (widget.isOnboarding) ...[
                      const InlineMessage(
                        type: InlineMessageType.info,
                        message:
                            'Ces informations permettent aux autres membres de '
                            'vous reconnaître. Votre numéro n’est partagé '
                            'qu’après acceptation d’une réservation.',
                      ),
                      const SizedBox(height: 18),
                    ],
                    if (_error != null) ...[
                      InlineMessage(message: _error!),
                      const SizedBox(height: 16),
                    ],
                    Center(
                      child: Column(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(56),
                            onTap: _pickPhoto,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                InitialsAvatar(
                                  name: '${_first.text} ${_last.text}'.trim(),
                                  photoData: _photoData,
                                  size: 88,
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: AppColors.surfaceOf(context),
                                        width: 2.5,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_outlined,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _pickPhoto,
                            child: Text(
                              _photoData.isEmpty
                                  ? 'Ajouter une photo de profil'
                                  : 'Modifier la photo de profil',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_first.text.trim().isNotEmpty || _place != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primaryTintOf(context),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            InitialsAvatar(
                              name: '${_first.text} ${_last.text}'.trim(),
                              photoData: _photoData,
                              size: 40,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Aperçu public',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    [
                                      UserProfile.publicNameFrom(
                                        _first.text.trim(),
                                        _last.text.trim(),
                                      ),
                                      if (_place?.label != null) _place!.label,
                                    ].where((s) => s.isNotEmpty).join(' · '),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _first,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      validator: (v) => Validators.name(v, label: 'votre prénom'),
                      decoration: const InputDecoration(
                        labelText: 'Prénom',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _last,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      validator: (v) => Validators.name(v, label: 'votre nom'),
                      decoration: const InputDecoration(
                        labelText: 'Nom',
                        helperText: 'Seule l’initiale est visible publiquement',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    PlaceField(
                      label: 'Ville de résidence',
                      icon: Icons.home_work_outlined,
                      value: _place,
                      errorText: _placeError,
                      onChanged: (p) => setState(() {
                        _place = p;
                        _placeError = null;
                      }),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      validator: Validators.phone,
                      decoration: const InputDecoration(
                        labelText: 'Téléphone',
                        hintText: '22 123 456',
                        prefixText: '+216 ',
                        helperText: 'Masqué tant qu’une réservation n’est pas acceptée',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    const SizedBox(height: 26),
                    PrimaryButton(
                      label: widget.isOnboarding
                          ? 'Commencer à voyager'
                          : 'Enregistrer',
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
