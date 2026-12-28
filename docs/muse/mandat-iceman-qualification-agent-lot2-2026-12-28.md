# Mandat Iceman — qualification agent lot 2 APKarchy sur S24+

Date : 2026-12-28, 04:07 CET. GO de Rom après restauration du démarrage normal.

## État prouvé avant qualification

- APK `fix/backend-vhost-event-id@6bed8a9`, versionCode 4, SHA-256
  `cd8168e728bedcd3efada95fd1a4004ad1c85de6070c8425e7cebf890ae1459c`,
  certificat `c5bddb73…`, installé par-dessus, données préservées.
- Backend DebAI corrigé `3f5d8fa` : `debai-wl: listening`,
  `APKARCHY_DEBAI_BACKEND_READY=1`.
- Boot normal prouvé 2026-12-28 04:03 CET : guest-ready systemd, agent lot 2
  `event-release v3` prêt sur `/run/apkarchy/wayland-0`, console tty1 Omarchy
  avec invite login. Rootfs 19793969152 octets, marqueur 349f4a49.
- Agent déployé SHA `b5c66002…`, identique à l'agent embarqué dans l'APK v4.
- Décision Rom : memfd après la partie graphique, hors périmètre ici.

## Objectif

Qualifier le transport événementiel lot 2 sur l'appareil réel, dans l'ordre,
un test à la fois, rapport honnête par test : PASS, FAIL ou NON CONCLUANT
avec preuves. Ne pas enchaîner un test si le précédent laisse l'état inconnu.

## Tests

### T1 — Idle et CPU au repos

Guest démarré, agent prêt, aucun client graphique actif au-delà de l'état
normal de l'app. Mesurer sur 60 s puis 10 min si Rom accepte la durée :
CPU du processus backend `libdebaivhost.so`, CPU du noyau UML, CPU agent
invité si observable, journal APK croissance en octets sur la fenêtre.
Critère historique lot 1 : agent environ 50 % CPU au repos en polling
WAIT_RELEASE, journal spam `release_wait`. Le lot 2 doit faire disparaître
les deux. Rapporter chiffres bruts et méthode, pas seulement un verdict.

### T2 — Reconnexions répétées

Cycles détacher/rattacher le Presenter et, si l'outillage P4 le permet sans
risque, connexions/déconnexions client répétées, au moins 10 cycles.
Critère historique : blocage après déconnexions répétées. Vérifier après
chaque cycle : agent toujours prêt, backend vivant, pas de processus
orphelin, journal sans erreur nouvelle. Arrêter au premier blocage et
conserver les logs bruts.

### T3 — P4 D detach/attach

Reprendre le protocole P4 D resté non concluant le 2026-12-27, méthode et
outillage corrigés si nécessaire, charge de frames pendant detach puis
attach. Comptabilité frames produites/reçues/perdues, aucune perte
silencieuse. Si la méthode reste insuffisante, verdict NON CONCLUANT motivé,
pas de PASS de complaisance.

### T4 — P4 E arrêt UML sous charge

Charge graphique active, arrêt UML demandé par l'app, arrêt propre dans le
délai du chien de garde 30 s, aucun processus orphelin backend/noyau/agent,
état app cohérent, redémarrage normal ensuite avec guest-ready et tty1.
C'est le seul test qui arrête le guest : le faire en dernier, prévenir Rom
avant de l'exécuter.

## Interdits absolus

- Rootfs : aucune modification, aucun bouton de maintenance, aucun
  redéploiement agent, aucune réparation rootfs.
- Aucune désinstallation, aucun effacement de données, aucune installation
  d'APK.
- Aucun test memfd, aucun changement de noyau, config ou pin.
- Un seul arrêt guest, celui de T4, en dernier.
- Si un état devient inconnu, s'arrêter, conserver logs bruts, rapporter,
  attendre Rom.

## Rapport attendu

Par test : protocole exact, commandes, chiffres bruts, verdict, logs bruts
conservés dans `/root/qualif-agent-lot2-20261228/` sur l'appareil, chemins
rapportés. État final : guest démarré ou arrêté proprement, agent prêt ou
non, journal taille avant/après, processus orphelins oui/non. Aucune fusion,
aucune publication, aucun correctif sans GO distinct de Rom.
