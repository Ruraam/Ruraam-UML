# Mandat ChatGPT — P1 Ruraam-UML : ajouter le workflow CI et fusionner

Date : 2026-12-28
Décision de Rom : GO, « On va le faire ok » (2026-12-28).
Contexte : lot P1 de l'étude des patchs UML de Podroid (assertion d'options
Kconfig critiques), implémenté par Muse sur la branche
`feat/p1-critical-options` de Ruraam/Ruraam-UML, commits `9768e46` et
`b498c33`, depuis `main@289f276`. L'intégration GitHub de Muse ne peut pas
écrire sous `.github/workflows/` (403 vérifié), d'où ce mandat : ChatGPT
ajoute le workflow, prouve la CI verte, puis fusionne.

## Message prêt à coller à ChatGPT

```text
ChatGPT, lot unique et borné : terminer le lot P1 de Ruraam-UML
(assertion d'options Kconfig critiques, issu de l'étude des patchs UML
de Podroid du 2026-12-28).

État vérifié par Muse sur GitHub :
- Dépôt Ruraam/Ruraam-UML, main à 289f276 (charte seulement).
- Branche feat/p1-critical-options à b498c33, deux commits :
  9768e46 (liste K5, checker, tests, doc) et b498c33 (workflow consigné
  dans la doc). Aucune fusion faite.
- Contenu : configs/critical-options/k5.txt (47 affectations critiques
  K5, provenance fragment APKarchy config/K5.config + CONFIG_HZ=100),
  scripts/check-critical-options.sh (POSIX sh, exit 0/1/2, nomme les
  options manquantes), tests/test-check-critical-options.sh (11 cas,
  verts en local chez Muse), docs/critical-options.md.
- Blocage Muse : son intégration GitHub reçoit un 403 en écrivant sous
  .github/workflows/. Le workflow voulu est consigné verbatim dans
  docs/critical-options.md, section « CI workflow to add ».

Ta tâche, dans cet ordre :
1. Vérifie l'état réel de la branche et de main avant tout. Si les
   têtes diffèrent de b498c33 / 289f276, arrête-toi et rapporte.
2. Relis les quatre fichiers. Si tu trouves un défaut réel (script,
   liste, tests), rapporte-le sans corriger en douce : la correction
   fera l'objet d'un GO distinct.
3. Ajoute .github/workflows/critical-options.yml exactement comme
   consigné dans docs/critical-options.md, sur la branche
   feat/p1-critical-options. Aucun autre fichier modifié.
4. Pousse la branche, attends la CI du workflow critical-options, et
   rapporte le run exact (numéro, conclusion). Si la CI est rouge,
   arrête-toi : pas de fusion, rapporte l'échec tel quel.
5. Si et seulement si la CI est verte : fusionne
   feat/p1-critical-options dans main, sans rebase qui réécrirait les
   commits Muse, puis vérifie main par relecture (les cinq fichiers
   présents, workflow inclus).
6. Rapport final : hash du commit workflow, numéro et conclusion du
   run CI, hash de main après fusion, confirmation que rien d'autre
   n'a été touché.

Interdits :
- Ne pas modifier la liste k5.txt, le checker, les tests ni le doc.
- Ne pas toucher APKarchy, DebAI-Launcher, ni aucun rootfs. Le rootfs
  APKarchy existant de 19 793 969 152 octets ne doit jamais être
  remplacé ni retéléchargé ; ce lot ne le concerne pas, ne t'en
  approche pas.
- Aucun autre lot (P2 memfd, P3 hostfs-confine, P4 arrêt) : ils
  attendent des GO distincts de Rom.
- Aucune release, aucun tag, aucune PR sauf si la fusion directe est
  impossible, auquel cas rapporte avant d'ouvrir quoi que ce soit.
```

## Ce que ce mandat embarque comme décisions

- Fusion sur `main` autorisée par Rom le 2026-12-28, conditionnée à la CI
  verte du workflow ajouté. Si la CI est rouge, pas de fusion.
- Le contenu P1 (liste, checker, tests) est figé : ChatGPT relit et
  rapporte, il ne corrige pas dans ce lot.
- P2/P3/P4 restent hors périmètre, GO distincts requis.
