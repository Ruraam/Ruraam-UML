# Ruraam-UML

*[English version](README.md)*

Projet indépendant : un noyau Linux User-Mode Linux (UML) ARM64
optimisé pour exécuter Linux sur Android, destiné à l'ensemble des
développeurs. Vrai noyau Linux complet en espace utilisateur, sans
root, sans KVM, sans modification du système hôte.

DebAI Direct et DebAI Launcher sont ses premiers utilisateurs, mais
le noyau ne dépend pas de ces applications pour fonctionner. Tout
besoin spécifique à un consommateur passe par un mécanisme générique
documenté, ou reste dans l'application.

## Objectifs

- Indépendance vis-à-vis des distributions : compatibilité ARM64
  multidistribution, logiciels Linux standards sans recompilation.
- Android sans root, sans KVM, sans modification de l'hôte.
- Portabilité Exynos, Snapdragon, MediaTek et Tensor, étudiée et
  validée progressivement — jamais annoncée avant mesure. Les
  optimisations spécifiques à un SoC restent facultatives ; le
  comportement par défaut est générique et portable.
- Performances par watt, faible mémoire, faible latence d'appels
  système, stockage et réseau optimisés.
- Périphériques VirtIO optionnels et modulaires : le noyau démarre
  et fonctionne sans backend graphique.

## Références et honnêteté des affirmations

Référence matérielle actuelle : Galaxy S24+ (Exynos 2400, Android
16). Référence logicielle : Debian 13 ARM64. Seules configurations
validées à ce jour ; toute autre combinaison est un objectif tant
qu'elle n'a pas été mesurée sur l'appareil. Les documents
distinguent toujours fait mesuré, fait lu dans le code, hypothèse.

## Philosophie

Faire davantage avec les ressources existantes. La meilleure
optimisation reste le calcul qu'on n'a pas besoin d'effectuer :
configuration sobre, options activées seulement si un usage est
démontré, aucune optimisation sans baseline mesurée.

## État

- **K3-4** : noyau de référence (SMP 1/2/4 vCPU, `seccomp=on`
  indispensable au SMP, `PREEMPT_VOLUNTARY`, `HZ=100`), K2 en secours.
- **K5** : noyau expérimental minimal du chantier graphique
  VirtIO/vhost-user (sans DRM/GPU/audio), en validation.
- Dettes documentées : comptabilisation CPU K1ter, répartition
  user/sys biaisée par la livraison des ticks par signal (mesurer
  au temps total et mural).

Premier objectif de ce dépôt : reproduire fidèlement K3-4 et K5
depuis ici, avant toute optimisation.

## Contrat avec les consommateurs

L'interface publique — binaire, paramètres de démarrage, modèle de
périphériques (stockage, réseau, console, hostfs, VirtIO optionnel)
— est documentée et versionnée dans `docs/integration/`. Les
consommateurs épinglent une release exacte par hash, jamais une
référence flottante. Aucun raccourci spécifique à une application
dans le noyau.

## Structure du dépôt

- `configs/` — configurations versionnées et fragments réutilisables
  (`minimal`, `mobile`, `virtio`, `experimental`).
- `patches/` — patches locaux, un par fichier, but et risque en
  en-tête ; candidats amont signalés.
- `scripts/` — compilation reproductible.
- `benchmarks/` — benchmarks et comparaisons automatisées.
- `tests/` — tests de non-régression.
- `docs/` — audits, mesures, protocoles, limitations ;
  `docs/integration/` pour les projets tiers.
- `provenance/` — manifeste par build : base amont épinglée,
  patches appliqués, configuration, hash de l'artefact.
- `ROADMAP.md` — feuille de route, indépendante de DebAI.
- `UPSTREAM.md` — provenance, contributions originales, correctifs
  locaux, politique de synchronisation amont.

L'arbre source complet du noyau n'est pas vendoré ici : la base
amont est épinglée par commit, les écarts vivent dans `patches/`.

## Règles

- Aucune optimisation sans mesure avant/après sur le matériel de
  référence, protocole écrit avant les chiffres. L'énergie est
  rapportée en proxy mesuré (temps CPU, décharge, thermique),
  jamais en watts inventés.
- Chaque release binaire est accompagnée de l'archive complète des
  sources correspondantes, conformément à la GPLv2, ainsi que de la
  configuration, des patches, du manifeste de provenance et des
  limitations connues.

## Licence

Le noyau Linux est sous GPL-2.0 ; patches et configurations de ce
dépôt sont publiés sous la même licence. Scripts et documentation
sous licence MIT sauf mention contraire.
