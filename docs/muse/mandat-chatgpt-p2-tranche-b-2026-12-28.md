# Mandat ChatGPT — P2 tranche B : corrections doc P2-A puis intégration CI

Date : 2026-12-28
Décision de Rom : préparer le mandat tranche B, corrections doc P2-A avant
de l'exécuter (2026-12-28).
Contexte : P2-A livrée sur `feat/p2-memfd-physmem@8e1c467` (Ruraam-UML),
relue par Muse, aucun bloquant statique. Réserves doc mineures à corriger
d'abord. Tranche B : intégration CI chez le consommateur K5 APKarchy,
branche isolée, compilation noyau et APK par CI, aucune installation
appareil, aucune fusion. Tranche C mesure A/B sur GO distinct ultérieur.

Faits vérifiés par Muse dans APKarchy `fix/apk-rootfs-patch-button@defb3a4` :

- Workflow `.github/workflows/android-uml-bootstrap.yml`, déclenchement et
  étapes K5 conditionnés à une liste blanche de branches ; une nouvelle
  branche doit y être ajoutée partout où c'est nécessaire, sinon la CI ne
  construit pas le noyau.
- Cache K5 : clé `apkarchy-k5-r5-...` avec `hashFiles(...)` énumérant les
  patchs locaux ; un patch ajouté hors de cette liste réutiliserait un
  noyau en cache sans memfd, CI verte mensongère.
- Application des patchs locaux dans l'étape Build K5, par
  `git apply --check` puis `git apply`, modèle `defer-sigio-irq-free.patch`.
- Assertion des options critiques déjà présente après `olddefconfig`.
- Environnement du processus UML construit dans `UmlKernelCommand.java` :
  `environment().clear()` puis PATH/TMPDIR/HOME seulement ;
  `UML_PHYSMEM_FILE` n'est pas transmis aujourd'hui.

## Message prêt à coller à ChatGPT

```text
ChatGPT, lot P2 tranche B : corrections doc P2-A d'abord, puis
intégration CI du patch memfd chez APKarchy. Branche isolée, aucune
fusion, aucune installation appareil, aucune mesure. La tranche C
mesure A/B attendra un GO distinct de Rom.

Contexte vérifié par Muse :
- Ruraam-UML : main 710f368, branche feat/p2-memfd-physmem à 8e1c467,
  patch patches/uml/memfd-physmem.patch blob
  66046eebc490c4ea2c7a3b556682aaa84539547e, doc docs/memfd-physmem.md.
  Relecture Muse : aucun bloquant statique, réserves doc mineures
  ci-dessous.
- APKarchy : branche fix/apk-rootfs-patch-button à defb3a4, lot 2
  intégré, CI #285 verte. Workflow android-uml-bootstrap.yml : étapes
  K5 conditionnées à une liste blanche de branches, cache K5 clé
  apkarchy-k5-r5 avec hashFiles énumérant les patchs locaux,
  application des patchs par git apply --check + git apply dans
  l'étape Build K5, assertion d'options critiques après olddefconfig.
- UmlKernelCommand.java vide l'environnement du processus UML puis ne
  pose que PATH/TMPDIR/HOME : UML_PHYSMEM_FILE n'est pas transmis.

Phase 0, corrections doc P2-A, avant toute intégration :
1. Sur feat/p2-memfd-physmem de Ruraam-UML, corrige docs/memfd-physmem.md
   uniquement, aucun octet du patch :
   - la justification de check_tmpexec sur tempfile : retirer
     l'affirmation « memfd de données non exécutable », inexacte
     puisque la physmem est mappée exécutable ; la vraie raison est
     que le test vérifie le chemin tempfile dont dépendent le repli
     du stub et le chemin historique.
   - l'ordre des tranches dans les critères Go/No-Go : B intégration
     CI précède C mesure ; les critères chiffrés conditionnent
     l'adoption après mesure, pas l'exécution de B.
2. Pousse, rapporte le nouveau hash de branche. Le blob du patch doit
   rester 66046ee ; si ce n'est pas le cas, arrête-toi.

Phase 1, intégration CI APKarchy :
3. Vérifie fix/apk-rootfs-patch-button à defb3a4. Si la tête diffère,
   arrête-toi et rapporte. Crée feat/p2-memfd-ci depuis defb3a4.
4. Copie le patch à l'identique dans patches/uml/memfd-physmem.patch
   d'APKarchy, blob identique à 66046ee, provenance conservée.
5. Workflow android-uml-bootstrap.yml, modifications minimales :
   - ajouter feat/p2-memfd-ci au déclenchement et à toutes les listes
     blanches nécessaires pour que build-guest, cache, checkout noyau,
     build K5 et APK s'exécutent réellement sur cette branche ;
   - inclure patches/uml/memfd-physmem.patch dans le hashFiles de la
     clé de cache K5 et incrémenter le préfixe de cache r5 en r6,
     pour interdire toute réutilisation d'un noyau sans memfd ;
   - dans l'étape Build K5, appliquer le patch par git apply --check
     puis git apply, à côté de defer-sigio-irq-free.patch, avec
     assertions grep sur arch/um/os-Linux/mem.c (memfd_create,
     UML_PHYSMEM_FILE, journalisation du backing) ;
   - après strip, assertion que la chaîne « UML memory backing:
     memfd » est présente dans libuml-k5.so, preuve que le binaire
     livré contient le patch et ne vient pas d'un cache périmé.
6. Ne touche pas au code applicatif dans cette tranche : pas de
   plomberie UML_PHYSMEM_FILE, pas d'UI, pas de préférence. Le défaut
   du patch, memfd tenté avec repli automatique, est le comportement
   compilé ; le contrôle A/B sera préparé en tranche C.
7. Pousse feat/p2-memfd-ci, attends la CI complète, rapporte : run
   exact numéro et conclusion, preuve que l'étape Build K5 s'est
   exécutée sans cache-hit, assertions options critiques vertes,
   SHA-256 de libuml-k5.so, libumlstub-k5.so et de l'APK produit,
   diff complet résumé. CI rouge : pas de correction en douce au-delà
   d'un défaut de plomberie workflow évident et documenté ; tout
   défaut du patch lui-même se rapporte, correction sur GO distinct.
8. Aucune fusion dans fix/apk-rootfs-patch-button ni main, aucun tag,
   aucune release, aucune PR sans rapport préalable.

Interdits :
- Rootfs APKarchy existant de 19 793 969 152 octets : ne jamais le
  remplacer ni le retélécharger ; cette tranche ne l'approche pas,
  aucun test appareil, aucune installation d'APK.
- Ne pas modifier la config K5, la liste critique, le pin DebAI
  a5b0c0a, l'arbre noyau épinglé 32e5e10b8, ni le comportement
  agent/transport du lot 2.
- Aucun lot P3/P4, aucune mesure, aucun gain annoncé : la compilation
  verte prouve que ça compile, pas que ça marche sur appareil.
```

## Décisions embarquées dans ce mandat

À signaler à Rom : coller ce message tel quel vaut validation.

- Corrections doc P2-A par ChatGPT en phase 0, patch figé au blob `66046ee`.
- Branche APKarchy `feat/p2-memfd-ci` depuis `defb3a4`, patch copié à
  l'identique dans `patches/uml/` du consommateur.
- Cache K5 incrémenté r5→r6 et patch inclus au `hashFiles`, assertion
  chaîne dans le binaire strippé.
- Aucune plomberie `UML_PHYSMEM_FILE` applicative en tranche B ; contrôle
  A/B préparé en tranche C.
- CI rouge sur défaut du patch = rapport et arrêt, pas de correction en
  douce ; seul un défaut de plomberie workflow évident peut être corrigé
  dans le lot, documenté.
