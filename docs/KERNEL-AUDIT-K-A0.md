# Audit K-A0 du noyau UML ARM64

**Projet** : Ruraam-UML  
**Lot** : K-A0 — audit du noyau, inventaire technique et préparation des benchmarks  
**Branche** : `audit/kernel-uml` (depuis `main`, charte au commit `289f276`)  
**Date** : 2026-12-22  
**Livrable unique** : ce rapport. Aucun code, configuration, patch ou binaire n'a été modifié dans Ruraam-UML ni dans DebAI-Launcher.

## Légende des preuves

| Étiquette | Sens |
|---|---|
| **MESURÉ** | chiffre produit par une campagne sur l'appareil de référence, déjà publié dans une source citée ; non re-mesuré ici. |
| **VÉRIFIÉ DANS LE CODE** | constaté directement dans un fichier source, une configuration ou un binaire, avec la référence indiquée. |
| **DOCUMENTÉ EN AMONT** | fourni par la documentation d'origine (amont Linux/UML, README du projet amont, charte Ruraam-UML) sans re-vérification indépendante dans ce lot. |
| **HYPOTHÈSE** | explication plausible et argumentée, non démontrée. |
| **NON VÉRIFIÉ** | information absente, inaccessible ou hors du périmètre de ce lot ; à obtenir en K-A1 ou lors d'une campagne matérielle. |

Les numéros de ligne sont ceux de l'arbre amont épinglé `32e5e10b8` (`/root/work/kernel-src/linux-um-arm64`) ou des fichiers DebAI-Launcher à la branche indiquée.

## Avancement de ce rapport

Ordre de priorité du lot : inventaire/provenance, plan K-A1, processus/appels système, indépendance/portabilité, puis le reste.

| Section | État |
|---|---|
| §4 Inventaire et provenance | **traité** pour K2/K3/K4 ; **partiel** pour K5 (commande de compilation et binaire final absents des sources locales) |
| §12 Plan de reproduction K-A1 | **traité** |
| §5 Processus et appels système | **traité** au niveau du code et des chemins ; la décomposition chiffrée par étape reste à instrumenter en K-A2 |
| §10 Indépendance et portabilité | **traité** |
| §6 Mémoire/CPU/SMP/stockage/réseau | **traité** par mécanismes de code et état des mesures ; comparaisons alternatives à mesurer |
| §7 Sobriété/compilation/sécurité | **partiel** : revue ciblée, pas de balance option par option |
| §8 Benchmarks à préparer | **traité** comme protocole |
| §9 Énergie mobile | **traité** comme protocole, rien de mesuré |
| §11 Dépôt et backlog | **traité** |

Aucune mesure nouvelle n'a été faite sur le S24+ dans ce lot. Les sections qui en dépendent le disent explicitement. Je ne présente donc pas ce rapport comme un audit « complet » au sens de la charte : les priorités 1 à 4 sont traitées en profondeur à partir du code et des documents disponibles, et je reste honnêtement partiel là où il manque des artefacts ou des campagnes.

---

## 1. Positionnement

Rappel de la charte lue au commit `289f276` (`README.md`, `README.fr.md`, `ROADMAP.md`, `UPSTREAM.md`) :

- Ruraam-UML est un projet **indépendant** : noyau Linux UML ARM64 en espace utilisateur pour tout développeur qui veut exécuter Linux sur Android, sans root, sans KVM, sans modification de l'hôte. DebAI Direct et DebAI Launcher sont ses **premiers utilisateurs**, pas sa définition **DOCUMENTÉ EN AMONT** (`README.md`, section « An independent project »).
- Objectifs : indépendance des distributions, ARM64 multidistribution, logiciels Linux standards sans recompilation, performances par watt, faible empreinte mémoire, faible latence d'appels système, stockage et réseau optimisés, VirtIO modulaire et optionnel, portabilité Exynos/Snapdragon/MediaTek/Tensor étudiée progressivement **DOCUMENTÉ EN AMONT**.
- Philosophie : aucune optimisation sans mesure comparative préalable ; aucun gain au détriment de la sécurité, de l'intégrité des données ou de la compatibilité **DOCUMENTÉ EN AMONT**.
- Le consommateur épingle une version exacte par hash ; aucune entrée spécifique à une application ne vit dans le noyau **DOCUMENTÉ EN AMONT** (`README.md`, « Consumer contract »).

Ce rapport respecte ce cadre : il propose, il ne modifie rien, et il ne transforme jamais une hypothèse en fait.

## 2. Contexte figé et état vérifié

| Élément | État dans ce lot |
|---|---|
| K3-4 référence produit (SMP 1/2/4 vCPU, `seccomp=on` indispensable au SMP, ptrace plafonné à 1 vCPU, `PREEMPT_VOLUNTARY`, `HZ=100`) | **VÉRIFIÉ DANS LE CODE** : configuration K3 et sources §5 ; **MESURÉ** dans `docs/BACKEND19.md` |
| K2 secours à préserver | **VÉRIFIÉ DANS LE CODE** : `K2.config`, binaire `a86117a0…` |
| K5 expérimental graphique, VirtIO UML et vhost-user, transport debai-wl, sans DRM/GPU/audio | **VÉRIFIÉ DANS LE CODE** : `kernel-k5/.config`, patch `debai-wl-g1.patch` ; **NON VÉRIFIÉ** sur matériel |
| G2 en cours dans une autre session | **NON PERTURBÉ** : aucune commande n'a été écrite dans l'arbre G2/K5, aucune branche change. Seules des lectures git et un diff temporaire dans `/tmp/opencode` ont été faits. |
| G1 documentaire : 610 Mio/s lecture, 410 Mio/s écriture, 57,14 Mio/s ancien transport, latence médiane 199 µs, p95 343 µs, p99 467 µs, 10 000 échantillons, pages invitées 16 Kio, K5 +4 symboles et +5 056 octets | **DOCUMENTÉ EN AMONT** : chiffres de la charte, à rattacher à `docs/WAYLAND-G1.md` de la branche spike. Transport expérimental seulement, pas une preuve graphique de bout en bout. |
| Dettes K1/K1bis, K1ter, fork+exec ≈3,3×, CPU mono-vCPU, porte 0 des six étapes | **DOCUMENTÉ EN AMONT** (`docs/BACKEND19.md`, `ROADMAP.md`) ; fork+exec est **MESURÉ** dans BACKEND19, avec la variance décrite §5.5 |

Aucun de ces éléments n'est contredit par les sources examinées. Là où les documents internes donnent un chiffre, je le cite ; là où ils ne donnent qu'une intention, je le dis.

## 3. Isolation et méthode

Ce qui a été fait :

- lecture seule de `/root/DebAI-Launcher` (`git status`, `git log`, `git show`) sans changer sa branche ni ses fichiers ;
- clones isolés dans `/root/work` : `ruraam-uml` (dépôt de travail, seule destination des écritures) et `launcher-audit` (lecture des branches distantes, y compris `feat/linux-runtime-experimental` et `feat/debai-direct-spike`) ;
- lecture des arbres de noyau locaux : `kernel-src/linux-um-arm64` (amont épinglé), `kernel-k5` (worktree K5), `bkernel-uml` (archive K2/K3/K4), `upstream-uml` (binaires amont précompilés) ;
- aucune installation d'APK, aucun benchmark, aucun test matériel, aucune modification des réglages Android, aucun arrêt de processus PRoot/OpenCode/backend/G2.

Ce qui n'a pas été fait, et pourquoi : la reproduction d'un build et toute campagne S24+ sont interdites par le lot K-A0 ; elles sont décrites en §12 et §8.

---

## 4. Inventaire et provenance (priorité 1)

### 4.1 Base amont commune

| Champ | Valeur | Preuve |
|---|---|---|
| Dépôt amont | `https://github.com/zalexdev/linux-um-arm64` | `origin` de l'arbre local ; `UPSTREAM.md` de la charte |
| Branche amont | `um-arm64` | `git ls-remote` |
| Commit épinglé | `32e5e10b81d8882bdaf77b71e4106a941840c750` | `git rev-parse HEAD` ; `git ls-remote` du 2026-12-22 donne le même HEAD |
| Date du commit | 2026-10-17 14:59:30 +0200, auteur Oleksii Zakharov | `git log -1` |
| Version Linux | 7.2.0-rc4 (`VERSION=7`, `PATCHLEVEL=2`, `SUBLEVEL=0`, `EXTRAVERSION=-rc4`) | `Makefile:1-5` |
| Sous-architecture | `ARCH=um SUBARCH=arm64` | workflows de build ; `arch/um` |
| Licence | GPL-2.0 (noyau), patches/configs sous la même licence, scripts/docs MIT selon la charte | `README.md` de la charte ; en-têtes SPDX des fichiers |

L'arbre local est superficiel (`--filter=blob:none`, un seul commit visible), donc le nombre de commits de la branche au-dessus de 7.2-rc4 n'a pas été recompté ici. `docs/UML-ARM64-AUDIT.md` (DebAI-Launcher) parle de « 38 commits on top » : **DOCUMENTÉ EN AMONT**, non revérifié.

### 4.2 Tableau de synthèse des noyaux

| | **K2** (secours) | **K3-4** (référence) | **K4** (archivé) | **K5** (expérimental graphique) |
|---|---|---|---|---|
| Rôle | secours, UP | référence produit SMP | expérimental PREEMPT, écarté | expérimental VirtIO/debai-wl |
| Source | 32e5e10b8 | 32e5e10b8 | 32e5e10b8 | 32e5e10b8 |
| Patch local | `cpu-accounting-k1bis.patch` `56f5393b…` | idem | idem | idem + `debai-wl-g1.patch` `e4e96137…` |
| Config SHA-256 | `3f427187…be51` | `6cb0aed8…1ddb` | `65c8ad7e…0292` | `0469b721…9519` |
| Noyau SHA-256 | `a86117a0…21ca` | `63a15406…a0c9` | `9db92703…0176` | **aucun binaire final enregistré** ; `vmlinux` `5efea46a…1fb8` |
| Taille noyau | 8 561 600 o | 9 169 320 o | 9 234 856 o | `vmlinux` 104 344 512 o (avec debug) |
| Pages invitées | 16 Kio | 16 Kio | 16 Kio | 16 Kio |
| SMP / NR_CPUS | non / 1 | oui / 4 | oui / 4 | oui / 4 |
| Préemption | `PREEMPT_VOLUNTARY` | `PREEMPT_VOLUNTARY` | `PREEMPT` | `PREEMPT_VOLUNTARY` |
| HZ | 100 | 100 | 100 | 100 |
| SECCOMP | oui | oui | oui | oui |
| VirtIO graphique | non | non | non | `VIRTIO_UML=y`, `VIRTIO_DEBAI_WL=y` |
| Toolchain | NDK 27, clang 18.0.1 | NDK 27, clang 18.0.1 | NDK 27, clang 18.0.1 | **clang Debian 19.1.7**, LLD 19.1.7 |
| Verdict | secours | référence | écarté par mesure | en cours G2 |

### 4.3 Détail par noyau

#### K2

- **Identité** : `variant: K2`, source `32e5e10b`, patch K1bis `56f5393b`, binaire `a86117a0…` (8 561 600 o), config `3f427187…` ; run CI `50645294221` **VÉRIFIÉ DANS LE CODE** (`bkernel-uml/kernels/K2/provenance-K2.txt`) ; mesures de qualification **MESURÉES** dans BACKEND19.
- **Configuration** : 1 771 lignes, `SMP` absent, `NR_CPUS=1`, `PREEMPT_VOLUNTARY`, `HZ=100`, `SECCOMP=y`, `SECCOMP_FILTER=y`, `UML_NET_VECTOR=y`, `IPV6=y`, `BLK_DEV_UBD=y`, `HOSTFS=y`, `FUSE_FS=y`, `SQUASHFS=y`, `OVERLAY_FS=y`, `CGROUPS/MEMCG/CGROUP_PIDS=y`, `USER_NS=y`, `PAGE_SIZE_16KB=y`, `STATIC_LINK=y`, `LD_SCRIPT_STATIC=y`, `DEBUG_INFO=y` **VÉRIFIÉ DANS LE CODE** (`K2.config`).
- **Rôle** : secours conservé ; validé sur les namespaces, bubblewrap, seccomp, cgroups (sauf cpuset), SquashFS/loop, OverlayFS, FUSE, ULPM **MESURÉ** (BACKEND19).

#### K3-4

- **Identité** : config `6cb0aed8…`, binaire `63a15406…` (9 169 320 o), run `50672677900` **VÉRIFIÉ DANS LE CODE** (`bkernel-uml/kernels/K3/provenance-K3.txt`) ; commit DebAI `6382f826` **DOCUMENTÉ** (BACKEND19).
- **Configuration** : 1 791 lignes. Par rapport à K2, 46 entrées changent, toutes conséquences de `SMP` : `TREE_RCU`/`TREE_SRCU`, `QUEUED_SPINLOCKS`, `QUEUED_RWLOCKS`, spin-on-owner, `CONTEXT_TRACKING`, `CPU_ISOLATION`, `UNION_FIND`, `RPS/XPS/RFS_ACCEL/NET_FLOW_LIMIT`, `CPUSETS` ; disparition de `SUSPEND`, `SUSPEND_FREEZER`, `PM_SLEEP`, `ARCH_SUSPEND_POSSIBLE`, `FORCE_NR_CPUS`, `FW_CACHE`, `NEED_PER_CPU_KM` **VÉRIFIÉ DANS LE CODE** (diff K2→K3, 46 lignes).
- **Ce que SMP impose** : `UML_TIME_TRAVEL_SUPPORT` dépend de `!SMP` (désactivé), la suspension UML aussi, et le mode ptrace plafonne à un vCPU **VÉRIFIÉ DANS LE CODE** (`arch/um/os-Linux/start_up.c:1049-1064`).
- **Qualification** : 1/2/4 vCPU stables sur trois cycles ; `nproc` et `/proc/cpuinfo` cohérents ; aucun panic/oops ; ULPM PASS ; cpuset absent malgré `CONFIG_CPUSETS=y` (cause non déterminée) **MESURÉ** (BACKEND19).

#### K4

- **Identité** : config `65c8ad7e…`, binaire `9db92703…` (9 234 856 o), run `50696293432` **VÉRIFIÉ DANS LE CODE**.
- **Écart** : `PREEMPT` complet à la place de `PREEMPT_VOLUNTARY`, 13 entrées de configuration **VÉRIFIÉ DANS LE CODE** (diff K3→K4).
- **Verdict** : écarté après mesure (aucun gain de latence médiane, dégradation de +40 à +70 % sur les commandes courtes sous charge, fork+exec +43 à +94 %, écriture +112 %) **MESURÉ** (BACKEND19). Il reste archivé comme référence expérimentale.

#### K5

- **Identité** : arbre `kernel-k5` à `32e5e10b8` plus quatre fichiers modifiés (`drivers/virtio/Kconfig`, `drivers/virtio/Makefile`, `drivers/virtio/virtio_debai_wl.c`, `include/uapi/linux/debai_wl.h`), diff identique octet pour octet au patch `patches/uml/debai-wl-g1.patch` de la branche `feat/debai-direct-spike` **VÉRIFIÉ DANS LE CODE** (SHA-256 des deux diffs : `e4e96137…a91d`).
- **Config** : `0469b721…`, 1 800 lignes, 486 options `=y`, 0 `=m`, 681 non réglées. Par rapport à K3 : 28 entrées, dont le toolchain, `VIRTIO_UML`, `VIRTIO_ANCHOR`, `VIRTIO`, `VIRTIO_DEBAI_WL`, et **`INIT_STACK_ALL_ZERO` remplacé par `INIT_STACK_NONE`** **VÉRIFIÉ DANS LE CODE** (diff K3→K5).
- **Binôme construit** : `vmlinux` `5efea46a…` de 104 344 512 o, avec debug, `text 6 823 604 / data 1 564 816 / bss 629 004` ; **aucun `linux` strippé final n'est présent** dans l'arbre. La commande exacte de compilation n'est pas enregistrée. `file` annonce « for Android 30, built by NDK r27 » alors que `CONFIG_CC_VERSION_TEXT` dit « Debian clang version 19.1.7 » : provenance **ambiguë**, à trancher en K-A1 en reconstruisant avec le NDK **VÉRIFIÉ DANS LE CODE** (`kernel-k5/.config`, `strings vmlinux`).
- **Limite honnête** : K5 n'a **pas** de provenance complète (pas de manifeste, pas de hash de binaire final, pas de commande). C'est le principal trou d'inventaire du lot.

### 4.4 ELF et empreinte mémoire

| Noyau | Type | Entrée | Segments LOAD | Alignement | `text` | `data` | `bss` | Fichier |
|---|---|---|---|---|---|---|---|---|
| K2 | `ET_EXEC`, AArch64, statique, strippé | `0x6002c000` | 1 (RWE) | `0x10000` | 6 462 560 | 1 505 528 | 416 008 | 8 561 600 |
| K3 | idem | `0x60030000` | 1 (RWE) | `0x10000` | 6 823 768 | 1 573 344 | 629 004 | 9 169 320 |
| K4 | idem | `0x60030000` | 1 (RWE) | `0x10000` | 6 878 616 | 1 591 168 | 629 004 | 9 234 856 |
| K5 (`vmlinux`) | `ET_EXEC`, AArch64, statique, debug non strippé | `0x60030000` | 1 (RWE) | `0x10000` | 6 823 604 | 1 564 816 | 629 004 | 104 344 512 |

**VÉRIFIÉ DANS LE CODE** (`readelf`, `size`). K2/K3/K4 sont `ET_EXEC`, sans `PT_INTERP`, sans `NEEDED` : exécutables directs, conformes à l'exigence Android/bionic. Un seul segment LOAD de fichier, RWE, aligné 64 Kio : compatible avec les hôtes à pages 16 Kio. La `bss` est faible devant la RAM invitée (`mem=`), qui domine l'empreinte à l'exécution.

### 4.5 Chaîne de compilation et options

**VÉRIFIÉ DANS LE CODE** (provenance K2/K3/K4 et `.github/workflows/uml-kernel-variant.yml`) :

- Android NDK **27.0.12077973** ;
- clang Android **18.0.1** (build `12027248`, `r522817`), **LLD 18.0.1**, GNU Make 4.4.1 ;
- cible `aarch64-linux-android30`, `LLVM=1`, `HOSTCC=clang`, `HOSTCXX=clang++` ;
- wrapper `clang-no-pie` : pour tout ce qui n'est ni `-c`, `-E`, `-S`, `-M`, `-MM`, ajoute `-no-pie` à l'édition de liens ;
- `KBUILD_LDFLAGS=-z norelro` ;
- base : `defconfig` puis `STATIC_LINK=y`, `UML_NET_VECTOR=y`, `IPV6=y` ;
- `llvm-strip` sur `linux` avant calcul du hash ; contrôles `ET_EXEC`, pas de `PT_INTERP`, pas de `NEEDED`.

**Génération de `libuml.so`** : ce n'est pas une bibliothèque partagée. Le workflow d'empaquetage copie `linux` en `app/src/main/jniLibs/arm64-v8a/libuml.so` et `stub_exe-bionic` en `libumlstub.so`, puis `chmod 755` **VÉRIFIÉ DANS LE CODE** (`.github/workflows/uml-probe-apk.yml:263-271`). Android extrait ces fichiers dans `nativeLibraryDir`, seul endroit d'où le processus peut les exécuter sous SELinux ; `UmlKernel.kt:37` exécute `libuml.so` comme programme, avec `stub_exe=` pointant `libumlstub.so`.

**K5** : clang Debian 19.1.7, LLD 19.1.7, construit hors NDK **VÉRIFIÉ DANS LE CODE** (`CONFIG_CC_VERSION_TEXT`). Ce n'est pas le toolchain Android ; le binaire n'est donc pas représentatif du livrable Android. À refaire au NDK en K-A1.

### 4.6 Patches locaux, un par un

| Patch | SHA-256 | Taille | Fichiers | Origine | Objectif | Risques | Nécessité actuelle | Upstream |
|---|---|---|---|---|---|---|---|---|
| `cpu-accounting.patch` (K1) | `87afbb30…7648` | 26 lignes | `arch/um/kernel/time.c` | Ruraam (adaptation d'un correctif amont RFC de Thomas Weißschuh selon BACKEND19) | marquer `is_user` quand un tick tombe pendant l'invité | approximatif : `is_user=true` dès qu'un mm existe | **non** : remplacé par K1bis | non |
| `cpu-accounting-k1bis.patch` (K1bis) | `56f5393b…fc40` | 93 lignes | `processor-generic.h`, `skas.h`, `kernel/skas/process.c`, `kernel/time.c`, `os-Linux/skas/process.c` | Ruraam | drapeau par tâche `in_guest_user`, posé autour des deux attentes du stub | ajoute un champ à `thread_struct` ; le tick est un signal hôte livré tardivement, le biais user/sys demeure ; K1ter reste dû | oui pour K2/K3-4, mais **limitation documentée** | non |
| `debai-wl-g1.patch` (K5) | `e4e96137…a91d` | +545 lignes | `drivers/virtio/Kconfig`, `Makefile`, `virtio_debai_wl.c` (484 l.), `include/uapi/linux/debai_wl.h` (53 l.) | DebAI | slots de mémoire partagée et messages virtqueue entre backend Android et invité | ABI instable, ID virtio non enregistré, cycle de vie perfectible (§7.3) | expérimental K5 seulement | non en l'état |

**VÉRIFIÉ DANS LE CODE** (`bkernel-uml/patches/uml/*.patch`, `debai-wl-g1.patch`).

K1bis n'est pas une correction propre du problème de comptabilité : c'est un contournement par tâche. La mesure K1bis montre que le temps CPU **total** est fiable mais que la répartition user/sys reste dominée par user (~90 % sur les charges d'appels système) **MESURÉ** (BACKEND19). Il ne faut donc pas l'utiliser comme preuve de performance user/sys.

### 4.7 Différences avec l'amont

- L'amont épinglé est le HEAD courant de `um-arm64` au 2026-12-22 : **aucun commit amont plus récent à examiner** à cette date **VÉRIFIÉ DANS LE CODE** (`git ls-remote`).
- Les seuls écarts locaux de K2/K3/K4 vis-à-vis de `32e5e10b8` sont `cpu-accounting-k1bis.patch` et des options de configuration. Aucun autre patch n'est présent dans l'archive de référence **VÉRIFIÉ DANS LE CODE** (`bkernel-uml/patches/uml` ne contient que deux fichiers).
- Le correctif de comptabilité CPU de l'amont n'est **pas** intégré : `um_timer()` ne positionne pas `regs->regs.is_user` avant le handler de tick **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/time.c:863-881`, contexte du patch).
- K5 ajoute le transport debai-wl ; c'est un ajout propriétaire au projet, pas une évolution amont.

### 4.8 Reproductibilité et sommes de contrôle

**Ce qui existe** : SHA-256 des noyaux K2/K3/K4, des configs, des patches ; SHA-256 de la config K5 et de son `vmlinux` ; provenance CI des runs K2/K3/K4.

**Ce qui manque** : manifeste unique par variante, versions figées des outils hôtes (`flex`, `bison`, `bc`, `libssl`, `libelf`, `dwarves`, `cpio`, `gcc-aarch64-linux-gnu`), hash de `stub_exe`, hash de l'APK, et surtout une **reconstruction comparée**.

**État démontré** : les builds ne sont pas bit-reproductibles en l'état. Le numéro de version intégré contient l'horodatage (`#1 SMP Sun Dec 20 20:03:47 UTC 2026` dans le binaire K3) **VÉRIFIÉ DANS LE CODE** (`strings`). BACKEND19 documente déjà qu'un rebuild K3 dans l'APK de qualification donne `1f9743fc…` au lieu de `63a15406…`, à taille et configuration identiques, et conclut que la reproductibilité se juge sur la provenance et la configuration, pas sur les bits **MESURÉ/DOCUMENTÉ**. K-A1 doit soit normaliser l'horodatage, soit accepter une équivalence fonctionnelle (§12).

---

## 5. Processus et appels système (priorité du chantier)

### 5.1 Modèle d'exécution

Le code utilisateur de l'invité s'exécute en instructions ARM64 natives sur le CPU réel ; UML est un noyau hôte qui émule les appels système et la MMU de l'invité **DOCUMENTÉ EN AMONT** (`docs/UML-ARM64-AUDIT.md`) et cohérent avec `arch/um`. Il n'y a ni KVM ni hyperviseur.

Chaque `mm` invité possède un **stub** : un petit processus hôte (le binaire `stub_exe`, embarqué ou fourni par `stub_exe=`) qui tient l'espace d'adresses invité et rend la main au noyau UML par un protocole dédié **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/skas/mmu.c:43-100`, `arch/um/os-Linux/skas/process.c:422-616`).

### 5.2 Interception SECCOMP (chemin rapide)

Chaîne vérifiée dans le code :

1. Le stub installe un filtre seccomp BPF `SECCOMP_SET_MODE_FILTER` avec `SECCOMP_FILTER_FLAG_TSYNC` **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/skas/stub_exe.c:150-237`).
2. Le filtre n'autorise que : `futex`, `recvmsg`, `close`, `mmap` (numéro stub), `munmap`, le numéro TLS (inactif sur arm64), `rt_sigreturn` ; il vérifie aussi que le PC de l'instruction piégée est bien sur la page de code du stub, et tue le processus si l'architecture ne correspond pas **VÉRIFIÉ DANS LE CODE** (`stub_exe.c:150-230`).
3. Un appel système invité non autorisé déclenche `SIGSYS`. `stub_signal_interrupt()` sauve l'état ARM64 manquant du mcontext, publie `signal`, les offsets et l'état, puis passe la main au noyau **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/skas/stub.c:94-125`).
4. La poignée de main est un mot futex : `FUTEX_IN_CHILD`/`FUTEX_IN_KERN`, bit waiter, échange en release, lecture en acquire, attente `FUTEX_WAIT` avec valeur attendue re-lue **VÉRIFIÉ DANS LE CODE** (`stub.c:127-180`, `arch/um/include/shared/skas/stub-futex.h:36-110`).
5. Le noyau attend dans `wait_stub_done_seccomp()`, fait le même spin borné puis le même `FUTEX_WAIT`, et récupère les FDs de mmap/munmap par `SCM_RIGHTS` sur une socket **VÉRIFIÉ DANS LE CODE** (`arch/um/os-Linux/skas/process.c:161-328`).
6. `handle_syscall()` traite ensuite l'appel : `syscall_trace_enter`, `secure_computing` (seccomp de l'invité), table `sys_call_table`, `syscall_trace_leave` **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/skas/syscall.c:31-97`).

Le spin d'attente est adaptatif et borné par défaut à **10 µs** (`seccomp_spin_us`, `SECCOMP_SPIN_DEFAULT_US`) avec un budget en temps réel (compteur ARM64 à taux constant), un streak de succès et un backoff **VÉRIFIÉ DANS LE CODE** (`arch/um/os-Linux/skas/process.c:124-159`, `stub-futex.h:30-33,50-78`). Le commentaire du code cite un aller-retour seccomp mesuré à 22 µs.

**Limite de sécurité assumée par l'amont** : la documentation de `seccomp=` dit explicitement que le filtre n'est « pas encore assez restrictif pour empêcher l'espace utilisateur de lire et écrire toute la mémoire physique » et qu'il faut l'utiliser « seulement avec un espace utilisateur de confiance » **VÉRIFIÉ DANS LE CODE** (`arch/um/os-Linux/start_up.c:902-915`). C'est capital : SECCOMP est plus rapide, pas isolant.

### 5.3 Mode ptrace (secours)

Sans `PTRACE_SYSEMU` (ou si seccomp n'est pas disponible), UML utilise `PTRACE_SYSCALL` et annule l'appel à l'arrêt d'entrée, avec substitution de numéro d'appel si l'hôte refuse l'annulation ; sur arm64 il peut aussi faire un pas de plus pour lire un registre caché à l'arrêt d'appel système **VÉRIFIÉ DANS LE CODE** (`arch/um/os-Linux/skas/process.c:887-1084`). Ce mode est plafonné à **1 vCPU** avec un message explicite **VÉRIFIÉ DANS LE CODE** (`start_up.c:1049-1064`).

Conséquence pour K3-4 : `seccomp=on` n'est pas une préférence, c'est la condition du SMP. L'application transmet `seccomp=on` et `ncpus=` séparément ; `effectiveUmlCpus()` ramène à 1 si seccomp est faux **VÉRIFIÉ DANS LE CODE** (`UmlRuntime.kt:13`).

### 5.4 Changements de contexte et SMP

- Un vCPU UML est un **thread pthread** de l'hôte **VÉRIFIÉ DANS LE CODE** (`arch/um/os-Linux/smp.c:8-76`).
- Les IPI passent par `pthread_sigqueue(cpu_threads[cpu], IPI_SIGNAL, value)` **VÉRIFIÉ DANS LE CODE** (`os-Linux/smp.c:92-97`).
- L'accès au stub d'un même `mm` est sérialisé par un **turnstile** (mutex par mm) **VÉRIFIÉ DANS LE CODE** (`kernel/skas/mmu.c:26-40`).
- L'ordonnanceur invité s'exécute dans le noyau UML, sur des threads hôtes ordonnancés par Android. Le noyau ne fixe pas l'affinité ; il laisse l'hôte placer les threads **VÉRIFIÉ DANS LE CODE** (aucun appel d'affinité dans `smp.c`).

### 5.5 fork, vfork, clone, execve, threads

**Ce que fait le noyau** :

- `copy_thread()` : pour un fork utilisateur, copie les registres, met le retour à 0 et choisit `fork_handler` ; pour un thread noyau, choisit `new_thread_handler` **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/process.c:146-186`).
- Un `fork` invité crée une **tâche UML** et un nouveau `mm` ; `init_new_context()` alloue la pile de stub data et appelle `start_userspace()` **VÉRIFIÉ DANS LE CODE** (`mmu.c:43-100`).
- `start_userspace()` fait `clone(CLONE_VFORK | CLONE_VM | SIGCHLD)` puis `execveat` du stub **VÉRIFIÉ DANS LE CODE** (`os-Linux/skas/process.c:640-756`).
- À l'`execve`, l'ancien `mm` est détruit et un nouveau stub est lancé. Le commentaire de `destroy_context()` dit que ce chemin « runs twice for every guest execve » et explique que tuer un stub est bon marché mais l'attendre ne l'est pas **VÉRIFIÉ DANS LE CODE** (`mmu.c:125-180`, en particulier 147-160).
- `vfork`/`clone(CLONE_VM)` ne dupliquent pas le `mm` : pas de nouveau stub à ce titre. `posix_spawn` utilise selon le cas `vfork`/`clone` puis `execve` ; le coût est donc celui du chemin `clone` + `execve` de l'invité, plus l'interception de chaque appel système du chemin.
- `clone3`, `wait4`, `waitpid`, threads (`clone` avec `CLONE_THREAD`) sont des appels génériques du noyau Linux invité, interceptés comme les autres **DOCUMENTÉ EN AMONT** ; aucun chemin spécifique UML contradictoire n'a été trouvé.

**Ce qui est réellement mesuré** : 100 fork+exec en invité UML :

| Source | PRoot | UML | Rapport |
|---|---|---|---|
| Premier audit (`docs/BACKEND19.md`, lot 3) | 1 254 ms | 4 183 ms | **3,3×** |
| Audit approfondi, 3 tours | 0,29 s | non reproduit ce jour-là (harnais tué) | — |
| Qualification K2/K3-4 (BACKEND19) | non comparé | K2 0,667 s ; K3-1 1,092 s ; K3-2 0,978 s ; K3-4 0,861 s | K3-4 ≈ +29 % vs K2 |

**MESURÉ**, mais ces séries ne sont pas directement superposables : harnais, charges hôte et vCPU diffèrent, et la variance est explicitement décrite comme dominante. Le « 3,3× » de la roadmap est un ordre de grandeur d'un premier audit, pas une constante.

**Décomposition demandée par le lot** : seule la structure du code est connue, pas la part de chaque étape. Le tableau ci-dessous liste les étapes réellement présentes dans le code, et ce qu'on peut en dire sans mesure :

| Étape sur fork+exec | Preuve | Part du coût |
|---|---|---|
| création du processus hôte | `clone(CLONE_VFORK|CLONE_VM)` dans `start_userspace` | non quantifiée |
| initialisation du contexte UML | `init_new_context` : pile stub data, `start_userspace`, `unmap` | non quantifiée |
| tables mémoire et duplication des mappings | `copy_mm` générique + `init_new_context` ; COW pour fork | non quantifiée |
| stub et poignée de main | `execveat`, `wait_stub_done_seccomp`, futex spin/wait | non quantifiée |
| synchronisation | futex aller-retour, waiter bit, turnstile | non quantifiée ; le code cite 22 µs par aller-retour seccomp |
| chargement ELF | générique Linux, dans le contexte invité | non quantifiée |
| réveils et changements de contexte | vCPU threads, IPI, `schedule()` | non quantifiée |
| coût spécifique SMP | K3-1 vs K2 (BACKEND19) | **MESURÉ** : +33 % à +104 % en mono-vCPU |

**Conclusion honnête** : le goulot dominant est documenté comme fork+exec, mais sa **décomposition chiffrée n'existe pas**. K-A2 doit l'instrumenter (trace kernel hôte, comptage des `clone`/`execve`/futex par opération) avant toute optimisation. Toute affirmation du type « X % vient du stub » sans trace serait une invention.

### 5.6 vDSO ARM64

**VÉRIFIÉ DANS LE CODE** : `arch/um` n'implémente pas de vDSO (aucune référence vDSO dans son Kconfig ni dans ses sources ; `K3.config` ne contient aucune entrée `VDSO`). Conséquence : `clock_gettime`, `gettimeofday`, `time` passent par l'interception complète comme des appels système normaux. C'est un coût structurel pour chaque lecture d'horloge des applications, et un candidat sérieux à l'inventaire K-A2. Je ne prétends pas qu'un vDSO soit trivial à ajouter : l'ABI ARM64 du vDSO, la page vvar et l'horloge invité/hôte doivent être correctes, ce qui est un vrai chantier.

### 5.7 Opérations demandées : disponibilité et usage

| Opération | Disponibilité | Usage UML / remarque |
|---|---|---|
| `fork`, `vfork`, `clone`, `clone3` | génériques | interception ; `copy_thread` et `init_new_context` pour un nouveau mm |
| `execve`, `execveat` | génériques | `destroy_context` + nouveau stub ; `execveat` est aussi utilisé par UML pour lancer le stub |
| `posix_spawn` | glibc (cas `vfork`/`clone` + `execve`) | aucun chemin spécial UML |
| threads | génériques | un vCPU = pthread hôte ; les threads invités sont des tâches UML |
| `wait`, `waitpid` | génériques | utilisés par le reaper de stubs (`mm_sigchld_irq`) |
| `openat`, `stat`/`statx`, `read`, `write` | génériques | chemin syscall complet ; coût dominé par l'interception, pas par le disque pour les petits fichiers |
| `mmap`, `munmap`, `mprotect` | génériques | `mmap`/`munmap` du stub passent par la file de syscalls stub + FDs ; `mprotect` reste côté noyau UML |
| `gettimeofday`, `clock_gettime` | génériques | **pas de vDSO** (§5.6) |
| `getpid` | générique | `os_getpid()` utilise `syscall(__NR_getpid)` pour contourner le cache TLS de glibc (commentaire `arch/um/os-Linux/process.c:80-84`) |
| signaux | génériques | `SIGSYS` est le piège seccomp ; `SIGALRM` est le tick ; `SIGCHLD` réveille le reaper ; `SIGSEGV` porte les faultinfo |
| futex | générique invité | utilisé aussi par la poignée de main stub/noyau hôte |

### 5.8 Réductions de coût possibles, sans affaiblir les protections

Toutes sont des propositions, aucune n'est appliquée :

1. **Session shell persistante côté application** pour éviter un fork+exec invité par commande. C'est le levier le plus direct sur les usages réels (Bash, catalogue, widgets), et il est déjà proposé dans BACKEND19. Risque : isolation entre commandes à préserver.
2. **Regrouper les commandes** (catalogue `.desktop`, icônes, listes de fichiers) : moins de processus invités par opération.
3. **Ajuster `seccomp_spin=` par mesure** : la valeur par défaut de 10 µs est un compromis documenté, pas un optimum démontré sur Exynos.
4. **Réduire les réveils inutiles** du vCPU inactif (§6.2), à mesurer avant de toucher.
5. **Étudier un vDSO ARM64** : gain structurel sur les horloges, mais gros risque et forte complexité ; à classer « recherche ».
6. **Éviter les doubles destructions de contexte** à l'`execve` si la mesure montre qu'elles pèsent : c'est un changement délicat, à valider par les tests G2/K3.

Aucune de ces réductions ne doit toucher au filtre seccomp, au spin borné ou aux protections mémoire.

---

## 6. Mémoire, CPU/SMP, stockage, réseau

### 6.1 Mémoire

**Mécanismes vérifiés** :

- La RAM physique UML est un **fichier temporaire non lié** créé dans `TMPDIR` (ou `/tmp`), étendu à la taille demandée, puis `mmap` `MAP_SHARED | MAP_FIXED` à une adresse réservée **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/physmem.c:51-91`, `arch/um/os-Linux/mem.c:77-121,128-213`, `arch/um/os-Linux/process.c:87-104`).
- L'application fixe `TMPDIR` au répertoire `tmp` de son répertoire d'exécution UML, qui est un répertoire de données Android, et non tmpfs **VÉRIFIÉ DANS LE CODE** (`UmlKernel.kt:80-84` ; `choose_tempdir()` avertit justement si le répertoire n'est pas sur tmpfs, `mem.c:121`). L'hôte peut donc écrire la RAM invitée dans le stockage de l'application : c'est une **HYPOTHÈSE** de pression mémoire et d'écritures à mesurer, pas un fait.
- `MADV_REMOVE` est utilisé pour rendre de la mémoire (mconsole / `os_drop_memory`) **VÉRIFIÉ DANS LE CODE** (`os-Linux/process.c:128-134`).
- Le prefault est un fault-around adaptatif : fenêtre par défaut de 32 pages, soit 512 Kio à 16 Kio, rampe `0,4,16,32` pages, seulement pour les VMA anonymes, PTE absent et sans userfaultfd **VÉRIFIÉ DANS LE CODE** (`arch/um/kernel/trap.c:145-200,285-380`). Le commentaire cite, sur Snapdragon 870 en invité 16 Kio, 1 492 Mio/s sans fenêtre, 2 495 Mio/s à 8 pages et 4 601 Mio/s à 32 pages, contre 3 222 Mio/s pour l'hôte **DOCUMENTÉ EN AMONT (commentaire de code)**.
- Taille de page invitée : **16 Kio** dans K2/K3/K4/K5 **VÉRIFIÉ DANS LE CODE** (`CONFIG_PAGE_SIZE_16KB=y`). La taille de page hôte n'est pas connue depuis ce proot ; `docs/UML-ARM64-AUDIT.md` donne 4 Kio pour le S24+ **DOCUMENTÉ EN AMONT**, et le code indique qu'une page invitée peut être plus grande que la page hôte mais jamais plus petite (`RUN.md` amont, `arch/um/Kconfig`).

**Ce qui manque** : défauts de page mineurs/majeurs par charge, mémoire résidente réelle, pression Android, comportement en arrière-plan. Ce sont des mesures K-A2/K-A5.

**Pistes** : comparer 4 Kio et 16 Kio invité **en compatibilité et faisabilité seulement** (le code est paramétrique ; l'image ext4 de test est créée en blocs de 4 Kio, `mkfs.ext4 -b 4096` dans le workflow, et le S24+ hôte est donné à 4 Kio par la doc) ; étudier un support `memfd` pour la RAM invitée au lieu d'un fichier dans les données de l'app ; mesurer le prefault par charge. Aucune modification en K-A0.

### 6.2 CPU et SMP

- vCPU = pthreads hôtes, IPI par `pthread_sigqueue` **VÉRIFIÉ DANS LE CODE** (§5.4).
- Sans `ncpus=`, UML prend `hôte - 1` vCPU, borné à `NR_CPUS` (`smp.c:239-250`). L'application, elle, envoie `ncpus=` explicitement (1/2/4, défaut 4) **VÉRIFIÉ DANS LE CODE** (`UmlRuntime.kt:9-12`, `UmlKernel.kt:48`).
- `PREEMPT_VOLUNTARY` et `HZ=100` sont conservés : K4 a montré que `PREEMPT` complet dégrade les charges courtes **MESURÉ** (BACKEND19). Rien ne démontre qu'il faille changer HZ.
- `NO_HZ`/tickless : UML garde un tick signal ; je n'ai pas trouvé de chemin tickless actif sous SMP **NON VÉRIFIÉ** au-delà de la configuration (`UML_TIME_TRAVEL_SUPPORT` impossible sous SMP).
- Efficacité mesurée : K3-1 est plus lent que K2 partout ; à 2 et 4 vCPU le mono-thread revient au niveau K2 et la charge parallèle s'améliore (1,58× vs K3-1 à 2 vCPU, 2,08× à 4 vCPU) **MESURÉ** (BACKEND19). La variance à 4 vCPU est élevée.
- Cœurs hétérogènes du S24+ (4×A520, 5×A720, 1×X4) : l'ordonnanceur Android place les threads ; le noyau ne fixe ni affinité ni fréquence **VÉRIFIÉ DANS LE CODE** (`smp.c`). Toute stratégie de placement serait une proposition à mesurer, dans les limites des cpusets autorisés, jamais une fréquence maximale permanente ni un contournement thermique.

### 6.3 Stockage

**Chemin UBD vérifié** : `blk-mq` → `ubd_queue_rq()` → construction d'un `io_thread_req` avec descripteurs pointant sur les bvecs → écriture du pointeur dans un pipe vers le thread d'E/S → `pread`/`pwrite` par segment, `fsync` pour les flush, discard/write-zeroes → pointeur de complétion renvoyé par le même pipe → IRQ → `blk_mq_end_request` **VÉRIFIÉ DANS LE CODE** (`arch/um/drivers/ubd_kern.c:1256-1310,1407-1545`).

**Conséquences** :

- un seul thread d'E/S traite le lot séquentiellement (`io_thread()` boucle sur les requêtes du lot) ; la profondeur de file utile est bornée par le pipe et ce traitement série ;
- pas de copie des données (les bvecs pointent le cache de pages invité), mais un aller-retour IPC par requête et par complétion ;
- le support COW existe, l'image peut être partagée (`shared`), read-only, sparse ; `fsync` est honoré pour les flush ;
- K3 n'a aucun VirtIO (`# CONFIG_VIRTIO_UML is not set`) ; K5 a `VIRTIO_UML=y` mais `# CONFIG_VIRTIO_BLK is not set` : le disque est UBD dans les deux cas **VÉRIFIÉ DANS LE CODE** (configs K3, K5).

**Comparaison théorique (aucune mesure)** : UBD actuel vs UBD avec traitement par lots/plusieurs files vs VirtIO-BLK (backend vhost-user ou autre) vs autre mécanisme compatible Android/Bionic sans root. `io_uring` n'est à étudier que si les restrictions seccomp d'Android et le noyau hôte l'autorisent : c'est **NON VÉRIFIÉ** sur le S24+ et cela ne doit pas être supposé.

Aspects à couvrir dans le protocole (aucun n'est mesuré ici) : chemin lecture/écriture complet synchrone et asynchrone, copies, ordonnancement, profondeur de files, regroupement, readahead, séquentiel/aléatoire, petits fichiers, `fsync`/`fdatasync`, journalisation ext4, interaction ext4 invité ↔ stockage Android, images sparse, fragmentation, amplification des écritures, énergie, erreurs et arrêt brutal. Toute suppression de barrière ext4, de synchronisation indispensable ou de journalisation est exclue sans analyse explicite des risques : les données utilisateur priment.

### 6.4 Réseau

**Mécanisme** : transport vectoriel UML (`UML_NET_VECTOR=y`) ; l'application lance `libumlrun.so` (superviseur) ou `libumnet.so`, avec `--passt libumpasst.so`, MAC `02:00:00:00:00:01`, IPv6 `fd00::2/64`, passerelle `fe80::1`, DNS fourni ou `none` **VÉRIFIÉ DANS LE CODE** (`UmlKernel.kt:62-74`). Le filtre BPF par MAC est dans `arch/um/drivers/vector_user.c:859-886`.

Le transport graphique `debai-wl` est indépendant du réseau invité et ne doit pas être mélangé aux mesures réseau.

**Comparaison proposée, à faire ailleurs** : transport vectoriel + passt contre VirtIO-NET + backend utilisateur, avec débit TCP/UDP, latence, MTU, coût CPU, IPv4/IPv6, DNS, changements de réseau Android, VPN. Aucune conclusion sans mesure.

---

## 7. Sobriété, compilation, sécurité

### 7.1 Options sans usage démontré

Revue ciblée, pas exhaustive. Classification :

| Catégorie | Options | Justification |
|---|---|---|
| Indispensable aujourd'hui | `SECCOMP`, `SECCOMP_FILTER`, `STATIC_LINK`, `LD_SCRIPT_STATIC`, `BLK_DEV_UBD`, `HOSTFS`, `UML_NET_VECTOR`, `IPV6` (réseau invité), `PAGE_SIZE_16KB` (état actuel), `SMP`, `NR_CPUS=4` | utilisées par le boot actuel et les usages Debian/ULPM **VÉRIFIÉ DANS LE CODE** |
| Recommandée | `PREEMPT_VOLUNTARY`, `HZ=100`, `CPUSETS` (malgré l'absence constatée du contrôleur) | K4 écarté par mesure ; cpuset reste un objectif cgroup **MESURÉ** |
| Facultative | `DEBUG_INFO`, `FRAME_POINTER`, `KALLSYMS` | diagnostic ; `DEBUG_INFO` augmente surtout le temps et l'espace de build, le binaire livré est strippé **VÉRIFIÉ DANS LE CODE** |
| Expérimentale | `VIRTIO_UML`, `VIRTIO_DEBAI_WL` | K5/G2 uniquement **VÉRIFIÉ DANS LE CODE** |
| Candidat au retrait | aucune option n'est démontrée inutile dans ce lot | ne rien désactiver sans mesure |

**K5** est un cas à part : il perd `INIT_STACK_ALL_ZERO` (durcissement contre les fuites de pile non initialisée) au profit de `INIT_STACK_NONE` **VÉRIFIÉ DANS LE CODE**. Ce n'est pas une optimisation mesurée ; c'est une régression de configuration à corriger ou à justifier explicitement en K-A1.

### 7.2 Compilation et taille

- Build actuel : `LLVM=1`, sans LTO, sans PGO, sans `-fuse-ld` explicite (LLVM=1 choisit LLD), cible Android 30, ISA générique (aucun `-march`).
- La **compatibilité** de `CONFIG_LTO_CLANG`/ThinLTO/PGO avec `ARCH=um SUBARCH=arm64` et bionic n'est pas démontrée : **NON VÉRIFIÉ**. Il faudrait un essai comparatif avant toute adoption.
- Distinguer : taille du fichier (8,5–9,2 Mio), sections réellement chargées (segment LOAD de même ordre), mémoire à l'exécution (dominée par `mem=`), taille de build avec debug (`vmlinux` 104 Mio).
- Pistes : LTO/ThinLTO, PGO, `--gc-sections`, réduction des dépendances, niveau ISA générique. Aucune ne doit être adoptée sans mesure du temps de démarrage, de la mémoire et des performances ; aucune ne doit retirer une protection (stack protector, init stack, etc.).

### 7.3 Sécurité défensive

| Sujet | Constat | Preuve |
|---|---|---|
| Frontière de confiance | UML est un noyau dans un processus ; ce n'est **pas** une frontière équivalente à une VM matérielle. Le filtre seccomp du stub n'empêche pas un espace utilisateur malveillant de lire/écrire toute la mémoire physique selon la doc amont. | **VÉRIFIÉ DANS LE CODE** (`start_up.c:902-915`) |
| SMP et stub | Le commentaire de `stub.c` avertit que l'analyse de sécurité « devra être plus soignée si le support SMP est ajouté » (pile préparée, autre thread modifiant la pile). K3-4 active SMP. | **VÉRIFIÉ DANS LE CODE** (`kernel/skas/stub.c:16-31`) |
| hostfs | Le chemin est préfixé par le répertoire partagé, mais les liens symboliques sont résolus par l'hôte et peuvent pointer hors de ce répertoire ; ce n'est pas un chroot. | **VÉRIFIÉ DANS LE CODE** (`fs/hostfs/hostfs_kern.c:96-121,139-178`) |
| Descripteurs | FDs passés au stub par `SCM_RIGHTS`, fermés après usage ; `close_range(...CLOEXEC)` avant l'exec du stub. | **VÉRIFIÉ DANS LE CODE** (`os-Linux/skas/process.c:381-420,457-470`) |
| Isolation mémoire hôte/invitée | L'invité voit la RAM qu'on lui mappe ; le stub partage la mémoire du noyau UML par conception. | **VÉRIFIÉ DANS LE CODE** (`physmem.c`, `mmu.c`) |
| Cycle de vie debai-wl | `debwl_remove()` libère `d` et les slots sans refcount ni synchronisation avec un `mmap`/`release` concurrent d'un fd encore ouvert ; `mmap` ne vérifie pas `removed`. Les stats ne sont pas toutes protégées par le verrou. | **VÉRIFIÉ DANS LE CODE** (`virtio_debai_wl.c:194-215,217-345,360-373,447-465`) |
| Échec du backend | Un timeout (`DEBWL_TIMEOUT = HZ`) marque `failed` définitivement : les appels suivants renvoient `-ENODEV`. | **VÉRIFIÉ DANS LE CODE** (`virtio_debai_wl.c:22-23,166-174`) |
| Quotas / nettoyage | Slots limités à 64 × 64 Mio par device ; libération à `release`/`remove`. Pas de limite globale par processus au-delà de l'ouverture unique (`0600`, un seul ouvert). | **VÉRIFIÉ DANS LE CODE** (`virtio_debai_wl.c:28-30,360-373`) |
| Restrictions Android | `stub_exe=` existe précisément parce qu'Android refuse l'exec d'un memfd/du tmpdir ; le commentaire cite SELinux `untrusted_app` et Android 16. | **VÉRIFIÉ DANS LE CODE** (`os-Linux/skas/process.c:500-522,716-734`) |

**Conclusion de sécurité** : le modèle UML n'offre pas l'isolation d'une VM matérielle. Les protections Android (sandbox d'application, SELinux, seccomp de l'hôte) restent la frontière réelle autour du processus ; le noyau UML doit être traité comme du code de confiance à l'intérieur de cette frontière. Aucun affaiblissement n'est proposé pour gagner des pourcentages.

---

## 8. Benchmarks à préparer (aucune exécution sur le téléphone)

### 8.1 Méthode commune

Protocole repris de `docs/BENCHMARKS.md` (DebAI-Launcher), qui l'a lui-même adopté de la méthode du harnais de l'auteur UML **DOCUMENTÉ EN AMONT** :

- conditions **alternées** ou randomisées entre variantes, jamais des blocs successifs ; médianes, jamais les moyennes ; au moins 7 tours par condition ;
- **validateur de calcul** : un benchmark purement arithmétique doit rester dans 5 % entre conditions, sinon la table entière est jetée (la machine a bougé, pas le moteur) ;
- **manifeste par run** : hash du binaire + `git HEAD`, hash de config, modèle/SoC, noyau hôte, taille de page, politiques cpufreq, batterie/charge, état thermique si lisible ; TSV brut conservé, tableaux dérivés du TSV seulement ;
- **dans le processus de l'application**, pas via `adb shell`, pour les chiffres de production ; `adb shell` seulement comme référence secondaire, jamais comparé directement ;
- honnêteté sur les pages : par page **et** par Mio ;
- pour chaque benchmark : objectif, commande exacte, dépendances, méthode, durée, répétitions, préchauffage, cache froid/chaud, températures initiale/finale, charge et alimentation, vCPU/RAM, tailles de pages, min/médiane/p95/p99, dispersion, seuil de régression justifié, limites, ce que la mesure démontre et ne démontre pas.

**Seuil de régression** : ne pas le fixer maintenant. Règle proposée : après la campagne de référence K-A2, seuil = `max(10 %, 3 × MAD)` par métrique, gelé dans le protocole avant toute optimisation. Tant que la variabilité n'est pas mesurée, aucun chiffre de gain n'est crédible.

### 8.2 Matrice des benchmarks à écrire

Priorité 1 — processus et appels système :

| ID | Objectif | Commande exacte (à figer) | Notes |
|---|---|---|---|
| P1 | création répétée | C `clone(CLONE_VM|CLONE_THREAD, …)` minimal × N ; la boucle shell `for i in $(seq N); do :; done` sert de témoin, pas de mesure de création | N à fixer, warmup 3, ≥20 runs |
| P2 | fork seul | C `fork(); _exit(0);` × N | distinguer du shell |
| P3 | fork+exec | C `fork(); execve("/bin/true")` × N, et `bash -c 'for … /bin/true'` | cœur du goulot mesuré |
| P4 | `/bin/true` | hyperfine ou boucle chronométrée | comparable PRoot |
| P5 | threads | C `pthread_create` × N, puis ping-pong futex | |
| P6 | appels simples | C `getpid`, `getppid`, `clock_gettime`, `openat`, `statx`, `read`, `write` | vDSO absent : `clock_gettime` compte |
| P7 | changements de contexte | `vmstat`/`/proc/stat` + charge de deux processus | |
| P8 | réveils futex | C deux threads, `FUTEX_WAKE` en boucle | |

Priorité 2 — mémoire : M1 allocation (`mmap` anon), M2 défauts de page (première touche), M3 première écriture, M4 lecture/écriture séquentielle, M5 `mmap`/`munmap`, M6 copie, M7 démarrage, M8 repos 60 s. Toujours par page et par Mio, avec la taille de page invitée du binaire.

Priorité 3 — CPU/SMP : C1 mono, C2 2 vCPU, C3 4 vCPU, C4 efficacité parallèle (`4 × sha256`), C5 contention, C6 charge soutenue, C7 thermique si lisible.

Priorité 4 — stockage/réseau : S1 petits fichiers, S2 aléatoire, S3 séquentiel, S4 latence `fsync`, S5 extraction d'archive, N1 débit TCP, N2 débit UDP, N3 latence locale, N4 coût CPU du transport.

Priorité 5 — usages réels : R1 démarrage jusqu'au shell, R2 arrêt propre, R3 commandes Bash répétées, R4 script à nombreux sous-processus, R5 `git status` sur dépôt local riche en fichiers, R6 démarrage Python, R7 démarrage Node.js, R8 démarrage OpenCode si installé, R9 compilation d'un petit projet, R10 APT local sans réseau, R11 opérations Debup/ULPM représentatives **sans modifier l'environnement de Rom**.

### 8.3 Fiches détaillées (modèle et exemples)

Chaque ID ci-dessus recevra sa fiche complète en K-A2. Modèle de fiche, avec trois exemples remplis pour montrer le niveau d'exigence :

#### P3 — fork+exec

- **Objectif** : coût complet d'une création de processus invité avec remplacement d'image.
- **Commande exacte** : programme C `forkexec N` : boucle `N` fois `pid = fork(); if (pid == 0) execve("/bin/true", argv, envp); waitpid(pid, …)`. Lancer `./forkexec 1000`.
- **Dépendances** : glibc de l'invité, `/bin/true` présent, harnais qui sait lancer le binaire dans l'invité.
- **Méthode** : mesurer le temps mural et le temps CPU total (`clock_gettime(CLOCK_MONOTONIC)` et `getrusage(RUSAGE_CHILDREN)`), 3 préchauffages de 100 itérations, 20 runs de 1 000.
- **Durée** : ~1 s par run sur UML, moins sur PRoot.
- **Cache** : chaud (binaire et `/bin/true` déjà lus) ; une série « froid » séparée après `echo 3 > drop_caches` si le noyau invité l'autorise.
- **Conditions** : vCPU 1/2/4, RAM 2 Gio, batterie > 50 % ou branchée, charge hôte notée, températures si lisibles (elles ne le sont pas depuis adb shell selon BACKEND19).
- **Pages** : hôte et invitée notées (16 Kio invitée dans K3-4).
- **Statistiques** : min, médiane, moyenne, p95, p99, MAD ; TSV brut conservé.
- **Seuil** : `max(10 %, 3 × MAD)` par métrique, gelé après K-A2.
- **Limites** : la boucle shell ajoute son propre fork ; toujours comparer le même harnais.
- **Démontre** : le coût de fork+exec dans les conditions données, par vCPU et par variante. **Ne démontre pas** la part de chaque étape (voir §5.5).

#### M2/M3 — défauts de page et première écriture

- **Objectif** : coût d'un défaut de page anonyme et du prefault.
- **Commande exacte** : C `touch SIZE STRIDE` : `mmap(NULL, SIZE, PROT_READ|PROT_WRITE, MAP_PRIVATE|MAP_ANONYMOUS)` puis écriture d'un octet tous les `STRIDE` octets ; lire `min_flt`/`maj_flt` de `/proc/self/stat` avant/après. `./touch 268435456 16384`.
- **Dépendances** : aucun outil externe ; le même binaire pour toutes les variantes.
- **Méthode** : nouveau mapping à chaque tour, 1 préchauffage, 10 tours, tailles 16/64/256 Mio, pas de page = taille invitée et pas de page fixé à 4 Kio pour la comparaison par page.
- **Statistiques et seuil** : comme P3, par page **et** par Mio.
- **Limites** : le prefault adaptatif détecte un flux séquentiel ; un accès aléatoire doit être mesuré séparément.
- **Démontre** : le débit de première touche et l'effet du prefault. **Ne démontre pas** le coût des défauts de page majeurs (fichier, swap), qui exigent un autre test.

#### S4 — latence `fsync`

- **Objectif** : coût d'une synchronisation durable sur l'image ext4 invitée.
- **Commande exacte** : C `fsyncbench N SIZE` : `open(O_CREAT|O_TRUNC)`, N fois `write(SIZE)` + `fsync()`, fermer ; N=200, SIZE=4 Kio. `./fsyncbench 200 4096`.
- **Dépendances** : image ext4 invitée montée en lecture-écriture, espace libre vérifié.
- **Méthode** : 1 préchauffage, 10 runs, alterner les variantes, noter la charge hôte.
- **Statistiques** : médiane, p95, p99, max ; le max importe pour un arrêt brutal.
- **Seuil** : comme P3, mais un seuil de régression plus strict sur p99 est justifié par les attentes d'intégrité.
- **Limites** : dépend du cache de l'hôte Android et de la fragmentation de l'image.
- **Démontre** : la latence de synchronisation vue par l'invité. **Ne démontre pas** la durabilité réelle après coupure d'alimentation (test séparé, avec image jetable seulement).

### 8.4 Comparaisons préparées

- **K3-4** (référence), **K5** (expérimental), futures variantes ;
- **Debian PRoot** quand le workload est comparable (le shell et les usages réels le sont ; les microbenchmarks noyau non) ;
- **Android natif** seulement pour les microbenchmarks réellement comparables (par exemple `getpid` natif statique), jamais pour comparer un invité Linux à l'UI Android.

Chaque tableau doit dire quelle comparaison est légitime et laquelle ne l'est pas.

---

## 9. Énergie mobile

Rien n'est mesuré ici. Le protocole réalisable sans root :

- repos, écran allumé puis éteint, arrière-plan, 10 minutes par état ;
- compilation d'un petit projet et opérations répétées (fork+exec, E/S) ;
- relever : temps mural, temps CPU total de l'invité (`/proc/stat` invité), ticks CPU Android des processus UML si accessibles, delta de batterie via `omalauncher battery`, températures seulement si `omalauncher`/Android les expose (BACKEND19 note qu'elles ne sont pas lisibles depuis adb shell) ;
- répéter en séries alternées, avec charge hôte contrôlée ;
- ne jamais convertir ces indicateurs en watts : ce sont des proxys (temps CPU, décharge, thermique).

Un gain de vitesse à consommation disproportionnée n'est pas une amélioration. Critère : comparer le travail accompli par unité de temps CPU et la décharge par tâche, à protocole identique.

---

## 10. Indépendance et portabilité (priorité 4)

### 10.1 Inventaire des couplages

| Couplage | Où | Classification | Commentaire |
|---|---|---|---|
| Aucun nom DebAI/omalauncher dans le noyau amont | `arch/um`, `fs/hostfs`, `drivers/virtio` | **générique** | **VÉRIFIÉ DANS LE CODE** (grep) |
| Transport `debai-wl` | `virtio_debai_wl.c`, `debai_wl.h` | **spécifique au consommateur / à généraliser ou sortir du noyau** | nom, ID virtio `0xDEBA1001`, ABI instable ; interface conservée pendant G2 |
| `stub_exe=` | command line de l'app | **spécifique Android**, générique comme mécanisme | nécessaire car Android refuse l'exec memfd/tmpdir |
| `static link`/`LD_SCRIPT_STATIC` | config | **spécifique bionic/Android** | exigence Android sans `ld-linux-aarch64.so.1` |
| Page invitée 16 Kio | config | **spécifique au choix actuel**, à étudier 4 Kio | le S24+ hôte serait 4 Kio **DOCUMENTÉ**, mais l'invité 16 Kio fonctionne |
| `init=/bin/sh`, `root=/dev/ubda`, `ubd0/1/2/3`, `hostfs=` | command line de l'app | **générique** (paramètres UML standard) | aucune hypothèse systemd ; Debian est le rootfs de référence |
| Namespaces, cgroups, FUSE, SquashFS, OverlayFS, loop | config K2/K3 | **générique** mais motivé par ULPM/Debup | pas propre à Debian : ce sont des fonctions Linux standard |
| Superviseur `umlrun`, `umnet`, `passt` | APK | **spécifique au consommateur** | applications séparées du noyau |
| `mem=` 256 Mio à 4 Gio, défaut 256 | app | **générique** | choix produit |
| `ncpus=`, `seccomp=on` | app | **générique** | sémantique UML |
| Aucune API Android dans le noyau | source | **générique** | le noyau est un binaire Linux ordinaire ; Android n'impose que le linkage bionic et les restrictions d'exec |

**VÉRIFIÉ DANS LE CODE** : le grep ne trouve ni `debai` ni `omalauncher` dans l'arbre amont ; seul le patch K5 introduit des noms DebAI. Aucun chemin codé en dur `/data/...`, `com.…` ou `dev.omalauncher` n'a été trouvé dans le noyau.

### 10.2 Contrat d'interface public actuel (pour un développeur tiers sans DebAI)

Aujourd'hui, l'interface réelle d'un consommateur est :

1. un binaire noyau UML ARM64 bionic/Android statique, renommé `libuml.so`, exécutable depuis `nativeLibraryDir` ;
2. un stub exécutable (`libumlstub.so`) fourni par `stub_exe=` ;
3. une ligne de commande UML : `mem=`, `stub_exe=`, `ubd0=`/`ubd0r=` (et `ubd1..3`), `root=/dev/ubda`, `rw`/`ro`, `init=`, `con=null`, `con0=fd:0,fd:1`, `hostfs=`, `ncpus=`, `seccomp=on`, `rootflags=` ;
4. le modèle de périphériques : UBD, réseau vectoriel (fd), console fd, hostfs, VirtIO optionnel (`VIRTIO_UML`, `debai-wl`) ;
5. l'ABI `debai-wl` (instable, version 1) ;
6. les conventions de sortie : `exit`, `panic=`, récupération ext4.

Ce contrat n'est pas encore versionné dans `docs/integration/` : c'est un manque à combler en K-A1, comme le demande la charte.

### 10.3 Compatibilité des distributions

Seule **Debian 13 ARM64** est validée sur le matériel de référence **DOCUMENTÉ EN AMONT** (charte). Ubuntu, Alpine, Arch Linux ARM et les autres ARM64 sont des objectifs : le noyau UML est un noyau Linux standard et devrait les héberger, mais aucune validation n'existe. Les fonctions nécessaires (ELF ARM64, ext4, tmpfs, proc/sysfs/devpts, namespaces) sont génériques ; rien n'est propre à Debian en dehors du rootfs de référence et des paquets superviseur/init (`.deb`) qui vivent dans l'application, pas dans le noyau. Aucune compatibilité n'est annoncée sans validation.

### 10.4 debai-wl pendant G2

Le nom et l'interface sont conservés pendant G2 ; la généralisation est étudiée plus tard, sans rupture ni modification concurrente **DOCUMENTÉ EN AMONT** (charte). Ce rapport ne touche ni au nom, ni à l'ABI, ni à la branche G2.

---

## 11. Dépôt et backlog

### 11.1 Organisation proposée du dépôt (rapport seulement)

```
README.md / README.fr.md           # charte, état, contrat consommateur
ROADMAP.md / UPSTREAM.md
configs/
  base.config                     # defconfig bionic + STATIC_LINK + UML_NET_VECTOR + IPV6
  fragments/minimal.config
  fragments/mobile.config
  fragments/virtio.config
  fragments/experimental.config
  K2.config K3.config K4.config K5.config
patches/uml/
  0001-cpu-accounting-k1bis.patch
  0002-debai-wl-g1.patch            # K5/G2 seulement, ABI instable
scripts/
  build-kernel.sh                 # source épinglée, patchs, config, NDK, hash
  build-stub.sh
  verify-provenance.sh
benchmarks/
  protocol.md  micro/  app/
tests/
  boot/  regression/
docs/
  KERNEL-AUDIT-K-A0.md  integration/
provenance/
  K2.json K3.json K4.json K5.json
```

Chaque patch garde un en-tête (origine, objectif, risque, candidat amont) ; chaque build produit un manifeste (base épinglée, patchs, config, toolchain, hash, taille, date, limitations).

### 11.2 Backlog priorisé en lots bornés

| Lot | Problème / preuve | Catégorie | Gain attendu (qualitatif) | Coût | Risque | Dépendances | Protocole de validation | Go/No-Go | Retour arrière |
|---|---|---|---|---|---|---|---|---|---|
| **K-A1** | Aucune reproduction depuis Ruraam-UML ; artefacts dispersés | build | base fiable avant toute optimisation | moyen | faible | aucun | §12 | binaire K3-4 reproduit ou équivalence fonctionnelle prouvée | conserver les binaires existants |
| **K-A2** | Benchmarks absents ; variance inconnue | mesure | établit la référence et les seuils | moyen | faible | K-A1 | §8 | protocole figé avant chiffres | rien à casser |
| **K-A3** | fork+exec ≈3,3× (premier audit), +29 % K3-4 vs K2 ; décomposition absente | mesure + patch | réduire la création de processus | élevé | moyen | K-A2 | traces par étape, P1–P4 | seulement si gain > seuil sans régression | retirer le patch |
| **K-A4** | vDSO absent ; prefault ; RAM invitée sur fichier non-tmpfs | patch + config | horloges et défauts de page moins chers | élevé | moyen | K-A2 | M1–M6, P6 | Go si gain mesuré et sécurité intacte | config précédente |
| **K-A5** | Réveils, placement hétérogène, énergie non mesurée | mesure + config | moins de CPU au repos, meilleure efficacité | moyen | moyen | K-A2, campagne S24+ | §9, C1–C7 | aucun changement d'affinité sans preuve | valeurs précédentes |
| **K-A6** | UBD série, un thread d'E/S | mesure + patch | E/S plus parallèle, moins de latence | moyen | moyen | K-A2 | S1–S5 | gain sans perte d'intégrité | revenir à UBD actuel |
| **K-A7** | Réseau vectoriel non comparé | mesure | choisir transport sur preuves | moyen | faible | K-A2 | N1–N4 | seulement si gain net | garder vectoriel |
| **K-A8** | LTO/PGO/taille non étudiés | build | binaire plus petit ou plus rapide | moyen | faible | K-A1 | temps, taille, P1–R11 | gain reproductible | config précédente |
| **K-A9** | Modèle de sécurité non documenté formellement | doc | contrat clair pour tiers | faible | faible | aucune | revue | document accepté | jetable |
| **K-A10** | Synchronisation amont | build | rester proche de `um-arm64` | faible | faible | K-A1 | diff config/patchs | diff revu, pas automatique | commit précédent |

Pour chaque lot, la contrainte Android reste la même : binaire bionic/NDK, sans root, sans modification de l'hôte, sans API Android dans le noyau ; l'impact énergétique n'est jamais affirmé, seulement mesuré par les proxys du §9 ; la dépendance G2/G3 est celle indiquée dans la colonne « Dépendances » (K5/debai-wl → G2 ; campagne S24+ → disponibilité matérielle et accord de Rom).

**Préparables immédiatement** : K-A1 (sans reproduction, préparation des sources/scripts), K-A9, le protocole K-A2.  
**À attendre après G2** : tout ce qui touche K5/debai-wl ; K-A3 peut commencer sur K3-4 sans G2 si le matériel est libre.  
**Exige une campagne matérielle** : K-A5, K-A6, K-A7, les validations finales de K-A2/K-A3/K-A4.  
**Exige une nouvelle variante** : une éventuelle variante 4 Kio, une variante vDSO, une variante VirtIO-NET.  
**À ne pas développer (recommandation)** : retour à `PREEMPT` complet (K4 a été écarté), suppression des barrières/journal ext4, fréquence maximale permanente, épinglage sauvage des cœurs, retour au ptrace comme mode par défaut, page invité 4 Kio « parce que l'hôte est 4 Kio » sans mesure.

### 11.3 Séquence recommandée

K-A0 (ce rapport) → K-A1 reproduction fidèle K3-4/K5 → K-A2 benchmarks de référence → K-A3 création de processus → K-A4 mémoire/appels système → K-A5 énergie et ordonnancement mobile → K-A6 stockage → K-A7 réseau. Cette séquence est hypothétique et doit être révisée selon les preuves de K-A1/K-A2.

---

## 12. Plan de reproduction K-A1

Objectif : reproduire fidèlement K3-4 et K5 depuis Ruraam-UML, indépendamment de DebAI-Launcher, avant toute optimisation. **Ce lot n'est pas exécuté pendant K-A0.**

### 12.1 Sources exactes

- Amont : `zalexdev/linux-um-arm64`, branche `um-arm64`, commit `32e5e10b81d8882bdaf77b71e4106a941840c750` (Linux 7.2.0-rc4).
- Patch CPU : `cpu-accounting-k1bis.patch`, SHA-256 `56f5393b…fc40`.
- Patch K5 : `debai-wl-g1.patch`, SHA-256 `e4e96137…a91d`, à scinder en K-A1 en (a) `0002-uapi-debai-wl.patch` (en-tête uapi) puis (b) `0003-virtio-debai-wl-driver.patch` (driver + Kconfig/Makefile), ou à garder en un seul patch documenté. La décision doit être écrite avant la reproduction.
- Configurations : `K3.config` (`6cb0aed8…`) et `K5.config` (`0469b721…`) sont les cibles ; `K2.config` (`3f427187…`) et `K4.config` (`65c8ad7e…`) restent des références de comparaison.

### 12.2 Ordre des correctifs

1. `32e5e10b8` propre ;
2. `0001-cpu-accounting-k1bis.patch` ;
3. pour K5 seulement : `0002-uapi-debai-wl.patch` puis `0003-virtio-debai-wl-driver.patch` (ou patch unique) ;
4. `olddefconfig` avec la configuration de la variante.

### 12.3 Configurations

- Base : `defconfig` + `STATIC_LINK` + `UML_NET_VECTOR` + `IPV6`.
- K3-4 : base + variante K3 (`SMP`, `NR_CPUS=4`, `CPUSETS`, namespaces/cgroups/…, `HZ=100`, `PREEMPT_VOLUNTARY`).
- K5 : K3 + `VIRTIO_UML`, `VIRTIO_DEBAI_WL`, **sans** `VIRTIO_BLK/NET/CONSOLE`, sans DRM/GPU/audio ; rétablir `INIT_STACK_ALL_ZERO` ou documenter formellement pourquoi il est retiré.
- Vérifier après `olddefconfig` les mêmes assertions que le workflow actuel : `SECCOMP`, `SECCOMP_FILTER`, `STATIC_LINK`, `LD_SCRIPT_STATIC`, `UML_NET_VECTOR`, `IPV6`, `HZ=100`, `SMP`, `NR_CPUS=4`, `CPUSETS` pour K3-4/K5.

### 12.4 Dépendances et chaîne de compilation

- Android NDK **27.0.12077973**, clang 18.0.1, LLD 18.0.1, GNU Make, `flex bison bc libssl-dev libelf-dev dwarves cpio gcc-aarch64-linux-gnu libc6-dev-arm64-cross`, `patch`.
- Wrapper `clang-no-pie` identique à celui du workflow.
- `make ARCH=um SUBARCH=arm64 LLVM=1 CLANG_TARGET_FLAGS_arm64=aarch64-linux-android30 CC=<wrapper> HOSTCC=clang HOSTCXX=clang++ KBUILD_LDFLAGS="-z norelro" -j$(nproc)`.
- `llvm-strip linux`.
- Le build K5 actuel en clang Debian 19 est **hors référence** : K-A1 doit le refaire au NDK.

### 12.5 Artefacts attendus

- `linux` (noyau, renommé `libuml.so` à l'empaquetage) ;
- `stub_exe` (renommé `libumlstub.so`) ;
- `.config` final et diff de config par variante ;
- `provenance.json` : base, patchs, config, toolchain, tailles, hashes, date, hôte de build ;
- `SHA256SUMS` ;
- éventuellement `vmlinux` non strippé gardé hors livrable.

### 12.6 Manifeste (champs minimaux)

```yaml
variant: K3-4 | K5
source: zalexdev/linux-um-arm64
commit: 32e5e10b81d8882bdaf77b71e4106a941840c750
linux_version: 7.2.0-rc4
patches:
  - name: cpu-accounting-k1bis
    sha256: 56f5393b…
  - name: debai-wl-g1     # K5
    sha256: e4e96137…
config_sha256: …
toolchain:
  ndk: 27.0.12077973
  clang: 18.0.1
  lld: 18.0.1
artifacts:
  linux: {sha256: …, size: …}
  stub_exe: {sha256: …, size: …}
build:
  command: …
  host: …
  date_utc: …
```

### 12.7 Comparaison des sommes de contrôle

1. K2/K3/K4 attendus : `a86117a0…`, `63a15406…`, `9db92703…`.
2. Si les hashes sont identiques : reproduction bit à bit, verdict immédiat.
3. Sinon, comparer : configuration identique, `readelf -h/-l` (type, entrées, segments, alignement), `size` (écart < 1 %), présence/absence des mêmes symboles (`nm` sur `vmlinux`), chaînes de version. Un écart d'horodatage est attendu et ne disqualifie pas.
4. Puis critères d'équivalence fonctionnelle (§12.8).

### 12.8 Critères d'équivalence fonctionnelle

Si les binaires ne sont pas strictement identiques, la reproduction est acceptée si :

- la configuration finale est identique (ou les différences sont documentées et justifiées) ;
- le noyau démarre avec la même ligne de commande et atteint le shell ;
- `nproc`/`/proc/cpuinfo` donnent le même nombre de vCPU pour `ncpus=1/2/4` ;
- `seccomp=on` fonctionne et le SMP monte ; en ptrace le noyau plafonne à 1 vCPU avec le même message ;
- les namespaces, cgroups (memory/pids), FUSE, SquashFS, OverlayFS, loop, UBD, réseau vectoriel et hostfs donnent les mêmes résultats PASS/FAIL sur la batterie de qualification ;
- les benchmarks P1–P4 et R1–R3 restent dans l'enveloppe de variance du binaire de référence (seuil gelé en K-A2) ;
- l'arrêt est propre (`UML_BACKEND_POWERDOWN_OK`, `EXIT=0`, ext4 valide) ;
- aucun `BUG:`/`WARNING:` nouveau dans dmesg.

### 12.9 Validation S24+ future

Le protocole matériel n'est pas exécuté en K-A0. En K-A1, décrire d'abord : mêmes copies isolées de disque, jamais l'original ; même APK/harnais ; `seccomp=on` et `ncpus=1/2/4` ; séries alternées K3-4/K5 ; aucune campagne simultanée avec G2 ; températures non lisibles depuis adb shell (limite connue) ; batterie/charge notées ; résultats PASS/FAIL/NA par test. La décision finale reste à Rom.

### 12.10 Préservation de K3-4 et K5

- K3-4 : SMP 1/2/4, seccomp obligatoire pour SMP, ptrace plafonné, `PREEMPT_VOLUNTARY`, `HZ=100`, UBD, réseau vectoriel, hostfs, namespaces/cgroups/FUSE/SquashFS/OverlayFS/loop, pages 16 Kio.
- K5 : `VIRTIO_UML`, `VIRTIO_DEBAI_WL`, aucun DRM/GPU/audio, ABI debai-wl conservée pendant G2, aucun changement concurrent dans l'arbre G2.
- K2 : secours inchangé tant que K3-4 n'est pas reproduit.

### 12.11 Stratégie de repli

Si la reproduction échoue : conserver les binaires qualifiés actuels comme référence immuable, comparer patch par patch et option par option, puis décider entre (a) corriger la provenance, (b) accepter une équivalence documentée, (c) revenir à K2. Aucune release ne doit être publiée sur un échec de reproduction non expliqué.

---

## 13. Synthèse, avis technique et verdict

### 13.1 Ce que l'audit établit

- Une base amont unique, épinglée et toujours le HEAD de `um-arm64` : `32e5e10b8`, Linux 7.2.0-rc4.
- Trois noyaux de référence entièrement identifiés (K2, K3-4, K4) avec configs, binaires, tailles, ELF et provenance CI, plus un K5 partiel mais lisible (même base, patch debai-wl identique à celui de la branche spike, config, `vmlinux`), sans binaire final ni commande de build.
- Un seul patch noyau pour K2/K3-4 : la comptabilité CPU K1bis, originale, non upstream, avec une limitation mesurée qui reste ouverte (K1ter).
- Un modèle d'exécution clair : invité natif, interception seccomp (ou ptrace), stub par mm, poignée de main futex avec spin borné, vCPU = pthreads, RAM invitée = fichier temporaire non lié, disque UBD, réseau vectoriel.

### 13.2 Avis technique indépendant

**Principaux goulots, par ordre de preuve** :

1. **Création de processus** : fork+exec est le goulot dominant documenté (3,3× à PRoot sur un premier audit ; K3-4 +29 % vs K2 sur un autre). C'est le seul goulot à la fois mesuré et structurant pour APT, Bash, Git, agents. La décomposition n'existe pas : c'est le premier travail de K-A2/K-A3.
2. **Coût d'interception par appel système** : chaque appel passe par le stub, le mot futex et le noyau UML. Le chemin seccomp est déjà l'optimisation majeure ; le spin adaptatif en est une seconde. Sans vDSO, les horloges payent plein tarif.
3. **Surcoût SMP en mono-vCPU** : K3-1 est plus lent que K2 de +33 % à +104 %. Le bénéfice parallèle n'apparaît qu'à 2/4 vCPU. C'est un arbitrage produit, pas une erreur.
4. **E/S UBD série** : un thread, un pipe, `pread`/`pwrite` par segment. L'impact réel n'est pas mesuré séparément du CPU.
5. **Mémoire invitée fichier non-tmpfs** : hypothèse de pression/écritures, à mesurer.

**Optimisations déjà présentes** : seccomp au lieu de ptrace, spin/waiter-bit adaptatif, prefault fault-around, linkage statique, pages 16 Kio, SMP, UBD avec support COW/discard, réseau vectoriel, CPU accounting K1bis. Ce sont de vraies optimisations, pas des placeholders.

**Prochains lots** : K-A1 sur K3-4 peut démarrer sans attendre G2 ; sa partie K5 attend la fin de G2. K-A2 vient ensuite. K-A3 (processus) est le premier lot d'optimisation à fort rendement pour toutes les applications Linux standard. K-A6/K-A7 attendront une campagne matérielle.

**Lots à éviter ou abandonner** : `PREEMPT` complet (mesuré et rejeté), toute suppression de garantie ext4, toute fréquence/cœur épinglé en permanence, tout retour au ptrace par défaut, toute optimisation seccomp qui élargirait le filtre ou supprimerait le spin borné, toute généralisation de debai-wl avant la fin de G2.

**Gains bénéficiant automatiquement à toutes les applications Linux standards** : réduction du coût fork+exec, du coût d'appel système, des défauts de page, et amélioration de l'ordonnancement SMP. Ce sont précisément les lots K-A3/K-A4/K-A5. Les optimisations UBD/réseau bénéficient à toutes les applications qui font des E/S, ce qui est le cas général.

**Indépendance vis-à-vis de DebAI** : le noyau amont ne contient aucun nom DebAI ; le seul élément propriétaire est le transport debai-wl de K5, clairement identifié, optionnel, et qui doit rester hors du chemin générique. K2/K3-4 sont indépendants de DebAI par construction (upstream + patch générique + config).

### 13.3 Limites de ce rapport

- Pas de mesure nouvelle ; toutes les mesures citées viennent de BACKEND19/BENCHMARKS ou de commentaires de code amont.
- K5 incomplet : pas de binaire final, pas de commande de build, toolchain ambigu.
- §7.1 est une revue ciblée, pas une balance option par option.
- La décomposition de fork+exec est un plan, pas un résultat.
- La page hôte du S24+ (4 Kio) est documentée, pas re-mesurée ici.
- Les sections matérielles restent en attente du S24+.

### 13.4 Verdict

L'audit K-A0 est **livrable** au sens de ce lot : inventaire sourcé des noyaux existants, plan de reproduction K-A1 détaillé, analyse des chemins processus/appels système, inventaire d'indépendance, protocoles de benchmarks et d'énergie, backlog borné. Il n'est **pas complet** au sens où K5 n'a pas de provenance finale et où aucune campagne matérielle n'a eu lieu : je ne présente donc pas K5 comme reproductible aujourd'hui, et je ne présente aucune optimisation comme acquise.

Priorité proposée pour la suite : **K-A1 sur K3-4 d'abord** (le noyau de référence a tous ses artefacts), **K5 ensuite** (il manque commande, binaire et toolchain), puis **K-A2** pour figer la variance avant toute optimisation. Décision finale à Rom.
