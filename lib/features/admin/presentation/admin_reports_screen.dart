import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../auth/data/auth_repository.dart';
import '../../reports/data/report_repository.dart';
import '../../reports/domain/report.dart';
import '../../rides/domain/ride.dart';
import '../data/admin_repository.dart';
import 'widgets/admin_moderation_dialogs.dart';

/// Écran autonome de gestion des signalements (`/admin/reports`).
class AdminReportsScreen extends ConsumerWidget {
  const AdminReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Signalements'),
        actions: [
          IconButton(
            tooltip: 'Journal d’audit',
            onPressed: () => context.push(Routes.adminAudit),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
        ],
      ),
      body: isAdmin.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e),
        data: (ok) => ok
            ? const AdminReportsBody()
            : const EmptyView(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Accès réservé',
                message: 'Cette page est réservée aux administrateurs.',
              ),
      ),
    );
  }
}

/// Corps réutilisable des signalements (KPIs, filtres, documentation et
/// action directe de modération sur le compte / trajet ciblé).
class AdminReportsBody extends ConsumerStatefulWidget {
  const AdminReportsBody({super.key});

  @override
  ConsumerState<AdminReportsBody> createState() => _AdminReportsBodyState();
}

class _AdminReportsBodyState extends ConsumerState<AdminReportsBody> {
  ReportStatus? _statusFilter;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(allReportsProvider);
    final rides =
        ref.watch(allRidesAdminProvider).dataOrNull ?? const <Ride>[];
    final suspensions =
        ref.watch(allSuspensionsProvider).dataOrNull ??
        const <String, UserSuspension>{};

    return reports.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(allReportsProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyView(
            icon: Icons.inbox_rounded,
            title: 'Aucun signalement',
            message: 'Les nouveaux signalements apparaîtront ici.',
          );
        }
        final openCount = list.where((r) => r.status == ReportStatus.open).length;
        final reviewingCount = list
            .where((r) => r.status == ReportStatus.reviewing)
            .length;
        final closedCount = list
            .where((r) => r.status == ReportStatus.closed)
            .length;

        final q = _query.trim().toLowerCase();
        final filtered = list.where((r) {
          if (_statusFilter != null && r.status != _statusFilter) return false;
          if (q.isEmpty) return true;
          return r.targetLabel.toLowerCase().contains(q) ||
              r.targetId.toLowerCase().contains(q) ||
              r.categoryLabel.toLowerCase().contains(q) ||
              r.description.toLowerCase().contains(q);
        }).toList();

        final countsByUser = countReportsByUser(list, rides);
        final rideById = <String, Ride>{for (final r in rides) r.id: r};

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _KpiCard(
                          label: 'Nouveaux',
                          count: openCount,
                          color: AppColors.danger,
                          selected: _statusFilter == ReportStatus.open,
                          onTap: () => setState(
                            () => _statusFilter =
                                _statusFilter == ReportStatus.open
                                ? null
                                : ReportStatus.open,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _KpiCard(
                          label: 'En examen',
                          count: reviewingCount,
                          color: AppColors.warning,
                          selected: _statusFilter == ReportStatus.reviewing,
                          onTap: () => setState(
                            () => _statusFilter =
                                _statusFilter == ReportStatus.reviewing
                                ? null
                                : ReportStatus.reviewing,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _KpiCard(
                          label: 'Clôturés',
                          count: closedCount,
                          color: AppColors.success,
                          selected: _statusFilter == ReportStatus.closed,
                          onTap: () => setState(
                            () => _statusFilter =
                                _statusFilter == ReportStatus.closed
                                ? null
                                : ReportStatus.closed,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _search,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'Filtrer par cible, catégorie…',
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
                            label: Text('Tous (${list.length})'),
                            selected: _statusFilter == null,
                            onSelected: (_) =>
                                setState(() => _statusFilter = null),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Nouveaux'),
                            selected: _statusFilter == ReportStatus.open,
                            onSelected: (_) =>
                                setState(() => _statusFilter = ReportStatus.open),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('En examen'),
                            selected: _statusFilter == ReportStatus.reviewing,
                            onSelected: (_) => setState(
                              () => _statusFilter = ReportStatus.reviewing,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Clôturés'),
                            selected: _statusFilter == ReportStatus.closed,
                            onSelected: (_) => setState(
                              () => _statusFilter = ReportStatus.closed,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            if (filtered.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  icon: Icons.filter_list_off_rounded,
                  title: 'Aucun signalement correspondant',
                  message:
                      'Modifiez les filtres pour afficher les autres dossiers.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final r = filtered[i];
                    final linkedRide = r.targetType == ReportTargetType.ride
                        ? rideById[r.targetId]
                        : null;
                    final targetUserId = r.targetType == ReportTargetType.user
                        ? r.targetId
                        : (linkedRide?.driverId ?? '');
                    final totalReports = targetUserId.isEmpty
                        ? 0
                        : (countsByUser[targetUserId] ?? 0);
                    final isSuspended =
                        suspensions[targetUserId]?.suspended == true;

                    return _ReportTile(
                      report: r,
                      linkedRide: linkedRide,
                      targetUserId: targetUserId,
                      totalUserReports: totalReports,
                      targetSuspended: isSuspended,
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

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected
            ? color.withValues(alpha: 0.14)
            : AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? color : AppColors.borderOf(context),
              ),
            ),
            child: Column(
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

StatusChip _statusChip(ReportStatus s) => switch (s) {
  ReportStatus.open => const StatusChip(
    label: 'Nouveau',
    color: AppColors.danger,
    background: AppColors.dangerLight,
  ),
  ReportStatus.reviewing => const StatusChip(
    label: 'En examen',
    color: AppColors.warning,
    background: AppColors.warningLight,
  ),
  ReportStatus.closed => const StatusChip(
    label: 'Clôturé',
    color: AppColors.success,
    background: AppColors.successLight,
  ),
};

class _ReportTile extends ConsumerWidget {
  const _ReportTile({
    required this.report,
    required this.linkedRide,
    required this.targetUserId,
    required this.totalUserReports,
    required this.targetSuspended,
  });

  final Report report;
  final Ride? linkedRide;
  final String targetUserId;
  final int totalUserReports;
  final bool targetSuspended;

  Future<void> _review(BuildContext context, WidgetRef ref) async {
    final note = TextEditingController(text: report.adminNote ?? '');
    var status = report.status == ReportStatus.open
        ? ReportStatus.reviewing
        : report.status;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Documenter le signalement',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in ReportStatus.values)
                    ChoiceChip(
                      label: Text(switch (s) {
                        ReportStatus.open => 'Nouveau',
                        ReportStatus.reviewing => 'En examen',
                        ReportStatus.closed => 'Clôturé',
                      }),
                      selected: status == s,
                      onSelected: (_) => setSheet(() => status = s),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Mesures prises / décision',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true) {
      try {
        await ref
            .read(reportRepositoryProvider)
            .review(report.id, status, note.text);
        if (context.mounted) {
          AppFeedback.success(context, 'Signalement mis à jour.');
        }
      } catch (e) {
        if (context.mounted) AppFeedback.error(context, e);
      }
    }
    note.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = report;
    final myUid = ref.watch(currentUidProvider);
    final canModerateUser =
        targetUserId.isNotEmpty && targetUserId != myUid;
    final userDisplayLabel = r.targetType == ReportTargetType.user
        ? (r.targetLabel.isEmpty ? targetUserId : r.targetLabel)
        : (linkedRide?.driverName ?? targetUserId);

    return SectionCard(
      onTap: () => _review(context, ref),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                r.targetType == ReportTargetType.ride
                    ? Icons.directions_car_rounded
                    : Icons.person_rounded,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  r.targetLabel.isEmpty ? r.targetId : r.targetLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              _statusChip(r.status),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                r.categoryLabel,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (totalUserReports >= 2)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$totalUserReports signalements sur ce compte',
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (targetSuspended)
                const StatusChip(
                  label: 'Compte suspendu',
                  color: AppColors.danger,
                  background: AppColors.dangerLight,
                  icon: Icons.block_rounded,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(r.description),
          const SizedBox(height: 6),
          Text(
            [
              if (r.createdAt != null) 'Reçu le ${Fmt.dateTime(r.createdAt!)}',
              'cible : ${r.targetType.name}/${r.targetId}',
            ].join(' · '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if ((r.adminNote ?? '').isNotEmpty) ...[
            const Divider(height: 18),
            Text(
              'Note admin : ${r.adminNote}',
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _review(context, ref),
                icon: const Icon(Icons.edit_note_rounded, size: 18),
                label: const Text('Documenter'),
              ),
              if (linkedRide != null &&
                  linkedRide!.status != RideStatus.cancelled)
                OutlinedButton.icon(
                  onPressed: () =>
                      confirmCancelRideAsAdmin(context, ref, ride: linkedRide!),
                  icon: const Icon(
                    Icons.cancel_outlined,
                    size: 18,
                    color: AppColors.warning,
                  ),
                  label: const Text('Annuler trajet'),
                ),
              if (canModerateUser)
                OutlinedButton.icon(
                  onPressed: () => targetSuspended
                      ? confirmReactivateUser(
                          context,
                          ref,
                          uid: targetUserId,
                          label: userDisplayLabel,
                        )
                      : showSuspendUserDialog(
                          context,
                          ref,
                          uid: targetUserId,
                          label: userDisplayLabel,
                        ),
                  icon: Icon(
                    targetSuspended
                        ? Icons.check_circle_outline_rounded
                        : Icons.gpp_bad_outlined,
                    size: 18,
                    color: targetSuspended
                        ? AppColors.success
                        : AppColors.danger,
                  ),
                  label: Text(
                    targetSuspended ? 'Réactiver compte' : 'Suspendre compte',
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
