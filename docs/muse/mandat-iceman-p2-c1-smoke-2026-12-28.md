# Mandat Iceman — P2-C1 smoke appareil memfd

Date : 2026-12-28
Décision de Rom : préparer le mandat C1 smoke appareil (2026-12-28).
Préparation seulement : exécution sur GO distinct de Rom.

État vérifié : C0 close, branche APKarchy `feat/p2-memfd-ci@cf13eee`,
CI #289 verte, APK candidat SHA-256
`aab2cee5df0e81e1e7cc03c97a1fe21f60854c3a6debc5b15d283babc6ef013f`,
artefact run #289, noyau `libuml-k5.so` SHA-256 `270f975e…`, même
signature `c5bddb73…` et `versionCode 3` que l'APK stable `defb3a4`
SHA-256 `955c091a031caff3b15c9c55387450d79abd7c9bf90b3f86938081becdca7768`,
artefact run #285. Rootfs installé : `files/guest/rootfs.btrfs`,
19 793 969 152 octets, marqueur `files/guest/rootfs.release.sha256`,
tag épinglé `arch-rootfs-51869548063`.

Règle Rom : même signature, mise à jour en place, si boot échoue APK
stable par-dessus, jamais désinstallation, noyau seul touché, stack
graphique et rootfs préservés.

## Message prêt à coller à Iceman

```text
Iceman, lot P2-C1 : smoke appareil du noyau memfd APKarchy sur le
Galaxy S24+ de Rom. Un boot, un arrêt propre, un rollback. Aucune
mesure de performance, aucun autre lot.

Artefacts vérifiés par Muse et ChatGPT :
- APK candidat : run CI #289, SHA-256
  aab2cee5df0e81e1e7cc03c97a1fe21f60854c3a6debc5b15d283babc6ef013f,
  package dev.ruraam.apkarchy, versionCode 3, certificat c5bddb73.
- APK stable rollback : run CI #285, SHA-256
  955c091a031caff3b15c9c55387450d79abd7c9bf90b3f86938081becdca7768,
  même package, versionCode et certificat.
- Rootfs installé files/guest/rootfs.btrfs, 19 793 969 152 octets,
  marqueur files/guest/rootfs.release.sha256. Interdit absolu : le
  remplacer, le retélécharger, le reconstruire, désinstaller l'app,
  effacer les données.

Procédure, dans cet ordre, arrêt et rapport au premier écart :
1. Télécharge les deux APK depuis les artefacts CI, vérifie leurs
   SHA-256 exacts ci-dessus avant toute installation. Hash différent
   = arrêt, rien n'est installé.
2. État avant, guest arrêté proprement : version et signature de
   l'APK installé, taille exacte de files/guest/rootfs.btrfs via
   run-as, contenu du marqueur rootfs.release.sha256, préférence
   physmem_tempfile absente ou false dans shared_prefs/uml-runtime.xml,
   batterie et espace libre. Si la taille rootfs diffère de
   19 793 969 152, arrêt et rapport avant installation.
3. Installe le candidat par-dessus : adb install -r, jamais
   uninstall, jamais clear data. Vérifie après installation : même
   package, versionCode 3, données présentes, rootfs taille et
   marqueur inchangés.
4. Boot normal, mode memfd par défaut. Critères smoke : marqueur
   guest-ready atteint, log APKARCHY_PHYSMEM_BACKING_REQUESTED=memfd,
   log noyau UML memory backing: memfd size=536870912, agent et
   graphique au niveau déjà qualifié, aucun crash. Note les durées
   boot et arrêt à titre indicatif, sans interprétation.
   - Si le log dit temporary file avec raison memfd_create ou
     ftruncate : résultat valide à rapporter tel quel, seccomp ou
     refus hôte, pas un échec rootfs. Arrêt propre puis rollback.
   - Si boot échoue ou guest-ready non atteint dans le délai habituel
     majoré : capture log complet, arrêt, rollback immédiat.
5. Arrêt propre par le chemin normal de l'app. Vérifie marqueurs
   d'arrêt propre et absence de processus UML orphelin.
6. Rollback systématique, même si tout est vert : adb install -r de
   l'APK stable 955c091a par-dessus, vérifie données, rootfs taille et
   marqueur inchangés, boot de confirmation stable, arrêt propre.
7. Rapport complet : hash vérifiés, état avant/après, logs bruts du
   boot candidat et du boot rollback, ligne backing exacte, durées
   indicatives, taille rootfs avant/après chaque étape, état final
   installé. Aucun gain de performance annoncé sur un smoke.

Interdits : désinstallation, clear data, rootfs touché, préférence
physmem_tempfile modifiée dans ce lot, maintenance rootfs, patch
agent, mesure A/B, fusion, publication. Un seul boot candidat, un
seul boot rollback ; tout retry exige un GO distinct de Rom.
```

## Décisions embarquées

À signaler à Rom : valider vaut validation de ces choix.

- Exécutant Iceman, atelier ADB, conformément aux rôles arrêtés.
- Rollback systématique en fin de smoke, même si vert.
- Un seul boot candidat, retry sur GO distinct.
- Repli tempfile journalisé = résultat valide rapporté, pas échec.
