import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common.dart';

class _FaqItem {
  const _FaqItem(this.question, this.answer, this.category);

  final String question;
  final String answer;
  final String category;
}

const List<_FaqItem> _kFaqItems = [
  _FaqItem(
    'Comment fonctionne le code de départ à 6 caractères ?',
    'Une fois votre demande acceptée par le conducteur, un code unique à '
        '6 caractères est généré. Au point de rencontre, communiquez ce code '
        'au conducteur qui le saisit pour valider votre départ. Le code expire '
        '2 heures après l’heure prévue et bloque après 5 essais erronés.',
    'Sécurité',
  ),
  _FaqItem(
    'Quand mon numéro de téléphone est-il visible ?',
    'Votre numéro reste strictement privé sur les recherches et profils '
        'publics. Il n’est échangé entre le conducteur et le passager qu’une '
        'fois la réservation acceptée.',
    'Confidentialité',
  ),
  _FaqItem(
    'Comment régler la participation aux frais ?',
    'Le montant est affiché en dinars tunisiens (TND) pour 1 place et se '
        'règle directement en espèces au conducteur lors du trajet. Tawsila '
        'ne prélève aucune commission dans l’application.',
    'Paiement',
  ),
  _FaqItem(
    'Puis-je annuler une réservation ou un trajet ?',
    'Oui, tant que le départ n’est pas confirmé et que l’heure de départ '
        'n’est pas dépassée. Pensez à prévenir suffisamment tôt pour libérer '
        'la place aux autres voyageurs.',
    'Réservation',
  ),
  _FaqItem(
    'Que faire en cas d’absence ou de comportement suspect ?',
    'Ouvrez la fiche du trajet ou de la réservation et appuyez sur '
        '« Signaler ». Notre équipe d’administration examine chaque signalement '
        'et documente les mesures prises.',
    'Sécurité',
  ),
];

/// Écran 21 — Centre d'aide : FAQ interactive + numéros d'urgence en Tunisie.
class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _kFaqItems
        : _kFaqItems
              .where(
                (item) =>
                    item.question.toLowerCase().contains(q) ||
                    item.answer.toLowerCase().contains(q) ||
                    item.category.toLowerCase().contains(q),
              )
              .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Centre d’aide')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Rechercher une question (OTP, TND, numéro…)',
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
          const SizedBox(height: 16),
          const SectionTitle('Questions fréquentes'),
          if (filtered.isEmpty)
            const SectionCard(
              child: Text(
                'Aucun article ne correspond à votre recherche. Essayez un '
                'autre mot-clé ou consultez les règles complètes.',
              ),
            )
          else
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < filtered.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      title: Text(
                        filtered[i].question,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                        ),
                      ),
                      subtitle: Text(
                        filtered[i].category,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      children: [
                        Text(
                          filtered[i].answer,
                          style: TextStyle(
                            height: 1.45,
                            color: AppColors.mutedOf(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 16),
          const SectionTitle('Urgences en Tunisie'),
          const SectionCard(
            child: Column(
              children: [
                _EmergencyRow(
                  code: '197',
                  label: 'Police nationale / Sûreté',
                  color: AppColors.primary,
                ),
                Divider(height: 18),
                _EmergencyRow(
                  code: '198',
                  label: 'Protection civile',
                  color: AppColors.accent,
                ),
                Divider(height: 18),
                _EmergencyRow(
                  code: '190',
                  label: 'SAMU / Secours médicaux',
                  color: AppColors.danger,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(
                Icons.shield_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Règles de sécurité & confidentialité'),
              subtitle: const Text('Conditions complètes du service Tawsila'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(Routes.about),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyRow extends StatelessWidget {
  const _EmergencyRow({
    required this.code,
    required this.label,
    required this.color,
  });

  final String code;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            code,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
