import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/governorates.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/data/auth_repository.dart';
import '../../profile/domain/user_profile.dart';
import '../../reports/data/report_repository.dart';
import '../../reports/domain/report.dart';
import '../../rides/domain/ride.dart';
import '../../rides/presentation/widgets/ride_card.dart';
import '../data/admin_repository.dart';
import 'admin_audit_logs_screen.dart';
import 'admin_reports_screen.dart';
import 'widgets/admin_moderation_dialogs.dart';

/// Espace d'administration dédié Médina Moderne : vue d'ensemble KPIs, gestion
/// des comptes utilisateurs & suspensions, signalements, trajets et audit.
class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _tab = 0;

  Future<void> _logout() async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Se déconnecter ?',
      message: 'Vous quitterez l’espace d’administration Tawsila.',
      confirmLabel: 'Déconnexion',
      destructive: true,
    );
    if (ok) await ref.read(authRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider);
    final reports =
        ref.watch(allReportsProvider).dataOrNull ?? const <Report>[];
    final openReports = reports
        .where((r) => r.status != ReportStatus.closed)
        .length;

    return isAdmin.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(body: ErrorView(error: e)),
      data: (ok) {
        if (!ok) {
          return Scaffold(
            appBar: AppBar(title: const Text('Administration')),
            body: EmptyView(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Accès réservé',
              message: 'Cette section est réservée aux administrateurs.',
              actionLabel: 'Retour à l’accueil',
              onAction: () => context.go(Routes.home),
            ),
          );
        }

        return Scaffold(
          appBar: _tab == 0
              ? null
              : AppBar(
                  title: Text(switch (_tab) {
                    1 => 'Comptes utilisateurs',
                    2 => 'Signalements',
                    3 => 'Trajets publiés',
                    _ => 'Journal d’audit',
                  }),
                  actions: [
                    IconButton(
                      tooltip: 'Paramètres',
                      onPressed: () => context.push(Routes.settings),
                      icon: const Icon(Icons.tune_rounded),
                    ),
                    IconButton(
                      tooltip: 'Déconnexion',
                      onPressed: _logout,
                      icon: const Icon(Icons.logout_rounded),
                    ),
                  ],
                ),
          body: IndexedStack(
            index: _tab,
            children: [
              _OverviewTab(
                onSelectTab: (i) => setState(() => _tab = i),
                onLogout: _logout,
              ),
              const _UsersTab(),
              const AdminReportsBody(),
              const _RidesTab(),
              const AdminAuditLogsBody(),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: AppColors.borderOf(context)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: AppColors.isDark(context) ? 0.32 : 0.08,
                      ),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: NavigationBar(
                    selectedIndex: _tab,
                    backgroundColor: Colors.transparent,
                    onDestinationSelected: (i) => setState(() => _tab = i),
                    destinations: [
                      const NavigationDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard_rounded),
                        label: 'Aperçu',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.group_outlined),
                        selectedIcon: Icon(Icons.group_rounded),
                        label: 'Comptes',
                      ),
                      NavigationDestination(
                        icon: Badge(
                          isLabelVisible: openReports > 0,
                          label: Text('$openReports'),
                          child: const Icon(Icons.flag_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: openReports > 0,
                          label: Text('$openReports'),
                          child: const Icon(Icons.flag_rounded),
                        ),
                        label: 'Signaux',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.directions_car_outlined),
                        selectedIcon: Icon(Icons.directions_car_rounded),
                        label: 'Trajets',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.receipt_long_outlined),
                        selectedIcon: Icon(Icons.receipt_long_rounded),
                        label: 'Audit',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OverviewTab extends ConsumerWidget {
  const _OverviewTab({
    required this.onSelectTab,
    required this.onLogout,
  });

  final ValueChanged<int> onSelectTab;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(allUsersAdminProvider);
    final suspensionsAsync = ref.watch(allSuspensionsProvider);
    final reportsAsync = ref.watch(allReportsProvider);
    final ridesAsync = ref.watch(allRidesAdminProvider);
    final logsAsync = ref.watch(auditLogsProvider);
    final myUid = ref.watch(currentUidProvider);
    final userEmail = ref.watch(authStateProvider).dataOrNull?.email ?? '';

    final users = usersAsync.dataOrNull ?? const <UserProfile>[];
    final suspensions =
        suspensionsAsync.dataOrNull ?? const <String, UserSuspension>{};
    final reports = reportsAsync.dataOrNull ?? const <Report>[];
    final rides = ridesAsync.dataOrNull ?? const <Ride>[];
    final logs = logsAsync.dataOrNull ?? const <AuditLogEntry>[];

    final suspendedCount = suspensions.values.where((s) => s.suspended).length;
    final openReports = reports
        .where((r) => r.status != ReportStatus.closed)
        .length;
    final openRides = rides
        .where((r) => r.displayStatus() == RideDisplayStatus.open)
        .length;

    final countsByUser = countReportsByUser(reports, rides);
    final flaggedUsers = users
        .where((u) => u.uid != myUid && (countsByUser[u.uid] ?? 0) >= 2)
        .toList()
      ..sort(
        (a, b) =>
            (countsByUser[b.uid] ?? 0).compareTo(countsByUser[a.uid] ?? 0),
      );

    final top = MediaQuery.paddingOf(context).top;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            padding: EdgeInsets.fromLTRB(18, top + 16, 18, 22),
            decoration: const BoxDecoration(
              gradient: AppColors.heroGradient,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 44,
                        height: 44,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'ADMINISTRATEUR',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Console Tawsila',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Paramètres',
                      onPressed: () => context.push(Routes.settings),
                      icon: const Icon(Icons.tune_rounded, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: 'Se déconnecter',
                      onPressed: onLogout,
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                if (userEmail.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Connecté : $userEmail · Supervision uniquement '
                    '(publication et réservation désactivées)',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          sliver: SliverList.list(
            children: [
              Row(
                children: [
                  _StatBox(
                    icon: Icons.group_rounded,
                    color: AppColors.primary,
                    value: '${users.length}',
                    label: 'Comptes inscrits',
                    onTap: () => onSelectTab(1),
                  ),
                  const SizedBox(width: 10),
                  _StatBox(
                    icon: Icons.gpp_bad_rounded,
                    color: AppColors.danger,
                    value: '$suspendedCount',
                    label: 'Suspendus',
                    onTap: () => onSelectTab(1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _StatBox(
                    icon: Icons.flag_rounded,
                    color: AppColors.warning,
                    value: '$openReports',
                    label: 'Signaux à traiter',
                    onTap: () => onSelectTab(2),
                  ),
                  const SizedBox(width: 10),
                  _StatBox(
                    icon: Icons.directions_car_rounded,
                    color: AppColors.success,
                    value: '$openRides',
                    label: 'Trajets ouverts',
                    onTap: () => onSelectTab(3),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const SectionTitle('Comptes à surveiller (2+ signalements)'),
              if (flaggedUsers.isEmpty)
                const InlineMessage(
                  type: InlineMessageType.success,
                  icon: Icons.verified_user_outlined,
                  message:
                      'Aucun compte n’atteint le seuil d’alerte (2+ '
                      'signalements) pour le moment.',
                )
              else
                SectionCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < flaggedUsers.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        Builder(
                          builder: (context) {
                            final u = flaggedUsers[i];
                            final count = countsByUser[u.uid] ?? 0;
                            final isSuspended =
                                suspensions[u.uid]?.suspended == true;
                            return ListTile(
                              leading: InitialsAvatar(
                                name: u.fullName,
                                size: 42,
                              ),
                              title: Text(
                                u.fullName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '$count signalements · '
                                '${isSuspended ? 'Suspendu' : 'Actif'}',
                                style: TextStyle(
                                  color: isSuspended
                                      ? AppColors.danger
                                      : AppColors.warning,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              trailing: FilledButton.tonal(
                                onPressed: () => isSuspended
                                    ? confirmReactivateUser(
                                        context,
                                        ref,
                                        uid: u.uid,
                                        label: u.fullName,
                                      )
                                    : showSuspendUserDialog(
                                        context,
                                        ref,
                                        uid: u.uid,
                                        label: u.fullName,
                                      ),
                                child: Text(
                                  isSuspended ? 'Réactiver' : 'Suspendre',
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              SectionTitle(
                'Dernières actions d’audit',
                action: TextButton(
                  onPressed: () => onSelectTab(4),
                  child: const Text('Tout voir'),
                ),
              ),
              if (logs.isEmpty)
                const InlineMessage(
                  type: InlineMessageType.info,
                  message: 'Aucune entrée récente dans le journal.',
                )
              else
                for (final entry in logs.take(4)) ...[
                  AuditLogTile(entry: entry),
                  const SizedBox(height: 8),
                ],
              const SizedBox(height: 10),
              SectionCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.shield_outlined,
                        color: AppColors.primary,
                      ),
                      title: const Text('Sécurité, Spark et confidentialité'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(Routes.about),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SectionCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _UserFilter { all, active, suspended, flagged }

class _UsersTab extends ConsumerStatefulWidget {
  const _UsersTab();

  @override
  ConsumerState<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends ConsumerState<_UsersTab> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  _UserFilter _filter = _UserFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(allUsersAdminProvider);
    final suspensions =
        ref.watch(allSuspensionsProvider).dataOrNull ??
        const <String, UserSuspension>{};
    final reports =
        ref.watch(allReportsProvider).dataOrNull ?? const <Report>[];
    final rides =
        ref.watch(allRidesAdminProvider).dataOrNull ?? const <Ride>[];
    final myUid = ref.watch(currentUidProvider);
    final countsByUser = countReportsByUser(reports, rides);

    return usersAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(allUsersAdminProvider),
      ),
      data: (users) {
        if (users.isEmpty) {
          return const EmptyView(
            icon: Icons.group_off_outlined,
            title: 'Aucun compte inscrit',
            message: 'Les comptes utilisateurs apparaîtront ici.',
          );
        }

        final q = _query.trim().toLowerCase();
        final filtered = users.where((u) {
          final isSusp = suspensions[u.uid]?.suspended == true;
          final repCount = countsByUser[u.uid] ?? 0;

          final matchesFilter = switch (_filter) {
            _UserFilter.all => true,
            _UserFilter.active => !isSusp,
            _UserFilter.suspended => isSusp,
            _UserFilter.flagged => repCount >= 2,
          };
          if (!matchesFilter) return false;
          if (q.isEmpty) return true;
          return u.fullName.toLowerCase().contains(q) ||
              u.email.toLowerCase().contains(q) ||
              u.phone.toLowerCase().contains(q) ||
              u.city.toLowerCase().contains(q) ||
              u.uid.toLowerCase().contains(q);
        }).toList();

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: [
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Rechercher nom, e-mail, téléphone, ville…',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text('Tous (${users.length})'),
                            selected: _filter == _UserFilter.all,
                            onSelected: (_) =>
                                setState(() => _filter = _UserFilter.all),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Actifs'),
                            selected: _filter == _UserFilter.active,
                            onSelected: (_) =>
                                setState(() => _filter = _UserFilter.active),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Suspendus'),
                            selected: _filter == _UserFilter.suspended,
                            onSelected: (_) =>
                                setState(() => _filter = _UserFilter.suspended),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Signalés (2+)'),
                            selected: _filter == _UserFilter.flagged,
                            onSelected: (_) =>
                                setState(() => _filter = _UserFilter.flagged),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: Icons.person_search_rounded,
                  title: 'Aucun compte correspondant',
                  message: 'Essayez un autre filtre ou terme de recherche.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final u = filtered[i];
                    final susp = suspensions[u.uid];
                    final isSusp = susp?.suspended == true;
                    final repCount = countsByUser[u.uid] ?? 0;
                    final isSelf = u.uid == myUid;

                    return SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              InitialsAvatar(name: u.fullName, size: 46),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      u.fullName.isEmpty
                                          ? 'Profil incomplet'
                                          : u.fullName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15.5,
                                      ),
                                    ),
                                    Text(
                                      u.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              StatusChip(
                                label: isSusp ? 'Suspendu' : 'Actif',
                                color: isSusp
                                    ? AppColors.danger
                                    : AppColors.success,
                                background: isSusp
                                    ? AppColors.dangerLight
                                    : AppColors.successLight,
                                icon: isSusp
                                    ? Icons.block_rounded
                                    : Icons.check_circle_rounded,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            children: [
                              if (u.phone.isNotEmpty)
                                Text(
                                  Fmt.phone(u.phone),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              if (u.city.isNotEmpty)
                                Text(
                                  '${u.city} (${governorateName(u.governorate)})',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              if (u.createdAt != null)
                                Text(
                                  'Inscrit : ${Fmt.dateShort(u.createdAt!)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                          if (repCount > 0) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    (repCount >= 2
                                            ? AppColors.danger
                                            : AppColors.warning)
                                        .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '$repCount signalement${repCount > 1 ? 's' : ''}',
                                style: TextStyle(
                                  color: repCount >= 2
                                      ? AppColors.danger
                                      : AppColors.warning,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                          if (isSusp && (susp?.reason ?? '').isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Motif : ${susp!.reason}',
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () =>
                                    context.push(Routes.driverProfile(u.uid)),
                                icon: const Icon(
                                  Icons.person_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Profil public'),
                              ),
                              if (!isSelf)
                                FilledButton.tonalIcon(
                                  onPressed: () => isSusp
                                      ? confirmReactivateUser(
                                          context,
                                          ref,
                                          uid: u.uid,
                                          label: u.fullName,
                                        )
                                      : showSuspendUserDialog(
                                          context,
                                          ref,
                                          uid: u.uid,
                                          label: u.fullName,
                                        ),
                                  icon: Icon(
                                    isSusp
                                        ? Icons.check_circle_outline_rounded
                                        : Icons.gpp_bad_outlined,
                                    size: 18,
                                    color: isSusp
                                        ? AppColors.success
                                        : AppColors.danger,
                                  ),
                                  label: Text(
                                    isSusp ? 'Réactiver' : 'Suspendre',
                                    style: TextStyle(
                                      color: isSusp
                                          ? AppColors.success
                                          : AppColors.danger,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RidesTab extends ConsumerStatefulWidget {
  const _RidesTab();

  @override
  ConsumerState<_RidesTab> createState() => _RidesTabState();
}

class _RidesTabState extends ConsumerState<_RidesTab> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
  RideDisplayStatus? _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ridesAsync = ref.watch(allRidesAdminProvider);
    return ridesAsync.when(
      loading: () => const RideListSkeleton(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(allRidesAdminProvider),
      ),
      data: (rides) {
        if (rides.isEmpty) {
          return const EmptyView(
            icon: Icons.directions_car_outlined,
            title: 'Aucun trajet publié',
            message: 'Les trajets créés par les conducteurs apparaîtront ici.',
          );
        }

        final q = _query.trim().toLowerCase();
        final filtered = rides.where((r) {
          if (_status != null && r.displayStatus() != _status) return false;
          if (q.isEmpty) return true;
          return r.fromCity.toLowerCase().contains(q) ||
              r.toCity.toLowerCase().contains(q) ||
              r.driverName.toLowerCase().contains(q) ||
              r.id.toLowerCase().contains(q);
        }).toList();

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              sliver: SliverToBoxAdapter(
                child: Column(
                  children: [
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Filtrer par ville ou conducteur…',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text('Tous (${rides.length})'),
                            selected: _status == null,
                            onSelected: (_) => setState(() => _status = null),
                          ),
                          const SizedBox(width: 8),
                          for (final s in RideDisplayStatus.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(switch (s) {
                                  RideDisplayStatus.open => 'Ouverts',
                                  RideDisplayStatus.full => 'Complets',
                                  RideDisplayStatus.cancelled => 'Annulés',
                                  RideDisplayStatus.past => 'Passés',
                                }),
                                selected: _status == s,
                                onSelected: (_) =>
                                    setState(() => _status = s),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: Icons.directions_car_outlined,
                  title: 'Aucun trajet correspondant',
                  message: 'Ajustez les filtres pour afficher les trajets.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final r = filtered[i];
                    return RideCard(
                      ride: r,
                      showStatus: true,
                      onTap: () => context.push(Routes.ride(r.id)),
                      footer: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  context.push(Routes.driverProfile(r.driverId)),
                              icon: const Icon(
                                Icons.person_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('Conducteur'),
                            ),
                          ),
                          if (r.status != RideStatus.cancelled) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => confirmCancelRideAsAdmin(
                                  context,
                                  ref,
                                  ride: r,
                                ),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                                label: const Text(
                                  'Annuler',
                                  style: TextStyle(color: AppColors.danger),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
