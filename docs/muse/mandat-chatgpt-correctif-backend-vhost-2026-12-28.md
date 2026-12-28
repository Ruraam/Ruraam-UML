# Mandat ChatGPT — correctif backend DebAI vhost, identifiant d'événement release

Date : 2026-12-28, nuit. GO de Rom : « GO correctif backend maintenant » (03:42 CET),
après diagnostic Iceman ADB et contre-vérification Muse au code. Ce mandat remplace
l'idée de rollback pré-lot2 évoquée juste avant : on corrige le lot 2, on ne recule pas.

## Cause prouvée

Backend DebAI-Launcher épinglé `a5b0c0a493308b435a3ecb16df45e861df676dd8`,
`host/vhost/src/main.rs` :

- `num_queues()` retourne 2 (ligne 581).
- `main()` enregistre l'eventfd de release avec l'identifiant d'événement 2 :
  `register_listener(release_eventfd.as_raw_fd(), EventSet::IN, 2)` (ligne 688).
- `vhost-user-backend 0.20.0` refuse tout identifiant `<= num_queues` (0 et 1 sont
  les queues, 2 est réservé à l'événement de sortie) : `EINVAL`.
- Le `?` démonte le daemon avant `eprintln!("debai-wl: listening...")` et avant
  `daemon.serve()`, donc `vhost.sock` n'est jamais créé.
- Au démontage, `VhostUserHandler::drop()` joint `vring_worker`, mais le backend
  n'implémente pas `exit_event()` : aucun eventfd de sortie, worker bloqué en
  `epoll_pwait` sans fd, thread principal bloqué en `pthread_join`, en silence.
- Côté app APKarchy : timeout 8 s, `Timed out waiting for DebAI vhost/control sockets`,
  avant tout lancement du noyau. Reproductible APK stable #285 et candidat memfd,
  données fraîches, après redémarrage téléphone.

Preuves runtime Iceman (session 2, rapport
`/root/diag-apkarchy-20261228/RAPPORT-DIAGNOSTIC-20261228.md` sur l'appareil) :
backend vivant stable, `vhost-ctl.sock` présent, `vhost.sock` jamais créé, thread
principal en futex sur la valeur 24146 = TID exact de `vring_worker`, worker en
`epoll_pwait`, un seul eventfd, aucun `avc: denied`, aucun crash. SELinux et
seccomp hors de cause.

Contexte : ce code d'événement release vient du lot 2 transport événementiel,
jamais qualifié sur appareil. La session du 2026-12-27 au soir tournait avec
l'ancien backend. L'agent lot 2 est déjà déployé et vérifié dans le rootfs
restauré de Rom (19793969152 octets, marqueur 349f4a49, tag
`arch-rootfs-51869548063`) : le correctif backend débloque sa qualification.

## Périmètre autorisé

### Étape 1 — DebAI-Launcher, branche isolée

- Branche : `fix/vhost-release-event-id` depuis `a5b0c0a493308b435a3ecb16df45e861df676dd8`.
  Si cette branche existe déjà, s'arrêter et rapporter sa tête, ne pas écraser.
- Fichier unique attendu : `host/vhost/src/main.rs` (plus un test si le harnais
  existant l'exige dans un fichier de test déjà présent).
- Correctifs, les deux, rien d'autre :
  1. Identifiant d'événement release supérieur à `num_queues` : constante nommée
     (par exemple `RELEASE_EVENT_ID = 3`), utilisée à l'enregistrement
     `register_listener` et dans la branche correspondante de `handle_event`
     (aujourd'hui `device_event == 2`). Aucun autre identifiant touché.
  2. `exit_event()` implémenté selon le trait `vhost-user-backend 0.20.0` :
     eventfd de sortie créé, conservé par le backend, retourné par `exit_event()`,
     pour que le nettoyage réveille et joigne toujours `vring_worker`. Vérifier la
     signature exacte dans la version épinglée, ne pas deviner.
- Journalisation d'erreur : si `register_listener` ou la création du daemon
  échoue, le backend doit écrire la cause sur stderr avant de sortir, pour ne
  plus jamais bloquer en silence. Une ligne `eprintln!` par point d'échec suffit.
- Test : ajouter ou étendre un test qui prouve que l'identifiant release est
  strictement supérieur à `num_queues()` et que l'enregistrement réussit, ou à
  défaut un test unitaire sur la constante et la branche `handle_event`. Si aucun
  harnais de test n'existe pour ce crate, le dire dans le rapport plutôt
  qu'inventer une infrastructure.
- Compilation locale ou CI DebAI selon ce qui existe : rapporter exactement ce
  qui a été compilé et testé, avec les commandes. Aucune fusion, aucune
  publication.

### Étape 2 — APKarchy, nouveau pin et rebuild, seulement après rapport étape 1

Ne pas lancer l'étape 2 dans la même exécution sans que Rom ait vu le rapport
de l'étape 1, sauf si Rom le demande explicitement dans la discussion.

- Branche APKarchy : `fix/backend-vhost-event-id` depuis
  `fix/apk-rootfs-patch-button@defb3a4`.
- Changements : pin DebAI `a5b0c0a` remplacé par le commit correctif étape 1
  partout où le workflow l'épingle (checkout référence, clé de cache K5,
  `PINNED_AGENT_COMMIT`, assertions manifeste), branche ajoutée aux listes
  blanches du workflow, `build-guest` exempté, épinglage rootfs
  `arch-rootfs-51869548063` + SHA 349f4a49 accordé à la nouvelle branche comme à
  `fix/apk-rootfs-patch-button`, `versionCode` 3 vers 4 pour installation
  par-dessus sans ambiguïté.
- Aucun changement : code applicatif, config K5, patchs noyau, stack graphique,
  agent embarqué au-delà du pin (l'agent lot 2 déjà déployé dans le rootfs reste
  la référence ; si le pin change le manifeste agent, le signaler avant CI).
- CI surveillée : `build-guest` skipped prouvé, aucune release rootfs, artefact
  APK, SHA-256, certificat (attendu même debug c5bddb73), package, versionCode 4.

## Interdits absolus

- Rootfs : aucun `build-guest`, aucune reconstruction, téléchargement,
  remplacement ou modification du rootfs de Rom, ni dans le dépôt ni sur
  l'appareil.
- Aucune désinstallation, aucun effacement de données, aucune installation
  appareil par l'exécutant : Rom installe lui-même par-dessus.
- Aucune fusion sur main ni sur les branches de lot, aucune publication,
  aucun tag.
- Aucune extension de périmètre : pas de refonte transport, pas de P3/P4,
  pas de memfd dans ce lot. Le candidat memfd `feat/p2-memfd-ci` reste en
  attente de son smoke après retour du démarrage normal.
- Si un fait du mandat contredit le dépôt réel, s'arrêter et rapporter l'écart
  avant de modifier quoi que ce soit.

## Rapport attendu, étape 1

Branche et tête exacte, diff complet ou stat + hunks, signature `exit_event()`
vérifiée dans la crate épinglée, test ajouté et son résultat, compilation et
commandes exactes, ce qui n'a pas été prouvé (qualification appareil reste à
faire par Rom après étape 2), tête de la branche de départ inchangée.

## Suite après correctif, hors mandat, GO distincts

Installation APK corrigé par-dessus, boot de confirmation guest-ready,
qualification agent lot 2 (idle, reconnexions, CPU repos, P4 D/E), reprise du
smoke memfd C1. Chaque étape sur GO de Rom.
