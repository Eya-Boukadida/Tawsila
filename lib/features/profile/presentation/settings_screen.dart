import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';

const String _kPrefNotifBookings = 'tawsila_pref_notif_bookings';
const String _kPrefNotifDepartures = 'tawsila_pref_notif_departures';

/// Écran 20 — Paramètres de l'application (apparence, préférences locales, aide).
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late bool _notifBookings;
  late bool _notifDepartures;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    _notifBookings = prefs.getBool(_kPrefNotifBookings) ?? true;
    _notifDepartures = prefs.getBool(_kPrefNotifDepartures) ?? true;
  }

  Future<void> _setPref(String key, bool value) async {
    await ref.read(sharedPreferencesProvider).setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SectionTitle('Apparence'),
          SectionCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thème de l’interface',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded),
                        label: Text('Système'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_rounded),
                        label: Text('Clair'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_rounded),
                        label: Text('Sombre'),
                      ),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (s) =>
                        ref.read(themeModeProvider.notifier).setMode(s.first),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Activité et rappels'),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.confirmation_number_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Demandes et réponses'),
                  subtitle: const Text(
                    'Afficher les alertes de réservations dans le centre d’activité',
                  ),
                  value: _notifBookings,
                  onChanged: (v) {
                    setState(() => _notifBookings = v);
                    _setPref(_kPrefNotifBookings, v);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(
                    Icons.qr_code_2_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Rappels de code de départ'),
                  subtitle: const Text(
                    'Mettre en avant les trajets avec code OTP actif',
                  ),
                  value: _notifDepartures,
                  onChanged: (v) {
                    setState(() => _notifDepartures = v);
                    _setPref(_kPrefNotifDepartures, v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Compte et confidentialité'),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.language_rounded, color: AppColors.primary),
                  title: Text('Langue et devise'),
                  subtitle: Text('Français (Tunisie) · Dinar tunisien (TND)'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.help_outline_rounded,
                    color: AppColors.primary,
                  ),
                  title: const Text('Centre d’aide'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(Routes.help),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.shield_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Confidentialité et conditions'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push(Routes.about),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.danger,
                  ),
                  title: const Text(
                    'Suppression du compte',
                    style: TextStyle(color: AppColors.danger),
                  ),
                  subtitle: const Text(
                    'Comment demander l’effacement de vos données',
                  ),
                  onTap: () => AppFeedback.confirm(
                    context,
                    title: 'Suppression du compte',
                    message:
                        'Pour des raisons de traçabilité des trajets et '
                        'signalements, la suppression définitive s’effectue '
                        'sur demande auprès de l’équipe Tawsila depuis la '
                        'rubrique Confidentialité.',
                    confirmLabel: 'Compris',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
