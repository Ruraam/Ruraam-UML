# Étude des patchs UML de Podroid pour Ruraam-UML

Date : 2026-12-28
Statut : étude documentaire, aucun code porté, aucun build, aucun test matériel.
Décision de Rom : étude demandée le 2026-12-28 après signalement de KaliDroid 1.3.0.
Aucun lot n'est lancé par ce document ; les lots proposés en fin d'étude attendent
un GO distinct, un par un.

## 0. Résumé exécutif

Podroid (ExTV) est une application Android sans root qui démarre un invité Alpine
dans une VM QEMU ou AVF/pKVM. Sa version 1.3.0 ajoute un troisième backend,
expérimental et opt-in : User-Mode Linux. KaliDroid 1.3.0-kalidroid.1 est un fork
non officiel de Podroid 1.3.0 qui remplace l'invité Alpine par Kali Rolling
minimal ; le moteur VM, backends UML compris, est le code de Podroid. Cette étude
porte donc sur Podroid, pas sur KaliDroid.

Le fait décisif pour Ruraam-UML : **Podroid épingle exactement la même base noyau
que nous**, `zalexdev/linux-um-arm64@32e5e10b8`
(`podroidUmlKernelCommit=32e5e10b8` dans `gradle.properties`), c'est-à-dire le
Linux 7.2.0-rc4 qualifié par les étapes K0 à K3-4 de DebAI-Launcher et repris par
APKarchy comme base K5. Leurs deux patchs noyau s'appliquent donc sur notre arbre
sans rebase préalable, et leurs choix sont directement comparables aux nôtres,
configurations comprises.

Ce que Podroid ajoute par-dessus cette base :

1. **Deux patchs noyau seulement**, petits et lisibles :
   `memfd-physmem.patch` (RAM invitée adossée à un memfd au lieu d'un fichier
   temporaire sur flash) et `hostfs-confine.patch` (montages hostfs confinés à la
   racine déclarée sur la ligne de commande).
2. **Des fragments de configuration** orientés parité conteneurs avec leur noyau
   QEMU/AVF, plus une **assertion CI** (`critical-options.txt`) qui refuse de
   livrer un noyau où une option critique aurait été silencieusement rétrogradée
   par Kconfig.
3. **Deux variantes de taille de page**, 4K et 16K, noyaux et stubs, pour les
   appareils Android à pages hôte de 16 Ko, avec un ajustement d'alignement ELF
   du stub différent du nôtre.
4. **Un superviseur** (`podroid-uml.c`, ~600 lignes) qui expose les mêmes sockets
   Unix que le backend QEMU, fait tourner QEMU sans invité comme routeur SLIRP
   pour le transport vectoriel UML, et gère l'arrêt propre par mconsole avec
   chien de garde.
5. **Un test de compatibilité au premier démarrage UML** avec repli automatique
   et mémorisé vers le backend Auto en cas d'échec.

Verdict d'ensemble : rien qui remplace notre travail (pas de comptabilité CPU
type K1bis, pas de graphique Wayland, pas de retour de RAM à Android type
podos), mais trois idées directement transposables à faible coût — memfd pour la
physmem, confinement hostfs, assertion d'options critiques — et un superviseur
dont les motifs d'arrêt propre répondent à un écart ouvert chez nous (UML bloqué
en « Arrêt en cours » sans voie de retour PRoot dans DebAI-Launcher).

## 1. Périmètre et méthode

Sources lues le 2026-12-28 :

- Arbre source de KaliDroid 1.3.0-kalidroid.1 (fork de Podroid 1.3.0), lecture
  statique des fichiers `build-uml/` (script, Dockerfile, fragments de config,
  les deux patchs), `podroid-uml.c`, `build-all.sh`, `gradle.properties`,
  workflow CI de release, README et documentation `docs/guide/`
  (backends, limitations, performance).
- Notes de release Podroid v1.3.0 et documentation Podroid en ligne, pour
  confirmer que le backend UML, ses mesures et l'épinglage
  `uml-source-32e5e10b8.tar.zst` sont bien l'œuvre de l'amont Podroid, pas du
  fork KaliDroid.
- État Ruraam de référence : qualification noyau K0→K3-4/K5 sur la même base
  `32e5e10b`, étude podos du 2026-12-26 (branche `docs/audits-muse` de ce dépôt),
  écart ouvert d'arrêt UML dans DebAI-Launcher, correctif d'alignement 16K du
  stub côté APKarchy (2026-12-24).

Limites de l'étude, honnêtement :

- Lecture statique uniquement : aucun build Podroid, aucune exécution de leur
  code, aucun test sur le S24+. Les comportements décrits sont ceux du code et
  de leur documentation, pas des faits mesurés par nous.
- Le code applicatif Android de sélection de backend et de test de compatibilité
  n'a pas été audité ligne à ligne ; il est décrit depuis leur documentation.
- L'état actuel de notre propre adossement physmem et de nos montages hostfs
  (DebAI-Launcher, APKarchy) n'est pas tranché par cette étude : c'est l'objet
  du lot P0 proposé, en lecture seule chez nous.

## 2. Chaîne de construction UML de Podroid

`build-uml/Dockerfile.uml` (Debian trixie, NDK r29) exécute
`build-uml/build-uml.sh`, qui :

1. récupère l'arbre `zalexdev/linux-um-arm64` au commit épinglé, en profondeur 1
   (expansion d'un préfixe court via `git ls-remote` si besoin) ;
2. applique les deux patchs avec `git apply` ;
3. construit deux variantes via le harnais amont `tools/um-arm64`
   (`harness/build-bionic.sh`), avec les fragments
   `config/docker.config`, `config/smp.config` de l'arbre zalexdev, plus
   `netfilter.config`, `podroid-parity.config`, `podroid-uml-extra.config` et
   `page4k.config` ou `page16k.config` ;
4. vérifie que chaque option de `critical-options.txt`, plus l'option de taille
   de page de la variante, vaut `=y` dans le `.config` final, sinon échec ;
5. strippe `libuml-{4k,16k}.so` et `libumlstub-{4k,16k}.so`, ajuste
   l'alignement du stub (section 6) ;
6. emballe les sources complètes en tarball zstd pour la GPL, livré avec la
   release.

Le superviseur `podroid-uml.c` est compilé dans la même image, en statique,
cible `aarch64-linux-android26`, `-Wl,-z,max-page-size=16384`. Le script
`build-all.sh` vérifie ensuite l'alignement 16K de chaque bibliothèque native
produite (`verify_16kb_align`, lecture des en-têtes ELF).

Points notables pour Ruraam-UML :

- La provenance est propre : commit épinglé, patchs versionnés dans le dépôt,
  tarball de sources correspondant au binaire. C'est le niveau d'exigence que
  nous nous imposons déjà ; rien à y redire.
- Le build UML tourne en CI sur runner x86 (cross-compilation NDK), séparé du
  build invité sur runner arm64 natif. Même découpage que nos workflows.
- Aucune assertion d'empreinte du noyau produit ni de reproductibilité bit à
  bit n'est revendiquée ; la tarball GPL fait foi pour les sources, pas pour
  l'identité du binaire.

## 3. Patch 1 — `memfd-physmem.patch`

### 3.1 Mécanisme

Le patch touche `arch/um/os-Linux/mem.c`, fonction `create_tmp_file()` qui crée
le fichier adossant la mémoire physique invitée. Avant le chemin historique
(fichier temporaire dans `TMPDIR`), il tente :

```c
fd = getenv("UML_PHYSMEM_FILE") ? -1 :
        syscall(__NR_memfd_create, "uml-physmem", 1 /* MFD_CLOEXEC */);
if (fd >= 0) {
        if (ftruncate(fd, len) < 0) { perror(...); exit(1); }
        os_info("Guest memory backed by memfd\n");
        return fd;
}
```

Le commentaire du patch donne la raison, et elle est spécifique à Android : un
fichier dans le répertoire de données de l'application est adossé à la flash,
donc la RAM invitée finit écrite sur le stockage par le writeback, et l'exécution
depuis ce fichier repose sur une exception SELinux auditée pour
`app_data_file`. Un memfd est de la mémoire partagée (shmem, famille tmpfs) :
pas de writeback flash, pas d'exception SELinux à invoquer pour mapper en
exécution.

La variable d'environnement `UML_PHYSMEM_FILE`, si elle est présente, désactive
le memfd et retombe sur le chemin historique.

### 3.2 Ce que ça vaut

- **Convergence indépendante** : podos, étudié le 2026-12-26, prévoit aussi un
  repli memfd quand tmpfs est en `noexec`. Deux projets sans rapport arrivent à
  la même conclusion pour des raisons voisines : la physmem UML ne doit pas être
  un fichier ordinaire sur le stockage de l'hôte. C'est un signal fort.
- **Sobriété** : éviter le writeback de plusieurs Gio de RAM invitée vers la
  flash, c'est exactement notre philosophie — le calcul (et ici l'écriture)
  qu'on n'a pas besoin d'effectuer. Usure flash, latence et consommation en
  moins, sans rien demander à l'invité.
- **Taille** : une vingtaine de lignes, un seul fichier, repli propre si
  `memfd_create` échoue. Le risque d'intégration est faible.

### 3.3 Limites et défauts du patch tel quel

- Le commentaire le dit lui-même : c'est un « Spike ». Aucune mesure publiée
  n'isole son effet ; les gains de boot et de `npm install` de Podroid sont
  ceux du backend UML entier contre QEMU, pas du memfd.
- Le repli ne couvre que l'échec de `memfd_create`. Si `ftruncate` échoue
  (mémoire insuffisante, limite), le noyau sort en erreur au lieu de retomber
  sur le fichier temporaire. Un échec transitoire devient un échec de boot.
- `getenv("UML_PHYSMEM_FILE")` teste la présence, pas le contenu : une variable
  vide désactive aussi le memfd. Sémantique à clarifier si on reprend l'idée.
- Pas de `MFD_ALLOW_SEALING` ni de scellement : rien n'empêche un processus
  ayant le descripteur de tronquer la physmem. Le descripteur reste dans le
  processus noyau UML et ses enfants ; le risque est borné mais le durcissement
  est gratuit.
- `MFD_CLOEXEC` : le descripteur ne survit pas à un `execve`. Le stub SKAS est
  exécuté par le noyau ; il faut vérifier, sur notre arbre, que le stub n'a pas
  besoin d'hériter ce descripteur tel quel (ou que le noyau le duplique sans
  CLOEXEC là où il le faut). Podroid fonctionne sur ses deux téléphones de
  test, donc le chemin est viable sur cette base, mais c'est un point à
  prouver chez nous, pas à supposer.
- Arbitrage mémoire : une physmem fichier sur flash est récupérable par
  writeback sous pression mémoire ; une physmem memfd est de la RAM (éventuellement
  compressée par le zram de l'hôte si Android l'utilise pour shmem). Sous
  pression, l'hôte tuera plutôt l'application (LMK) que d'écrire la RAM invitée
  sur flash. Pour un invité de 2 à 4 Gio sur un téléphone, c'est probablement
  le bon arbitrage — un invité dont la RAM part en writeback est de toute façon
  inutilisable — mais c'est un choix à assumer et à mesurer, pas un détail.
- Le filtre seccomp de l'application Android hôte doit autoriser
  `memfd_create` ; c'est le cas en général, à vérifier sur nos builds.

### 3.4 Transposition Ruraam

Question préalable, à trancher en lecture seule chez nous (lot P0) : comment la
physmem est-elle adossée aujourd'hui dans DebAI-Launcher et APKarchy ? Si
`TMPDIR` pointe dans le répertoire de données de l'application, nous payons le
writeback et l'exception SELinux que Podroid évite. Si nous sommes déjà sur
tmpfs ou memfd par un autre chemin, le patch est sans objet et il faut le
documenter.

Si le constat confirme le fichier sur flash, le lot de portage est petit :
patch adapté (repli aussi sur échec de `ftruncate`, journalisation de la raison
du repli, scellement optionnel), puis mesure A/B sur S24+ à noyau par ailleurs
identique : temps de boot, fork+exec (notre goulot dominant mesuré à 3,3× contre
PRoot), écriture invitée avec fsync, octets de writeback hôte
(`/proc/vmstat`), comportement sous pression mémoire, arrêt propre. Aucune
promesse de gain avant ces chiffres.

## 4. Patch 2 — `hostfs-confine.patch`

### 4.1 Mécanisme

Le patch touche `fs/hostfs/hostfs_kern.c` et ajoute une règle fail-closed :

- les données de montage hostfs ne peuvent nommer que la racine déclarée par
  `hostfs=` sur la ligne de commande du noyau : chaîne vide ou `/` (slashs
  multiples tolérés) ; tout sous-chemin, `..` compris, est refusé en `EPERM` ;
- le contrôle est appliqué à l'analyse du paramètre et à la validation ;
- si aucune racine `hostfs=` n'a été déclarée au boot, tout montage hostfs est
  refusé.

La raison donnée : un sous-chemin serait résolu par l'hôte, qui suit `..` et
tout lien symbolique hôte que l'invité aurait planté sous la racine. Autrement
dit, sans ce patch, un root invité peut monter `hostfs=../../..` et sortir du
répertoire partagé vers tout ce que l'application Android peut lire.

### 4.2 Ce que ça vaut

- C'est un vrai trou fermé : hostfs est historiquement l'interface la moins
  isolée d'UML, et le montage de sous-chemin est le vecteur d'évasion le plus
  direct. Le correctif est petit, fail-closed, et cohérent avec notre règle :
  l'absence de déclaration vaut refus, pas accès large.
- Le refus total sans `hostfs=` au boot est la bonne sémantique pour un noyau
  consommé par des applications : le partage est une décision de l'hôte au
  lancement, pas une capacité permanente de l'invité.

### 4.3 Limites — confinement incomplet, à ne pas survendre

- Le patch confine le **chemin de montage**, pas la **traversée dans le
  montage**. hostfs résout les noms côté hôte ; un lien symbolique présent dans
  le répertoire partagé et pointant à l'extérieur reste, à notre connaissance
  du code hostfs amont, suivi par l'hôte. Partager le dossier Downloads, comme
  le fait Podroid, expose donc encore ce que les liens symboliques de Downloads
  désignent. Podroid le reconnaît d'ailleurs : sa documentation dit que le
  backend UML n'est pas un bac à sable de sécurité.
- Les liens physiques (hardlinks) plantés ou présents sous la racine posent la
  même question et ne sont pas traités.
- Rupture fonctionnelle assumée : tout montage légitime de sous-répertoire est
  refusé. Chez nous, il faut inventorier les montages hostfs réels (DebAI,
  APKarchy : répertoire hostfs exigé vide au démarrage, staging de fichiers
  comme le probe Wayland) et vérifier qu'ils montent bien la racine elle-même,
  sinon le patch casse un usage existant.
- Une seule racine globale (`root_ino`) : pas de partage de plusieurs
  répertoires distincts avec des droits différents. Pour nos usages actuels
  c'est suffisant, mais ce n'est pas un modèle multi-partages.

### 4.4 Transposition Ruraam

Candidate directe, à condition de l'accompagner de tests d'évasion qui
documentent honnêtement ce qui reste ouvert : montage `""`, `/`, `sous-chemin`,
`../`, `//etc`, absence de `hostfs=`, lien symbolique interne pointant dehors,
lien physique. Le résultat attendu n'est pas « hostfs est sûr » mais une carte
précise : ce vecteur est fermé, ceux-ci restent ouverts et bornent ce qu'on
peut partager. C'est la distinction déclaré / démontré / testé que nous
appliquons partout.

## 5. Configuration : fragments et assertion d'options critiques

### 5.1 Fragments

- `podroid-parity.config` : parité avec leur noyau QEMU/AVF, moins les pilotes
  matériel hôte impossibles sous UML. SquashFS zstd + xattr, FUSE, zram lz4,
  cpusets, PSI, `BLK_CGROUP_IOCOST`, VLAN, FAT/exFAT/NTFS3/UDF, IPVS et ses
  matchs. C'est une config « conteneurs d'abord » (Podman/Docker/LXC, swarm).
- `podroid-uml-extra.config` : ce que leur spike UML a trouvé manquant —
  configfs, hostfs, `NFT_COMPAT`, macvlan, cible CHECKSUM, diagnostics de
  sockets (unix/packet/netlink), `CHECKPOINT_RESTORE`.
- `netfilter.config` : bridge VLAN filtering, matchs comment/mark, REDIRECT,
  `NET_SCH_FQ_CODEL`, tables bridge/netdev, connlimit — le nécessaire netavark.

Lecture Ruraam : plusieurs options recoupent nos K2/K3 (namespaces, cgroups,
SquashFS, OverlayFS, FUSE pour ULPM), d'autres sont de la masse inutile pour
nous (NTFS3, UDF, IPVS) et `CHECKPOINT_RESTORE` élargit la surface d'attaque
sans bénéfice démontré chez nous. La sobriété commande de ne pas importer leur
config, mais de comparer ligne à ligne avec K3-4/K5 pour repérer ce qui nous
manquerait réellement (par exemple les diagnostics de sockets ou
`EXT4_FS_SECURITY`, qu'ils jugent critique). Une ligne est dupliquée dans leur
fragment parité (`CONFIG_ZRAM_DEF_COMP_LZ4` deux fois) : hygiène de config
perfectible, sans conséquence.

### 5.2 Assertion d'options critiques

`critical-options.txt` liste les options qui doivent valoir `=y` dans le
`.config` final de chaque variante : `UML_NET_VECTOR`, `BLK_DEV_UBD`,
`SQUASHFS_ZSTD`, `SQUASHFS_XATTR`, `OVERLAY_FS`, `EXT4_FS_SECURITY`, `HOSTFS`,
`CGROUPS`, `NETFILTER_XT_MATCH_COMMENT`, `NFT_COMPAT`, `CONFIGFS_FS`,
`SECCOMP`, plus la taille de page. Le commentaire dit pourquoi : une
rétrogradation silencieuse par Kconfig (dépendance non satisfaite) livrerait
sinon un noyau incapable de faire tourner l'invité, sans que rien ne casse en
CI.

C'est, à nos yeux, la meilleure idée bon marché de l'ensemble. Nous avons déjà
la discipline des diffs de config entre variantes (K2→K3, K3→K4 relus ligne à
ligne) ; il nous manque l'assertion automatique qui transforme « on a relu » en
« la CI refuse ». Transposition : une liste par variante Ruraam-UML (K3-4/K5 et
successeurs), vérifiée dans le workflow de build, échec franc si une option
critique n'est pas `=y`. Aucun risque matériel, bénéfice immédiat contre une
classe d'erreurs que nous avons déjà rencontrée sous d'autres formes
(assertions de workflow APKarchy découvertes une par run le 2026-12-27).

## 6. Variantes 4K/16K et alignement du stub

Podroid construit le noyau et le stub en deux tailles de page. Leur
commentaire : une page invitée est un `mmap()` hôte, elle ne peut pas être plus
petite que la page hôte ; les appareils Android 15+ peuvent avoir des noyaux
hôte en pages de 16 Ko. Sur hôte 4K, la variante 16K ne coûte, disent-ils,
rien (une page invitée vaut quatre pages hôte).

Le stub est lié avec `-n` (pas d'alignement de page), donc son `p_align` vaut 8
et `-z max-page-size` est sans effet. Leur script réécrit le champ `p_align`
des segments `PT_LOAD` à 16384 en Python, après avoir vérifié que
`vaddr - offset` est congru à 0 modulo 16384. Argument : le stub est exécuté
par le noyau à une adresse fixe `ET_EXEC`, jamais `dlopen`é, la disposition ne
change pas, seule la métadonnée monte, et le contrôle d'empaquetage 16K passe.

Comparaison avec notre correctif APKarchy du 2026-12-24 : nous avons retiré
`-Wl,-n`, conservé `--no-rosegment` et forcé
`-z,max-page-size=16384 -z,common-page-size=16384` dans le Makefile SKAS, mais
uniquement par patch du workflow, ce qui reste fragile et à rendre durable côté
Ruraam-UML.

Lecture critique :

- Notre approche corrige la cause à l'édition de liens ; la leur corrige la
  métadonnée après coup. La leur est astucieuse et vérifie la congruence avant
  de réécrire, mais elle repose sur l'hypothèse que ni le chargeur ELF du noyau
  hôte ni Android ne se soucient de `p_align` pour ce binaire exécuté, pas
  chargé comme bibliothèque.
- Surtout : leur documentation dit que le backend UML n'a **pas encore été
  testé sur les appareils à pages de 16 Ko**. La variante 16K et le
  `p_align` réécrit sont donc, à ce jour, une préparation non qualifiée là où
  elle compte. À classer « déclaré », pas « démontré ».
- Livrer deux noyaux double la taille embarquée (~8–9 Mio par noyau chez nous)
  et la surface de qualification. Sur le S24+ (hôte 4K), seule la variante 4K
  sert. La question multi-appareils se posera pour Ruraam-UML comme produit
  indépendant, pas pour nos consommateurs actuels.
- Le risque R5 connu chez nous (page invitée 16K contre userspace Arch 4K,
  Omamobile-UML/APKarchy) n'est pas résolu par le fait de livrer les deux
  variantes : sur un hôte 16K, l'invité 16K impose un userspace qui tolère les
  pages de 16 Ko. Alpine/musl et Kali/glibc arm64 le tolèrent en général ;
  Arch ARM64 reste à prouver.

À retenir : rendre notre correctif d'alignement durable dans Ruraam-UML plutôt
que d'adopter la réécriture de `p_align` ; garder l'idée des deux variantes en
réserve produit, avec qualification 16K réelle le jour où un appareil concerné
est entre nos mains.

## 7. Superviseur `podroid-uml.c`

Ce n'est pas un patch noyau, mais c'est la pièce d'intégration la plus
instructive. Un seul programme C statique, lancé à la place de QEMU, qui
présente à l'application Android exactement les mêmes sockets Unix que le
backend QEMU : console série, terminal, canal de contrôle (redimensionnement),
pont hôte, et le socket QMP de QEMU.

### 7.1 Réseau : QEMU sans invité comme routeur SLIRP

Le superviseur lance QEMU en `-M none -nodefaults`, sans aucun invité, juste
un hub reliant le netdev `user` (SLIRP) à un netdev `dgram` sur descripteur.
Côté UML, `vec0:transport=fd` échange une trame Ethernet par datagramme, même
cadrage. Résultat : adresses, redirections de ports TCP/UDP et SSH se comportent
comme sur le backend QEMU, et le code Android de redirection (QMP) est partagé
sans modification. L'interface invitée s'appelle `vec0` au lieu d'`eth0`.

Pour Ruraam : le transport vectoriel sur descripteur est une voie propre pour
le réseau UML sans TAP ni root. En revanche, embarquer tout QEMU pour sa seule
pile SLIRP est lourd ; une bibliothèque SLIRP autonome ou notre chemin réseau
actuel, mesurés, décideraient. À garder comme référence d'architecture, pas à
copier tel quel. Licence GPLv2 de Podroid : réutilisation de code soumise à
GPL, réimplémentation des concepts libre.

### 7.2 Canaux et non-blocage de l'invité

Quatre canaux par paires de sockets : `con0` (console, lecture seule côté
client) et `ssl0..ssl2` (terminal, contrôle, pont hôte) passés au noyau en
`fd:`. Chaque socket n'accepte qu'un client à la fois, les suivants attendent
dans le backlog comme un chardev QEMU `server,nowait`. Sans client, la console
conserve les derniers 64 Kio dans un anneau et les remet au prochain client ;
les autres canaux jettent la sortie, comme QEMU. L'invité ne bloque jamais sur
un client absent. Détails soignés : bind sous nom temporaire puis renommage une
fois en écoute (pas de `ECONNREFUSED` pour un client qui voit le fichier),
backoff d'une seconde sur échec d'`accept()` pour ne pas boucler à vide sur
`EMFILE`.

Défauts : la copie dans l'anneau se fait octet par octet (console seulement,
mais c'est du gaspillage évitable), un seul tampon d'entrée de 16 Kio par
canal, et l'`umid` fixe `podroid` interdit deux instances simultanées.

### 7.3 Cycle de vie et arrêt propre

C'est la partie qui nous parle le plus, au vu de l'écart ouvert DebAI-Launcher
(UML bloqué en « Arrêt en cours », pas de voie de retour PRoot dans l'UI,
correctif proposé : chien de garde d'arrêt ~60 s). Le superviseur Podroid :

- réinitialise les signaux (un processus d'application Android transmet
  SIGTERM/SIGQUIT/SIGUSR1/SIGPIPE bloqués ; `exec` conserve masque et
  dispositions ignorées) ;
- se déclare sous-récolteur (`PR_SET_CHILD_SUBREAPER`) pour récupérer les
  processus invités orphelins si le noyau meurt d'abord ;
- fait du noyau le chef de son groupe de processus, en exploitant le fait que
  le `setsid()` de démarrage d'UML échoue pour un chef de groupe, ce qui garde
  noyau et processus invités dans le groupe que `kill(-pid)` atteint ;
- pose `PR_SET_PDEATHSIG=SIGKILL` sur ses enfants ;
- sur SIGTERM/SIGINT/SIGHUP, envoie la commande mconsole `cad` (l'invité lance
  `/sbin/poweroff`), attend jusqu'à 60 s, puis SIGKILL du groupe, récolté en
  boucle en réémettant le kill tant qu'un enfant non récolté existe — ce qui
  évite de tuer un groupe dont le numéro aurait été recyclé ;
- nettoie le répertoire umid (un pid file périmé dont le pid a été réutilisé
  ferait refuser l'umid et déplacerait le socket mconsole) et les sockets ;
- distingue les causes de sortie : code du noyau, ou 75 (`EX_TEMPFAIL`) si le
  routeur QEMU est mort pendant que le noyau allait bien — avec le raffinement
  qu'un noyau en panique signale son propre groupe et peut tuer le routeur en
  premier, auquel cas le code du noyau fait foi ;
- draine les derniers octets de console (fin de poweroff ou de panique) vers un
  client connecté avant de fermer.

À noter aussi, en négatif : une variable d'environnement de debug
(`PODROID_UML_SECCOMP`) installe un filtre seccomp brut lu depuis un fichier
avant tout fork. Utile pour leurs essais, dangereux si l'environnement est
contrôlé par autre chose que l'application ; à ne pas reprendre sous cette
forme.

Transposition : ces motifs — mconsole `cad`, délai de grâce borné, kill de
groupe récolté, sous-récolteur, distinction des causes de sortie, anneau de
console — forment le cahier des charges d'un arrêt UML fiable côté DebAI et
APKarchy, à réimplémenter dans notre superviseur plutôt qu'à importer. C'est
un lot d'architecture, pas un patch.

## 8. Test de compatibilité et repli automatique

Au premier démarrage avec UML sélectionné, Podroid lance un test de
compatibilité de quelques secondes à une minute. S'il échoue, ou si UML plante
ou ne finit pas de démarrer en 120 s, UML est désactivé pour cet appareil, la
VM démarre sur le backend qu'Auto aurait choisi, l'utilisateur est notifié, et
les réglages montrent la raison avec un bouton « Try UML again ». L'échec
mémorisé est effacé après une mise à jour de l'application ou d'Android. Le
disque invité est le même sur tous les backends : le repli ne perd rien.

Limite franche de leur test : il inclut une résolution DNS, donc un téléphone
hors ligne échoue le test et perd UML à tort. Un test de compatibilité ne
devrait dépendre que de ce qu'il prétend tester.

Pour Ruraam, le motif rejoint notre contrainte dure : PRoot indispensable au
quotidien, UML uniquement sur demande explicite, retour PRoot toujours
possible. Un probe de compatibilité borné avant d'engager la session de
l'utilisateur, échec mémorisé avec raison visible, réessai explicite : c'est la
forme produit de notre discipline de portes. À concevoir chez nous, sans le
défaut DNS.

## 9. Mesures publiées et leur portée

Podroid publie des mesures UML contre QEMU, médianes de trois runs, même disque,
4 vCPU, 2 Gio de RAM :

- Nothing Phone (1), Android 15, sans AVF : boot 33–41 s → 13–18 s (~2,5×),
  `npm install express` cache chaud 49,5 → 24,8 s (2,0×), cache froid
  70,7 → 34,5 s, boucle CPU Node 18,8 → 4,7 s (4,0×), `docker run` avec boucle
  shell 19,7 → 7,4 s (2,7×), `apk add nodejs npm` 21,2 → 12,4 s,
  `npm --version` 7,3 → 4,6 s, et `docker run --rm alpine true` (démarrage de
  conteneur seul) 7,6 → 8,2 s, aucun gain.
- Pixel 10 Pro XL, Android 17 : `npm install express` chaud QEMU 25,7 s,
  UML 20,6 s, AVF 1,9 s ; boot 44 / 36 / 10 s. AVF est ~10× plus rapide que les
  deux autres ; sur téléphone rapide, l'écart UML/QEMU se resserre.

Portée, sans enjoliver :

- Deux téléphones, invité Alpine/musl, pas de Samsung, pas de Debian ni Arch,
  pas de Kali. Rien n'est transférable tel quel au S24+.
- Le gain est là où le code calcule ; il disparaît là où l'on crée des
  processus. C'est cohérent avec notre mesure Backend19 : fork+exec 3,3× plus
  lent sous UML que sous PRoot, goulot dominant. Podroid ne résout pas ce
  problème, il le contourne par comparaison à QEMU émulé.
- Aucune mesure d'énergie, de thermique, de mémoire hôte ni de writeback ;
  l'effet propre du memfd n'est pas isolé.
- UML testé sur deux téléphones ; 16K et Android 8–11 non testés, dit par eux.

## 10. Ce que Podroid n'a pas, et que nous avons ou visons

- Pas de correction de comptabilité CPU : notre K1bis et la dette K1ter restent
  sans équivalent chez eux.
- Pas de graphique Wayland natif : bureau X11 via VNC, encodage Raw non
  compressé, sessions Wayland non rendues. Notre fondation VirtIO UML +
  vhost-user vise autre chose.
- Pas de retour de RAM à Android (page_reporting, `um_host_free` de podos),
  pas de pool de stubs ni de hand-off seccomp optimisé.
- Pas d'isolation revendiquée en UML, processus invités exposés au
  phantom-process killer Android 12+ (documenté honnêtement, contournement par
  réglage développeur ou commandes ADB).
- Arrêt invité lent (15–30 s annoncés) malgré le superviseur soigné.

Autrement dit : Podroid valide, sur la même base que nous, qu'un produit grand
public peut proposer UML en opt-in avec repli. Il ne déplace pas notre
frontière technique ; il nous donne des pièces d'intégration et deux patchs.

## 11. Lots proposés, dans l'ordre, aucun lancé

Chaque lot attend un GO distinct de Rom. L'ordre tient compte de la charte
Ruraam-UML (reproduire fidèlement K3-4 puis K5 avant toute optimisation) et du
chantier APKarchy en cours (qualification du lot 2 transport sur appareil) :
rien ici ne doit passer devant ces portes.

- **P0 — Inventaire chez nous (lecture seule).** Comment la physmem est-elle
  adossée dans DebAI-Launcher et APKarchy (`TMPDIR`, fichier sur flash ou
  non) ? Quels montages hostfs réels, avec quelles données de montage ? Quel
  chemin d'arrêt UML exact, et où il peut rester bloqué ? Livrable : note
  courte, aucun code. C'est le préalable qui décide si P1 et P2 sont des
  correctifs ou des non-sujets.
- **P1 — Assertion d'options critiques en CI.** Liste par variante et contrôle
  dans le workflow de build Ruraam-UML, échec franc. Petit, sans risque
  matériel, protège toutes les variantes futures.
- **P2 — memfd-physmem mesuré.** Si P0 confirme le fichier sur flash : patch
  adapté (repli complet, journalisation, scellement), mesure A/B S24+ selon le
  protocole de la section 3.4, verdict Go/No-Go sur chiffres.
- **P3 — hostfs-confine et carte d'évasion.** Patch repris, tests des vecteurs
  de la section 4.4, documentation de ce qui reste ouvert (liens symboliques,
  liens physiques). Ne pas annoncer hostfs comme sûr au-delà de ce qui est
  démontré.
- **P4 — Arrêt UML fiable (motifs du superviseur).** Conception puis
  implémentation chez nous : mconsole `cad`, grâce bornée, kill de groupe
  récolté, sous-récolteur, causes de sortie distinguées, anneau de console,
  retour PRoot visible dans DebAI-Launcher. À coordonner avec le correctif
  d'arrêt déjà proposé, pas en doublon.

En réserve, sans lot : transport vectoriel + routeur SLIRP, double variante
4K/16K (qualification 16K réelle requise), probe de compatibilité produit
(sans dépendance DNS), fragments de config conteneurs au-delà de nos besoins.

## 12. Recommandation

GO P0 seul pour commencer : c'est de la lecture, il tranche la valeur réelle de
P2 et P3, et il ne perturbe ni APKarchy ni la reproduction K3-4/K5. P1 peut
suivre immédiatement après, indépendamment. Le reste attend les chiffres de P0
et les portes en cours.

Ce document ne lance rien. Il est poussé sur la branche `docs/audits-muse` de
Ruraam/Ruraam-UML, à côté de l'étude podos, pour ne pas perdre l'analyse.
