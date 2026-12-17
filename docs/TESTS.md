# Tests — Tawsila

Ce document distingue **ce qui a réellement été exécuté** de ce qui reste à
exécuter sur le poste de l'équipe (Flutter, émulateur Firestore, téléphone).

## 0. Audit final — résultats réellement exécutés (10/12/2026)

| Vérification | Résultat |
|---|---|
| `flutter analyze` | Aucun problème |
| `flutter test` | **86/86** |
| Tests de règles Firestore sur émulateur | **26/26** (OTP, parcours réservation de bout en bout, cohérence annonce ↔ réservation, acceptation qui consomme une place) |
| `cd functions && npm test` | **26/26** (logique serveur isolée, **non appelée par l'application**) |
| `flutter build apk --debug` | APK construit (normal et variante émulateurs) |
| Lancement Android (émulateur Pixel 6, API récente) | APK debug installé et lancé ; écran « Complétez votre profil » affiché, aucune erreur fatale dans `logcat` |

**Non vérifié sur appareil** : parcours complet à deux comptes (passager +
conducteur) sur un téléphone réel, notifications système et rendu avec texte
agrandi. Voir la section 3 (plan manuel).

**Code de départ — correction d'audit.** L'application Flutter ne déploie pas
et n'appelle pas les Cloud Functions (le forfait Spark ne permet pas de les
déployer). Le code est désormais **généré par le passager** et stocké dans
`bookings/{id}/private/departure`, lisible par le passager seul. Le conducteur
le saisit ; les règles Firestore refusent la confirmation si le code ne
correspond pas au code privé ou s'il a expiré. Le dossier `functions/` reste une
référence de tests, mais ce n'est pas la vérification utilisée par l'app.

**Cohérence des réservations — correction d'audit.** Les règles empêchent
désormais un conducteur de modifier seul le prix, l'itinéraire, l'heure ou le
point de rencontre d'une réservation : ces champs doivent rester identiques au
trajet (`getAfter`), ce qui laisse fonctionner la modification d'annonce (F-09)
qui met à jour le trajet et ses réservations dans la même transaction. Une
acceptation doit aussi décrémenter d'exactement une place le trajet, ce qui
empêche la surréservation par une écriture directe. Vérifié par les tests
d'émulateur.

## 1. Tests exécutés pendant le développement (23/11/2026)

### Logique serveur — `cd functions && npm test` → **26 réussis, 0 échec**

Exécutés sur un stockage transactionnel en mémoire qui reproduit les
contraintes de Cloud Firestore (lectures avant écritures, rejeu des
transactions en conflit).

| Suite | Tests | Exigences |
|---|---|---|
| Publication | trajet valide + `dateKey` ; refus date passée / villes identiques / 0 place / montant négatif / point de rencontre vide / ville inconnue ; idempotence ; profil obligatoire | F-06, F-07, T-02 |
| Demandes | refus de réserver son propre trajet ; demande en attente sans doublon | F-15, F-19, T-04 |
| Acceptation atomique | **2 acceptations simultanées pour la dernière place → 1 seule réussit** ; **20 passagers / 3 places en parallèle → 3 acceptations, 0 place négative, 3 codes distincts** ; double acceptation de la même demande ; seul le conducteur répond ; refus définitif | F-16, F-18, RG-05, RG-06, T-05 |
| Annulation | **annulation répétée/simultanée → place libérée une seule fois** ; trajet complet → rouvert ; seul le passager annule ; annulation du trajet → demandes annulées, plus de nouvelle demande, idempotente | F-20, RG-14, RG-16, T-06, T-12 |
| Modification | refus pour un autre utilisateur ; itinéraire verrouillé et places ≥ acceptés | F-09, T-07 |
| Coordonnées | masquées avant acceptation, visibles après pour les 2 participants, jamais pour un tiers | F-21, T-08, T-13 |
| Code de départ | **logique serveur historique, non utilisée par l'app** : stocké haché dans la session ; usage unique ; seul le conducteur valide ; blocage après 5 essais ; expiration départ + 2 h ; aucun code avant acceptation. Le flux réel actuel est décrit en section 0 (code généré par le passager, vérifié par les règles Firestore) | F-22, RG-10, T-09 |
| Règles pures | alphabet du code, `dateKey` UTC+1, arrondi au millime | — |

**Contrôle de pertinence (test de mutation)** : en supprimant volontairement la
vérification « plus de place disponible », les deux tests de concurrence
échouent (24/26), puis repassent à 26/26 une fois le code restauré.

Compilation TypeScript stricte (`tsc`, `strict`, `noUnusedLocals`) : **0 erreur**.

### Autres vérifications exécutées

- Génération des 24 images de gouvernorats et du logo (Python/Pillow) : OK,
  24 fichiers distincts vérifiés visuellement.
- Équilibre des parenthèses/accolades et résolution de tous les imports
  relatifs des 63 fichiers Dart : OK (script de contrôle).
- `tools/*.py` : compilation Python OK.

## 2. Non exécutés ici — à lancer sur votre PC

L'environnement de développement utilisé n'avait **pas accès** aux serveurs de
Flutter, de pub.dev ni au téléchargement de l'émulateur Firestore. Les
commandes suivantes **n'ont donc pas été exécutées** ; elles sont prêtes :

```bash
flutter pub get
dart format .
flutter analyze
flutter test                     # test/*.dart : validations, règles de trajet,
                                 # 24 images, changement Sousse → Sfax, widgets
cd firestore-tests && npm install && npm run test:emulator   # règles, multi-comptes
```

Si `flutter analyze` signale un problème, copiez la sortie : il sera corrigé.

## 3. Plan de tests manuels (émulateur + téléphone réel) — T-01 à T-15

Préparer 3 comptes : **C** (conducteur), **P1** et **P2** (passagers), et un
compte **A** promu administrateur (`node scripts/set-admin.js`).

| ID | Étapes | Résultat attendu | Émulateur | Téléphone |
|---|---|---|---|---|
| T-01 | S'inscrire avec un e-mail déjà utilisé | Message « adresse déjà utilisée », aucun doublon | ☐ | ☐ |
| T-02 | Publier avec date passée / villes identiques / 0 place | Publication refusée avec explication | ☐ | ☐ |
| T-03 | Rechercher Tataouine → Bizerte (aucun trajet) | État vide clair + action proposée | ☐ | ☐ |
| T-04 | C ouvre son propre trajet | Bouton « Gérer mon trajet », pas de demande possible | ☐ | ☐ |
| T-05 | Trajet à 1 place ; P1 et P2 demandent ; C accepte les deux rapidement | Une seule acceptée ; l'autre : « Plus aucune place » | ☐ | ☐ |
| T-06 | P1 annule une réservation acceptée, puis réessaie | Place libérée une seule fois (compteur inchangé ensuite) | ☐ | ☐ |
| T-07 | Modifier le trajet d'un autre (lien direct `/rides/<id>/edit`) | « Modification impossible » ; serveur : permission refusée | ☐ | ☐ |
| T-08 | P1 en attente ouvre le détail | Numéro masqué ; visible après acceptation | ☐ | ☐ |
| T-09 | Code : 5 erreurs ; code déjà utilisé ; code après expiration | Refus, « Il reste n essais », blocage, état conservé | ☐ | ☐ |
| T-10 | P1 signale C ; A ouvre la console | Signalement visible par A seulement | ☐ | ☐ |
| T-11 | Avis sans réservation acceptée passée | Avis refusé / bouton absent | ☐ | ☐ |
| T-12 | C annule un trajet avec demandes | Trajet « Annulé » ; demandes « Annulée — trajet annulé » | ☐ | ☐ |
| T-13 | Lire `users/<autre>` (règles, `firestore-tests`) | Accès refusé | ☐ | ☐ |
| T-14 | Mode avion pendant « Demander une place » / « Accepter » | Message réseau, aucune fausse confirmation ; nouvelle tentative sans doublon | ☐ | ☐ |
| T-15 | Scénario complet de démonstration (annexe E) | Aucun défaut bloquant | ☐ | ☐ |

Images : sur l'accueil, choisir successivement les 24 gouvernorats en départ
puis en arrivée et vérifier que l'image change immédiatement (Tunis → Sousse,
puis Sousse → Sfax).
