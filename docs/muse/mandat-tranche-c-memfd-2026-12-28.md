# Mandat tranche C — memfd : plomberie A/B, smoke appareil, mesure

Date : 2026-12-28
Décision de Rom : préparer la tranche C mesure A/B (2026-12-28).
Préparation seulement : exécution sur GO distinct de Rom, par étapes.

État vérifié : P2 tranche B close, branche APKarchy `feat/p2-memfd-ci`
à `7e6a25e`, CI #288 verte, APK candidat SHA-256
`060899a8f61b443faf161bed16dfdd690c0aa5f7b82eca07f875b16c3b25fb53`,
même signature `c5bddb73…f1ec18f` et `versionCode 3` que l'APK stable
`defb3a4` SHA-256 `955c091a…`, rootfs épinglé tag
`arch-rootfs-51869548063` SHA-256 `349f4a49…` inchangé, diff limité au
patch noyau et au workflow. Aucune installation faite.

Fait technique : `UmlKernelCommand.java` vide l'environnement du
processus UML puis pose PATH/TMPDIR/HOME seulement ;
`UML_PHYSMEM_FILE` n'est pas transmis. Sans plomberie, seul le mode
memfd par défaut est testable, pas l'A/B même binaire du protocole.

## Découpage proposé, GO distincts

- **C0 plomberie A/B, CI seulement** : contrôle du backing par
  préférence, tests, APK candidat régénéré même signature, aucune
  installation.
- **C1 smoke appareil** : installation candidat par-dessus, un boot
  memfd, arrêt propre, rollback APK stable par-dessus, vérification
  rootfs intact. Aucune mesure de performance.
- **C2 mesure A/B complète** : protocole du doc `docs/memfd-physmem.md`
  de Ruraam-UML, 10 paires alternées après chauffe, critères chiffrés.
  Seulement si C1 est vert et sur GO distinct.

## Message C0 prêt à coller à ChatGPT

```text
ChatGPT, lot P2 tranche C0 : plomberie de contrôle A/B du backing
physmem, CI seulement, aucune installation appareil, aucune mesure.

Contexte vérifié par Muse :
- APKarchy branche feat/p2-memfd-ci à 7e6a25e, CI #288 verte, APK
  candidat 060899a8, même signature c5bddb73 et versionCode 3 que
  l'APK stable defb3a4 955c091a, rootfs épinglé inchangé.
- UmlKernelCommand.java vide l'environnement UML puis pose
  PATH/TMPDIR/HOME ; UML_PHYSMEM_FILE n'est pas transmis. Le patch
  noyau tente memfd sauf si UML_PHYSMEM_FILE est présent et non vide.

Ta tâche, sur feat/p2-memfd-ci, diff applicatif minimal :
1. Vérifie la tête 7e6a25e avant tout. Si elle diffère, arrête-toi.
2. Ajoute à UmlKernelCommand.Config un booléen physmemTempfile,
   défaut false, constructeurs existants inchangés en comportement.
   Quand il est vrai, l'environnement du processus UML reçoit
   UML_PHYSMEM_FILE=1 ; quand il est faux, la variable est absente.
   Aucune autre variable, aucun autre changement d'environnement.
3. UmlService lit la préférence SharedPreferences physmem_tempfile,
   défaut false, au moment de construire la Config, et journalise
   APKARCHY_PHYSMEM_BACKING_REQUESTED=memfd ou tempfile dans le log
   existant. Aucune UI nouvelle dans ce lot : la préférence sera
   posée par l'outillage de mesure en C1/C2, procédure documentée
   dans ton rapport, vérifiée sur le code, pas supposée.
4. Tests unitaires UmlKernelCommandTest : environnement sans la
   variable par défaut, UML_PHYSMEM_FILE=1 quand physmemTempfile est
   vrai, PATH/TMPDIR/HOME inchangés dans les deux cas.
5. Pousse, attends la CI complète : build-guest skipped, rootfs
   épinglé tag et SHA identiques, cache K5 réutilisé ou reconstruit
   sans changement de noyau, tests verts, APK produit même signature
   c5bddb73 et versionCode 3, SHA-256 rapportés. Le noyau ne change
   pas dans ce lot : libuml-k5.so doit rester
   270f975e1aa11e79d29310e903fd31dcdb52441dba22638ee70ebd4bd8e83296,
   sinon arrête-toi et rapporte.
6. Rapport : diff complet résumé, run CI, empreintes, procédure exacte
   pour poser et retirer la préférence physmem_tempfile sur appareil
   debug, limites. Aucune fusion, aucune installation, aucune mesure.

Interdits inchangés : rootfs existant de 19 793 969 152 octets jamais
remplacé ni retéléchargé ; stack graphique, pin DebAI a5b0c0a, agent
lot 2, config K5, patch memfd blob 66046ee intouchés ; même signature,
aucune désinstallation ; aucun lot P3/P4.
```

## Protocole C1 smoke, à mandater séparément après C0

Exécutant appareil : Iceman, dernier recours atelier/ADB selon les rôles
arrêtés, ou Rom lui-même. Étapes :

1. Avant : noter taille exacte du rootfs installé, version APK, hash
   APK stable de rollback disponible hors téléphone.
2. Installer l'APK candidat C0 par-dessus, même signature, sans
   désinstallation. Vérifier données et rootfs toujours présents,
   taille inchangée.
3. Boot mode memfd, préférence absente : marqueur guest-ready, log
   `UML memory backing: memfd size=536870912`, agent et graphique
   fonctionnels au niveau déjà qualifié, arrêt propre par le chemin
   normal.
4. Si boot échoue ou repli tempfile journalisé : capturer log complet,
   arrêter, rollback APK stable par-dessus, vérifier boot stable.
   Repli tempfile = seccomp ou memfd refusé, résultat à rapporter tel
   quel, pas un échec du rootfs.
5. Rollback systématique en fin de smoke, même si tout est vert, sauf
   décision contraire de Rom : retour APK stable par-dessus, boot de
   confirmation, rootfs taille inchangée.
6. Rapport : logs bruts, durées boot/arrêt indicatives non
   interprétées, empreintes, état final. Aucun gain annoncé sur un
   smoke.

## C2 mesure complète

Protocole et critères du doc Ruraam-UML `docs/memfd-physmem.md`
section 7, inchangés : 10 paires alternées après 2 chauffes, boot,
fork+exec, écriture invitée fsync, writeback hôte `/proc/vmstat`,
pression mémoire bornée, arrêt propre, logs bruts conservés, critères
Go/No-Go chiffrés. Préparation outillage de mesure sur GO distinct
après C1 vert.

## Décisions embarquées dans cette préparation

À signaler à Rom : valider ce document vaut validation de ces choix.

- Découpage C0/C1/C2 à GO distincts, smoke avant mesure complète.
- Contrôle A/B par préférence `physmem_tempfile` sans UI nouvelle.
- Rollback systématique en fin de smoke C1 sauf décision contraire.
- Noyau figé en C0 : `libuml-k5.so` doit rester identique à la
  tranche B.
