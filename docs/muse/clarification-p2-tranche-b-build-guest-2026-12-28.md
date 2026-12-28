# Clarification P2 tranche B — build-guest sauté, rootfs épinglé réutilisé

Date : 2026-12-28
Contexte : ChatGPT a exécuté la phase 0 (corrections doc, branche
`feat/p2-memfd-physmem@d4ff4e8`, patch blob `66046ee` inchangé, vérifié
par Muse), puis s'est arrêté avant l'intégration APKarchy : le mandat
consolidé exigeait à l'étape 5 que `build-guest` s'exécute, or ce job
reconstruit l'image rootfs et publie une nouvelle release, ce que
l'interdit rootfs prohibe. Contradiction réelle du mandat de Muse,
vérifiée dans le workflow `defb3a4` : `build-guest` est sauté pour
`fix/apk-rootfs-patch-button` et `feat/g2-p4-test-instrumentation`, et
`build-uml-apk` accepte ces branches sans succès de `build-guest`.

## Message prêt à coller à ChatGPT

```text
ChatGPT, clarification du mandat P2 tranche B, arbitrage confirmé.

Tu as raison, et la contradiction est dans le mandat de Muse : l'étape 5
exigeait l'exécution de build-guest, or ce job reconstruit l'image
rootfs et publie une nouvelle release. L'interdit rootfs prime,
absolument. Phase 0 acceptée : branche feat/p2-memfd-physmem à d4ff4e8,
patch blob 66046ee inchangé, vérifié par Muse.

Clarification qui remplace l'étape 5 sur ce point :
- Pour feat/p2-memfd-ci, build-guest doit être SAUTÉ, exactement comme
  pour fix/apk-rootfs-patch-button : ajouter la branche à l'exemption
  du job build-guest et à la condition d'acceptation de build-uml-apk.
- Le workflow réutilise exactement la release rootfs épinglée de
  defb3a4, même tag, même SHA-256, sans rebuild, sans nouvelle release,
  sans téléchargement ni remplacement du rootfs existant de
  19 793 969 152 octets.
- Assertion dans ton rapport : tag et SHA-256 rootfs identiques à
  defb3a4, job build-guest skipped dans le run, aucune release créée.
- Le reste du mandat consolidé est inchangé : branche isolée depuis
  defb3a4, patch copié blob 66046ee, listes blanches K5, cache r5 vers
  r6 avec patch au hashFiles, git apply --check + apply, assertions
  mem.c et chaîne dans libuml-k5.so strippé, même signature vérifiée par
  empreinte, noyau seul, stack graphique intouchée, versionCode
  documentés, aucune fusion, aucune installation, aucune mesure.
- Si un autre point du mandat contredit un interdit, même conduite :
  arrêt et rapport, l'interdit prime sur l'étape.

Poursuis la phase 1 avec cette clarification.
```
