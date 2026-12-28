# Inventaire P0 — physmem, hostfs et arrêt UML chez Ruraam

Date : 2026-12-28
Statut : inventaire en lecture seule, aucun code modifié, aucun build, aucun test
matériel. Suite de l'étude des patchs UML de Podroid
(`etude-podroid-uml-2026-12-28.md`, même branche), lot P0 demandé par Rom.

## 0. Verdict en une page

Les trois questions du P0 ont des réponses nettes :

1. **Physmem : oui, nous payons ce que Podroid évite.** Dans DebAI-Launcher
   comme dans APKarchy, `TMPDIR` du processus UML pointe dans le répertoire
   privé de l'application (`filesDir/.../tmp`), donc sur flash, et aucun patch
   memfd n'existe dans nos arbres. La RAM invitée est adossée à un fichier
   temporaire sur le stockage, avec writeback et exception SELinux d'exécution
   sur `app_data_file`. APKarchy le sait et le journalise
   (`APKARCHY_TMPDIR_IS_TMPFS=false`, « no rootless Android tmpfs available »).
   Le lot P2 (memfd mesuré) est donc un vrai correctif candidat, pas un
   non-sujet. Magnitude bornée par la RAM configurée : 512 Mio côté APKarchy
   aujourd'hui, 256 Mio par défaut et jusqu'à 4 Gio côté DebAI.
2. **Hostfs : le confinement Podroid est compatible avec nos montages, et le
   trou qu'il ferme existe chez nous.** Nos deux lanceurs déclarent
   `hostfs=<répertoire privé vide>` et exigent ce répertoire vide au démarrage.
   APKarchy monte la racine elle-même (`mount -t hostfs hostfs
   /mnt/apkarchy-hostfs`, sans option `-o` de sous-chemin) : le patch
   `hostfs-confine` laisserait passer ce montage. DebAI (branche expérimentale
   lue) ne monte pas hostfs côté invité du tout, mais le déclare quand même :
   un root invité peut aujourd'hui monter un sous-chemin en `-o ../../..` et
   sortir du répertoire partagé vers tout le répertoire privé de
   l'application. P3 est donc aussi un vrai correctif, avec la limite déjà
   notée : les liens symboliques à l'intérieur du partage restent suivis côté
   hôte.
3. **Arrêt : aucun des deux lanceurs n'utilise mconsole ni de kill de groupe.**
   DebAI arrête par le backend superviseur invité puis une ligne écrite sur la
   console shell (`exec uml-shutdown.pl`), avec attente bornée de 30 s puis
   `destroy()` / `destroyForcibly()` du seul processus noyau. APKarchy arrête
   par un fichier de requête hostfs surveillé par un script invité en polling
   1 s (`systemctl poweroff`), avec chien de garde hôte de 30 s puis
   `destroy()`. Les deux fonctionnent en nominal et sont journalisés, mais
   aucun ne garantit la mort des processus invités orphelins, et côté DebAI
   l'état `Stopping` bloque le retour PRoot dans l'UI tant que le pilote n'a
   pas fini — c'est l'écart ouvert connu, maintenant localisé dans le code.

Recommandation inchangée dans son ordre, renforcée dans ses raisons : P1
(assertion CI, déjà présente dans le workflow APKarchy, à porter dans
Ruraam-UML), puis P2 et P3 sur GO distincts, P4 en conception d'arrêt fiable.
Rien ne passe devant la qualification APKarchy lot 2 sur appareil ni la
reproduction K3-4/K5 de Ruraam-UML.

## 1. Périmètre lu

Lecture statique le 2026-12-28, aux têtes suivantes :

- **APKarchy**, branche `fix/apk-rootfs-patch-button` à `defb3a4` (branche CI
  du lot 2 transport, CI #285 verte) : `UmlKernelCommand.java`,
  `UmlService.java`, `scripts/build-arch-guest.sh`, patches UML et workflow
  `android-uml-bootstrap.yml`. Épinglage DebAI du workflow :
  `a5b0c0a493308b435a3ecb16df45e861df676dd8`.
- **DebAI-Launcher**, branche `feat/linux-runtime-experimental` à `c9689f45`
  (Backend19 / K3-4, 2026-12-21) : `UmlKernel.kt`, `UmlRuntime.kt`,
  `UmlProbeScreen.kt` (pilote de boot/arrêt), `Runtime.kt`,
  `guest/uml/init.sh`, `guest/uml/shutdown.pl`, liste des patches UML.
  C'est la branche dont APKarchy déclare suivre le contrat d'invocation ; les
  branches G2/Direct plus récentes n'ont pas été relues pour cet inventaire,
  et leurs écarts éventuels sur ces trois points restent à vérifier si un lot
  les touche.
- Aucune exécution, aucun accès appareil, rootfs APKarchy de 19,8 Go intouché
  par construction (lecture de code uniquement).

## 2. Physmem : adossée à la flash des deux côtés

### 2.1 DebAI-Launcher

`umlKernelCommand()` (`UmlKernel.kt`) construit l'environnement du processus
UML ainsi : environnement vidé, `PATH=/system/bin`, `TMPDIR=<dir>/tmp`,
`HOME=<dir>`, où `dir` est `File(context.filesDir, "uml-probe")` chez les
appelants (`UmlProbeScreen.kt`, `Runtime.kt` pour le disque). `filesDir` est
le répertoire privé de l'application sur le stockage interne.

Aucune occurrence de `memfd` ni de `UML_PHYSMEM_FILE` dans les fichiers lus, et
les seuls patches noyau versionnés sur la branche sont
`cpu-accounting.patch`, `cpu-accounting-k1bis.patch` et
`umnet-supervisor.patch`. Le noyau crée donc son fichier de physmem par le
chemin historique `create_tmp_file()` dans `TMPDIR`, sur flash.

Tailles en jeu : `UML_MEMORY_CHOICES = 256, 512, 1024, 2048, 4096` Mio, défaut
256 Mio (`UmlRuntime.kt`). À 4 Gio, le writeback potentiel est celui d'une RAM
invitée entière ; au défaut, il est borné à 256 Mio mais présent à chaque
session.

### 2.2 APKarchy

Même contrat, hérité explicitement de DebAI (`UmlKernelCommand.java` cite la
branche expérimentale DebAI comme référence) : `TMPDIR=<runtime>/tmp`,
`HOME=<runtime>`, avec `runtime = File(getFilesDir(), "uml-runtime")`
(`UmlService.java`). Environnement vidé, `PATH=/system/bin` seul en plus.

APKarchy va plus loin dans l'honnêteté : au démarrage, `isTmpfs()` inspecte
`/proc/self/mountinfo` et journalise `APKARCHY_TMPDIR_IS_TMPFS`, avec la note
« app-private dir is not tmpfs; no rootless Android tmpfs available, UML
warning is documented » quand ce n'est pas un tmpfs — le cas réel sur le S24+.
Le problème est donc connu, documenté dans le log, mais pas corrigé : sans
root, Android n'offre pas de tmpfs à une application, et c'est précisément le
trou que le memfd de Podroid bouche sans tmpfs.

RAM actuelle : 512 Mio codés en dur dans `startGuest()` (« Initial Arch +
systemd qualification budget »), 4 vCPU, seccomp demandé explicitement sans
repli ptrace silencieux. Aucun patch memfd dans `patches/uml/` (debai-wl et
instrumentations seulement) ni dans le workflow.

### 2.3 Conséquence pour P2

Le lot P2 garde tout son sens, avec un protocole de mesure déjà écrit dans
l'étude Podroid (section 3.4) : patch adapté avec repli complet, mesure A/B
S24+ boot / fork+exec / écriture fsync / writeback hôte / pression mémoire.
Deux précisions issues de l'inventaire :

- Le gain attendu est d'abord en écritures flash évitées et en latence de
  writeback, pas nécessairement en CPU ; à 512 Mio, l'effet peut être modeste
  et il faudra le mesurer, pas le promettre.
- Le répertoire umid (`$HOME/.uml/...`) vit aussi dans `filesDir` des deux
  côtés ; le memfd ne change rien à ce point, qui relève du nettoyage
  d'arrêt (section 4).

## 3. Hostfs : racine vide déclarée, montage racine, évasion ouverte

### 3.1 Contrat commun

Les deux lanceurs font la même chose au lancement :

- répertoire `hostfs` sous le répertoire runtime privé, créé s'il manque ;
- **exigence qu'il soit vide** au moment de construire la commande
  (`check(hostRoot.list()?.isEmpty() == true)` côté DebAI, garde équivalente
  et testée côté APKarchy, avec `resetHostfs()` qui le vide avant démarrage) ;
- déclaration `hostfs=<chemin absolu>` sur la ligne de commande du noyau.

C'est une bonne hygiène de départ : le partage commence vide, seuls les
fichiers stagés après la garde (probe Wayland, scripts de maintenance, témoins
`guest-ready.txt`, journal agent) y entrent, et l'invité y écrit ses témoins et
son journal.

### 3.2 Montages invités réels

- **APKarchy** monte hostfs dans l'invité Arch, dans `guest-ready.sh` généré
  par `scripts/build-arch-guest.sh` et dans les modes maintenance
  (`systemd.run=... mount -t hostfs hostfs /mnt/apkarchy-hostfs ...`) :
  **sans option `-o` de sous-chemin**, donc montage de la racine déclarée
  elle-même. En sémantique hostfs, le sous-chemin se donne par `-o /chemin` ;
  la source `hostfs` est ignorée. Le patch `hostfs-confine` de Podroid, qui
  n'autorise que les données de montage vides ou `/`, laisserait donc passer
  tous nos montages actuels.
- **DebAI** (branche lue) ne monte pas hostfs côté invité : ni `init.sh`, ni
  `supervisor.pl`, ni les scripts agent lus ne contiennent de montage hostfs.
  La déclaration `hostfs=` existe, le répertoire vide existe, mais l'invité
  Debian ne s'en sert pas dans ce périmètre. Le canal de contrôle est le
  backend superviseur sur socket, pas hostfs.

### 3.3 Ce qui reste ouvert aujourd'hui

Sans le patch de confinement, un processus root dans l'invité peut monter
hostfs avec un sous-chemin relatif (`mount -t hostfs none /mnt -o /../../..`
en sémantique hostfs) : le chemin est concaténé à la racine déclarée et résolu
par l'hôte, `..` compris. Sortie possible : tout le répertoire privé de
l'application — côté APKarchy, le rootfs Btrfs de 19,8 Go dans `guest/`, les
logs, les préférences ; côté DebAI, le disque Debian et l'état du launcher.
L'invité est notre propre distribution, donc le risque n'est pas un attaquant
externe mais un paquet, un script ou un agent invité compromis ou bogué qui
écrit là où il ne devrait jamais pouvoir écrire. C'est exactement le genre de
garde fail-closed que nous mettons partout ailleurs.

Limites à garder en tête pour P3, déjà notées dans l'étude : le confinement du
chemin de montage ne ferme ni les liens symboliques présents dans le partage
et pointant dehors, ni les liens physiques. Notre partage commençant vide et
stagé par l'hôte, la surface liens symboliques est bien plus faible que le
Downloads partagé de Podroid — à condition de le vérifier dans les tests
d'évasion de P3, pas de le supposer.

### 3.4 Conséquence pour P3

P3 est compatible sans rupture connue avec nos usages actuels, et il ferme un
vecteur réel des deux côtés, y compris DebAI où hostfs est déclaré sans être
utilisé par l'invité — le cas où l'on oublie le plus facilement qu'une
capacité existe. Alternative complémentaire à évaluer dans le lot : ne pas
déclarer `hostfs=` du tout quand l'invité ne s'en sert pas (DebAI), ce que le
patch Podroid rend de toute façon fail-closed.

## 4. Arrêt UML : deux mécanismes maison, aucun mconsole, aucun kill de groupe

### 4.1 DebAI-Launcher

Chaîne d'arrêt, de l'UI au noyau :

1. `Runtime.stopUml()` : si un job apt invité tient le verrou, refus avec
   toast ; sinon `umlRuntime.stop()`, qui ne fait que passer la phase à
   `Stopping` et compléter le ticket en exception (`UmlRuntime.kt`). Aucun
   signal n'est envoyé au processus à ce stade.
2. Le pilote `runUmlBoot()` (`UmlProbeScreen.kt`) boucle en phase `Ready`
   (sleep 200 ms) ; en voyant `Stopping`, il sort de boucle, puis dans le
   `finally` : `runtime.stop()`, `backend.quit()` avec attente de 6 s
   (accusé `UML_BACKEND_STOP_OK` ou non confirmé), puis écriture sur l'entrée
   console du processus d'une ligne shell qui attend le superviseur invité et
   exécute `/usr/lib/debai/uml-shutdown.pl`, avec repli `poweroff` par appel
   système direct si le script est absent.
3. `uml-shutdown.pl` côté invité : rapport des tâches restantes, SIGTERM puis
   SIGKILL des processus utilisateurs (3 s d'attente par signal), `sync`,
   remontage racine en lecture seule vérifié dans `/proc/mounts`, appel
   système `reboot` poweroff ; si le poweroff échoue, boucle de sleep 60 s —
   le processus ne sort pas tout seul.
4. Côté hôte, `proc.waitFor(30 s)` en mode terminal/backend (90 s diagnostics,
   480 s réseau), puis `destroy()`, 5 s, `destroyForcibly()`, 5 s. Le
   `finally` de `launchBoot()` détruit de force tout processus encore vivant.
5. Critère d'arrêt propre strict et journalisé : accusé backend, marqueurs
   `UML_SUPERVISOR_REAPED`, `UML_TASKS_DRAINED`, `UML_READ_ONLY`, disque ext4
   propre après coup, code de sortie 0. Le marqueur `cleanStop` en
   préférences fait redémarrer le launcher sur PRoot après un arrêt non
   propre, UML restant sur demande explicite — la contrainte dure de Rom est
   respectée par ce chemin.

Points de blocage localisés, qui expliquent l'écart « Arrêt en cours » :

- `selectUml()` refuse tout changement tant que la phase n'est pas `Idle` ou
  `Error` : pendant `Stopping`, **aucun retour PRoot possible dans l'UI**,
  même si l'arrêt traîne. C'est le cœur de l'écart ouvert.
- Avant `Ready`, l'arrêt attend la fin des étapes backend en cours (exec de
  configuration réseau borné à 20 s, ping 10 s) ; la phase `Stopping` peut
  donc durer des dizaines de secondes sans qu'aucun signal n'ait été envoyé.
- Si le shell console invité ne lit pas la ligne d'arrêt (init occupé, console
  bloquée), rien ne se passe jusqu'au `waitFor(30 s)` puis `destroy()`.
- `destroy()` ne vise que le processus noyau UML ; les processus invités sont
  ses enfants côté hôte et peuvent survivre en orphelins (phantom processes),
  sans sous-récolteur ni kill de groupe pour les rattraper.
- Le verrou disque `disk.exclusive` est tenu pendant toute la session ; un
  pilote coincé bloque tout redémarrage UML derrière lui.

### 4.2 APKarchy

Chaîne d'arrêt :

1. `requestStop()` (`UmlService.java`) : état `stopping`, écriture synchrone
   de `poweroff\n` dans `hostfs/apkarchy-shutdown.request`, journal
   `STOP_REQUESTED method=hostfs-systemd-poweroff`. Aucun signal au processus.
2. Côté invité, `shutdown-watch.sh` (généré par `build-arch-guest.sh`)
   surveille le fichier en polling toutes les secondes, le supprime, `sync`,
   `systemctl poweroff`.
3. Chien de garde hôte dans la boucle `startGuest()` : si `stopRequested`
   depuis plus de 30 s, `APKARCHY_SHUTDOWN_TIMEOUT`, `process.destroy()`,
   attente 3 s, `destroyForcibly()`. La boucle continue ensuite jusqu'à la
   sortie effective.
4. Modes maintenance (patch rootfs, agent, probe P4) : attentes bornées
   (240 s, ou constante dédiée agent) puis même escalade
   destroy / destroyForcibly. Processus périmé au démarrage : destroy, 3 s,
   destroyForcibly.

Points de blocage et limites :

- Si le watcher invité ou systemd est mort, l'arrêt attend les 30 s complètes
  avant le premier signal ; l'utilisateur voit un arrêt lent sans cause
  affichée.
- Même limite que DebAI : `destroy()` vise le seul processus noyau, pas de
  groupe, pas de sous-récolteur, orphelins invités possibles.
- L'arrêt dépend de hostfs monté et du watcher en vie : deux pièces invitées
  dans la chaîne critique, là où mconsole `cad` parlerait directement au
  noyau UML depuis l'hôte.
- En nominal, en revanche, c'est propre et prouvé sur matériel à plusieurs
  reprises (arrêts `APKARCHY_PROCESS_EXIT=0`, rootfs intact) ; le mécanisme
  n'est pas à jeter, il est à borner et à doubler d'une voie noyau.

### 4.3 Conséquence pour P4

Le cahier des charges de P4 se précise avec des faits, pas des impressions :

- voie d'arrêt noyau indépendante de l'invité (mconsole `cad` ou équivalent)
  en plus, pas à la place, des voies actuelles qui produisent les marqueurs
  de propreté ;
- kill de groupe récolté et sous-récolteur côté hôte, pour ne plus laisser
  d'orphelins invités ;
- retour PRoot possible dans l'UI DebAI pendant `Stopping`, ou au minimum
  délai borné affiché avec cause — l'écart ouvert est un problème d'état UI
  autant que de processus ;
- causes de sortie distinguées dans le journal (arrêt propre invité, timeout
  puis destroy, noyau mort seul), comme le code 75 du superviseur Podroid.

## 5. Point annexe : l'assertion d'options critiques existe déjà chez nous

Le workflow APKarchy `android-uml-bootstrap.yml` contient déjà l'équivalent du
`critical-options.txt` de Podroid : après `olddefconfig`, une boucle vérifie
qu'une cinquantaine d'options (`NAMESPACES`, `SECCOMP_FILTER`, `BTRFS_FS`,
`HOSTFS`, `VIRTIO_DEBAI_WL`, `STATIC_LINK`, etc.) valent `=y` dans le
`.config` K5, plus `NR_CPUS=4` et `HZ=100`, échec franc sinon. P1 ne consiste
donc pas à inventer la pratique, mais à la porter dans Ruraam-UML comme règle
du dépôt noyau indépendant, par variante, au lieu de la laisser dans le
workflow d'un consommateur. À noter aussi : l'alignement 16K du stub y est
vérifié sur les binaires produits, en plus du correctif d'édition de liens.

## 6. Ce que P0 ne tranche pas

- L'état des branches G2/Direct DebAI plus récentes que
  `feat/linux-runtime-experimental@c9689f45` sur ces trois points.
- Le comportement réel du writeback physmem sur le S24+ (quantité écrite,
  latence) : c'est la mesure de P2, pas de l'inventaire.
- L'évasion hostfs par liens symboliques dans notre partage stagé : c'est le
  test de P3.
- La fréquence réelle des arrêts coincés DebAI et leur cause dominante sur
  matériel : P4 devra instrumenter avant de corriger.

## 7. Recommandation

Ordre proposé, chaque lot sur GO distinct de Rom :

1. **P1** — porter l'assertion d'options critiques dans Ruraam-UML (petit,
   sans risque, déjà prouvé côté APKarchy).
2. **P2** — memfd-physmem adapté et mesuré A/B sur S24+, d'abord sur le
   consommateur le moins critique pour le quotidien de Rom, jamais en cassant
   PRoot ni le rootfs APKarchy existant.
3. **P3** — hostfs-confine avec tests d'évasion, y compris liens symboliques,
   et décision DebAI : confiner ou ne plus déclarer `hostfs=` inutilisé.
4. **P4** — arrêt fiable : conception d'abord (voie mconsole, groupe,
   sous-récolteur, état UI), implémentation ensuite, coordonnée avec le
   correctif d'arrêt DebAI déjà proposé.

Ce document ne lance rien. Il est poussé sur la branche `docs/audits-muse` de
Ruraam/Ruraam-UML, à côté de l'étude Podroid dont il est le lot P0.
