# Clarification P2-C0 — tête de branche vérifiée par Muse

Date : 2026-12-28
Contexte : ChatGPT a arrêté le lot C0 avant modification, son connecteur
GitHub ne fournissant pas la lecture de `refs/heads/feat/p2-memfd-ci`
avec son SHA courant. Conduite correcte : l'existence du commit ne
prouve pas la tête de branche.

Vérification Muse par `git ls-remote` le 2026-12-28 :

```text
7e6a25ea5d2878a24f463b603711cd0c65e16e9b	refs/heads/feat/p2-memfd-ci
defb3a4d5f1ebd8fd6bad19a303c73f4336d2bff	refs/heads/fix/apk-rootfs-patch-button
```

## Message prêt à coller à ChatGPT

```text
ChatGPT, clarification P2-C0 : tête de branche vérifiée.

Ton arrêt était correct. Muse a vérifié par git ls-remote le
2026-12-28 :
7e6a25ea5d2878a24f463b603711cd0c65e16e9b  refs/heads/feat/p2-memfd-ci
defb3a4d5f1ebd8fd6bad19a303c73f4336d2bff  refs/heads/fix/apk-rootfs-patch-button

La tête est exactement celle du mandat. Poursuis le lot C0 tel que
mandaté, avec ce garde-fou supplémentaire adapté à ton connecteur :
ton premier commit C0 doit avoir 7e6a25e comme parent direct, et tout
push non fast-forward ou rejeté vaut arrêt et rapport, sans force.
Si ton connecteur te permet de vérifier le parent avant push, fais-le
et rapporte-le ; sinon, le rejet éventuel du push est la preuve.

Reste du mandat inchangé : plomberie physmem_tempfile, tests, CI,
noyau figé libuml-k5.so 270f975e, même signature, rootfs intact,
aucune installation, aucune mesure, aucune fusion.
```
