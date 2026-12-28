# Mandat ChatGPT — P1 Ruraam-UML : reprise après correction du checker

Date : 2026-12-28
Décision de Rom : GO correction du checker par Muse, puis reprise ChatGPT
(2026-12-28).
Contexte : ChatGPT a relu le lot P1, confirmé les têtes
(`main@289f276`, `feat/p1-critical-options@b498c33`), détecté un défaut de
portabilité dans le checker (`grep -Fxq --` : séparateur `--` non garanti
par POSIX grep, alors que le script se revendique POSIX), et suspendu le
lot sans rien modifier, conformément au mandat initial
(`mandat-chatgpt-p1-workflow-fusion-2026-12-28.md`). Muse a corrigé :
retrait du `--`, inutile puisque les lignes acceptées commencent toujours
par `CONFIG_`, commentaire explicatif, 11 tests verts en local, commit
`29de096` sur `feat/p1-critical-options`.

## Message prêt à coller à ChatGPT

```text
ChatGPT, reprise du lot P1 Ruraam-UML après arbitrage de Rom.

Ton audit était juste : le séparateur -- de grep n'est pas garanti par
POSIX, et le checker se revendique POSIX. Rom a donné le GO correction
par Muse. C'est fait :
- Branche feat/p1-critical-options maintenant à 29de096 (commit
  "fix(scripts): drop non-POSIX grep -- separator from
  critical-options checker"), au-dessus de b498c33.
- Correction unique : grep -Fxq "$line" "$config", avec commentaire.
  Le -- était inutile, les lignes acceptées commencent toujours par
  CONFIG_, jamais par un tiret.
- Les 11 tests passent en local chez Muse. main toujours à 289f276,
  rien d'autre touché, aucun workflow encore créé, aucune CI, aucune
  fusion.

Reprends le mandat initial à partir de l'étape workflow :
1. Vérifie les têtes réelles : main 289f276,
   feat/p1-critical-options 29de096. Si elles diffèrent, arrête-toi
   et rapporte.
2. Relis le diff de 29de096 et confirme que la réserve POSIX est
   levée. Si tu trouves un autre défaut réel, rapporte sans corriger
   en douce, comme avant.
3. Ajoute .github/workflows/critical-options.yml exactement comme
   consigné dans docs/critical-options.md, section « CI workflow to
   add », sur la branche feat/p1-critical-options. Aucun autre
   fichier modifié.
4. Pousse, attends la CI du workflow critical-options, rapporte le
   run exact (numéro, conclusion). CI rouge = pas de fusion, rapport
   tel quel.
5. CI verte seulement : fusionne feat/p1-critical-options dans main
   sans rebase qui réécrirait les commits existants, puis vérifie
   main par relecture (cinq fichiers présents, workflow inclus).
6. Rapport final : hash du commit workflow, numéro et conclusion du
   run CI, hash de main après fusion, confirmation que rien d'autre
   n'a été touché.

Interdits inchangés : ne pas modifier liste, checker, tests ni doc ;
ne pas toucher APKarchy, DebAI-Launcher ni aucun rootfs (le rootfs
APKarchy de 19 793 969 152 octets ne doit jamais être remplacé ni
retéléchargé) ; aucun lot P2/P3/P4 sans GO distinct de Rom ; aucune
release ni tag ; PR seulement si la fusion directe est impossible,
et rapport avant dans ce cas.
```

## Décisions embarquées

- Correction du checker autorisée et faite par Muse sur GO de Rom.
- Fusion sur `main` toujours conditionnée à la CI verte.
- P2/P3/P4 toujours hors périmètre.
