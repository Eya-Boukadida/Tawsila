import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/async_value_x.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../profile/data/profile_repository.dart';
import '../data/review_repository.dart';

/// Écran 15 — Avis et évaluations après un trajet admissible (F-25, RG-13).
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({
    super.key,
    required this.rideId,
    required this.targetUserId,
    required this.targetName,
  });

  final String rideId;
  final String targetUserId;
  final String targetName;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  final _comment = TextEditingController();
  final Set<String> _selectedTags = <String>{};
  int _rating = 0;
  bool _loading = false;
  String? _error;

  static const _labels = [
    '',
    'Décevant',
    'Moyen',
    'Bien',
    'Très bien',
    'Excellent',
  ];

  static const _quickTags = [
    'Ponctuel',
    'Conduite sûre',
    'Voiture propre',
    'Sympathique',
    'Bonne communication',
  ];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  String _composedComment() {
    final free = _comment.text.trim();
    if (_selectedTags.isEmpty) return free;
    final tagPrefix = _selectedTags.join(' · ');
    return free.isEmpty ? tagPrefix : '$tagPrefix — $free';
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      setState(() => _error = 'Choisissez une note de 1 à 5 étoiles.');
      return;
    }
    final me = ref.read(currentProfileProvider).dataOrNull;
    if (me == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(reviewRepositoryProvider)
          .create(
            rideId: widget.rideId,
            authorId: me.uid,
            authorName: me.publicName,
            targetUserId: widget.targetUserId,
            rating: _rating,
            comment: _composedComment(),
          );
      if (!mounted) return;
      AppFeedback.success(context, 'Merci pour votre avis !');
      context.pop();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.rideId.isEmpty || widget.targetUserId.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: const EmptyView(
          icon: Icons.error_outline_rounded,
          title: 'Avis impossible',
          message: 'Trajet ou membre introuvable.',
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Laisser un avis')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          SectionCard(
            child: Column(
              children: [
                InitialsAvatar(name: widget.targetName, size: 76),
                const SizedBox(height: 12),
                Text(
                  'Comment s’est passé votre trajet avec ${widget.targetName} ?',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        iconSize: 42,
                        tooltip: '$i étoile${i > 1 ? 's' : ''}',
                        onPressed: () => setState(() {
                          _rating = i;
                          _error = null;
                        }),
                        icon: Icon(
                          i <= _rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: AppColors.warning,
                        ),
                      ),
                  ],
                ),
                if (_rating > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryTintOf(context),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _labels[_rating],
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Points forts (facultatif)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in _quickTags)
                FilterChip(
                  label: Text(tag),
                  selected: _selectedTags.contains(tag),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _selectedTags.add(tag);
                    } else {
                      _selectedTags.remove(tag);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _comment,
            minLines: 3,
            maxLines: 6,
            maxLength: 420,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Commentaire (facultatif)',
              alignLabelWithHint: true,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            InlineMessage(message: _error!),
          ],
          const SizedBox(height: 8),
          const InlineMessage(
            type: InlineMessageType.info,
            message:
                'Un seul avis par trajet. Il sera visible publiquement sur le '
                'profil du membre et ne pourra pas être modifié.',
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Publier l’avis',
            loading: _loading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
