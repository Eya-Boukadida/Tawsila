import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/data/auth_repository.dart';
import '../data/admin_repository.dart';

/// Journal d'audit administrateur (page autonome `/admin/audit`).
class AdminAuditLogsScreen extends ConsumerWidget {
  const AdminAuditLogsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Journal d’audit')),
      body: isAdmin.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e),
        data: (ok) => ok
            ? const AdminAuditLogsBody()
            : const EmptyView(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Accès réservé',
                message: 'Cette page est réservée aux administrateurs.',
              ),
      ),
    );
  }
}

/// Corps réutilisable du journal d'audit (intégré aussi au Dashboard Admin).
class AdminAuditLogsBody extends ConsumerStatefulWidget {
  const AdminAuditLogsBody({super.key});

  @override
  ConsumerState<AdminAuditLogsBody> createState() => _AdminAuditLogsBodyState();
}

class _AdminAuditLogsBodyState extends ConsumerState<AdminAuditLogsBody> {
  String _actionFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(auditLogsProvider);
    return logsAsync.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(
        error: e,
        onRetry: () => ref.invalidate(auditLogsProvider),
      ),
      data: (logs) {
        if (logs.isEmpty) {
          return const EmptyView(
            icon: Icons.receipt_long_outlined,
            title: 'Journal vide',
            message: 'Les événements système apparaîtront ici.',
          );
        }
        final actions = logs.map((e) => e.action).toSet().toList()..sort();
        final filtered = _actionFilter == 'all'
            ? logs
            : logs.where((e) => e.action == _actionFilter).toList();

        return Column(
          children: [
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('Tout (${logs.length})'),
                      selected: _actionFilter == 'all',
                      onSelected: (_) => setState(() => _actionFilter = 'all'),
                    ),
                  ),
                  for (final act in actions)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(act),
                        selected: _actionFilter == act,
                        onSelected: (_) => setState(() => _actionFilter = act),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => AuditLogTile(entry: filtered[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class AuditLogTile extends StatelessWidget {
  const AuditLogTile({super.key, required this.entry});

  final AuditLogEntry entry;

  @override
  Widget build(BuildContext context) {
    final isModeration = entry.action.startsWith('admin.');
    final badgeColor = isModeration ? AppColors.accent : AppColors.primary;
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  entry.action,
                  style: TextStyle(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              const Spacer(),
              if (entry.at != null)
                Text(
                  Fmt.dateTime(entry.at!),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Acteur : ${entry.actorId.isEmpty ? 'système' : entry.actorId}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          if (entry.details.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              entry.details.entries
                  .map((e) => '${e.key}: ${e.value}')
                  .join(' · '),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
