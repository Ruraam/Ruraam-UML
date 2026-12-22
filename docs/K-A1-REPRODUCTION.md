# K-A1 — Reproduction fidèle de K3-4 depuis Ruraam-UML

**Projet** : Ruraam-UML  
**Lot** : K-A1, reproduction de K3-4 (K5 hors périmètre jusqu'à la fin de G2)  
**Branche** : `feat/k-a1-reproduction`  
**Date** : 2026-12-22  
**Statut** : **PARTIEL — BLOQUÉ PAR L'ENVIRONNEMENT DE BUILD**. Aucun noyau n'a été produit.  
**Artefacts produits** : structure du dépôt, configuration cible, patch K1bis, script de build, provenance de la toolchain, configuration partielle et son diff. Voir §10.

## Légende

**MESURÉ** (mesure existante citée), **VÉRIFIÉ** (constaté dans le code, les fichiers ou les binaires), **DOCUMENTÉ** (source amont), **HYPOTHÈSE**, **NON VÉRIFIÉ**.

## 1. Verdicts du lot

Trois verdicts distincts, jamais confondus :

| | Question | Verdict | Preuve |
|---|---|---|---|
| **(a)** | Les deux compilations indépendantes donnent-elles le même SHA-256 ? | **NON CONCLU** | aucune compilation n'a abouti ; voir §5 |
| **(b)** | Fidélité au binaire historique `63a15406…a0c9` ? | **NON ATTEINTE** | pas de binaire ; la configuration cible n'est pas reproduite octet pour octet (10 symboles de sonde diffèrent, §7) |
| **(c)** | Équivalence fonctionnelle sur matériel ? | **PROTOCOLE PRÉPARÉ, NON EXÉCUTÉ** | §9 ; exige le S24+ et un accord séparé de Rom |

Aucune équivalence fonctionnelle n'est revendiquée. Aucune reproduction partielle n'est présentée comme fidèle.

## 2. Périmètre et méthode

Périmètre : K3-4 uniquement. K5, G2, debai-wl, les optimisations et l'intégration DebAI ne sont pas touchés. DebAI-Launcher n'a été lu que par des commandes git en lecture seule ; aucune branche ni aucun fichier de DebAI-Launcher, de G2 ou de K5 n'a été modifié.

Sources examinées :

- `zalexdev/linux-um-arm64` à `32e5e10b81d8882bdaf77b71e4106a941840c750` (Linux 7.2.0-rc4), vérifié HEAD courant de `um-arm64` le 2026-12-22 ;
- `configs/K3.config`, SHA-256 `6cb0aed89b78af279abef1319d5accac525c68b74d5daaa6e0dbedf7be881ddb` ;
- `patches/uml/functional/0001-cpu-accounting-k1bis.patch`, SHA-256 `56f5393b6628cd5aebb4b05641380181f27245fce028c0fe202841adf5d2fc40` ;
- la recette de build DebAI-Launcher `.github/workflows/uml-kernel-variant.yml` à la branche `feat/linux-runtime-experimental` ;
- les artefacts de référence de K3-4 `63a15406…` (9 169 320 o) et du stub `27273efe…` (1 968 o), et le rebuild de l'APK de qualification `1f9743fc…` (même taille).

## 3. Environnement de build

| Élément | Valeur | Preuve |
|---|---|---|
| Hôte | aarch64, 10 CPU, 11 Gio, Debian 13 sous proot Android | `uname -a` : `Linux localhost 6.1.157-android14-11 … aarch64` |
| Noyau Android hôte | 6.1.157-android14-11 | `uname -a` |
| NDK épinglé | 27.0.12077973 | `source.properties` |
| Prébuilt NDK disponible | **`linux-x86_64` seulement** | `ls $NDK/toolchains/llvm/prebuilt/` |
| Émulateur x86-64 | qemu-x86_64 10.0.13 | `qemu-x86_64 --version` |
| binfmt_misc | **non monté** | `/proc/sys/fs/binfmt_misc/` vide, aucun fichier `status` |

Le NDK 27 ne fournit pas de toolchain Linux ARM64 : ses binaires `clang-18`, `lld`, `llvm-*` sont des ELF x86-64. Sur cet hôte ARM64, ils ne s'exécutent que sous `qemu-x86_64`, qui a été utilisé pour les essais. Ce point est la cause du blocage (§6).

## 4. Toolchain : épinglage et intégrité

Archive officielle `android-ndk-r27-linux.zip`, téléchargée depuis `https://dl.google.com/android/repository/android-ndk-r27-linux.zip` :

| Champ | Valeur |
|---|---|
| Taille | 663 957 918 octets |
| SHA-1 officiel (manifeste Android `repository2-3.xml`) | `5e5cd517bdb98d7e0faf2c494a3041291e71bdcc` |
| SHA-1 local vérifié | identique |
| SHA-256 local | `2f17eb8bcbfdc40201c0b36e9a70826fcd2524ab7a2a235e2c71186c302da1dc` |
| Révision extraite | `Pkg.Revision = 27.0.12077973` |
| Clang vérifié | `Android (12027248, +pgo, +bolt, +lto, +mlgo, based on r522817) clang version 18.0.1` |
| LLD vérifié | `LLD 18.0.1 (compatible with GNU linkers)` |

**VÉRIFIÉ** : l'archive correspond au paquet officiel du manifeste Android ; les versions de clang et LLD sont exactement celles du §12.4 du rapport K-A0. Le détail est dans `provenance/toolchain-ndk-27.0.12077973.json`.

Les dépendances de l'hôte utilisées pour faire tourner les binaires x86-64 sous qemu (libc6, libgcc-s1, libxml2, zlib1g, liblzma5 amd64) ont été extraites localement, sans installation globale, et leurs SHA-256 sont consignés dans le rapport de session. Elles ne font pas partie de la toolchain de compilation : ce sont les bibliothèques d'exécution de l'émulateur.

## 5. Déroulement des essais

Les essais ont tous eu lieu dans des arbres neufs (`git clone --no-checkout` puis `checkout 32e5e10b8`, nettoyés entre les essais), avec des répertoires de sortie distincts.

1. **Source, patch et configuration** : le commit, le patch K1bis et `K3.config` sont vérifiés par hash avant chaque essai. Le patch s'applique proprement (`patch -p1`, puis dry-run inverse).
2. **`olddefconfig`** : aboutit, mais le `.config` final vaut `394b600dfed4e471ceda808ff262d5c9557b47b46bd67254bf820e1ff3b20287` au lieu de la cible `6cb0aed8…`. Le diff fait 36 lignes et ne touche que 10 symboles de sondes de toolchain (§7).
3. **Compilation** : 205 fichiers objet ont été produits (compilations C réussies). Elle s'arrête sur les entrées d'assemblage :
   - `usr/initramfs_data.o` (`usr/initramfs_data.S`) ;
   - `arch/arm64/um/setjmp_aarch64.o` ;
   - `arch/um/kernel/skas/stub_exe_embed.o`.
   Message constant : `clang: error: unable to execute command: No such file or directory`, puis `clang frontend command failed due to signal`.
4. **Aucun `linux`, aucun `vmlinux`** n'a été produit dans les répertoires de sortie.

Le script `scripts/build-k3.sh` est écrit pour s'arrêter sur tout écart : en mode strict il refuse la configuration non identique, et il aurait refusé la toolchain si `clang` ou `ld.lld` n'imprimait pas les versions épinglées. Un mode explicite `--allow-probe-delta` a servi à poursuivre l'essai malgré l'écart de sondes ; il enregistre le delta et ne le masque pas.

## 6. Cause du blocage

Chaîne établie **VÉRIFIÉ** :

1. Le NDK 27 ne contient que `prebuilt/linux-x86_64` : aucun binaire ARM64.
2. Sous `qemu-x86_64`, une compilation C simple fonctionne (`clang -c`), parce que le driver exécute `-cc1` **dans le même processus**.
3. Pour certaines entrées, clang ré-exécute son propre binaire pour `-cc1` : c'est le cas des fichiers `.S` observés. Le chemin exécuté est le chemin canonique `/…/bin/real/clang-18`, un ELF x86-64.
4. qemu-user ne peut pas exécuter un second ELF invité sans `binfmt_misc` : il n'y a pas d'enregistrement `qemu-x86_64` dans le noyau hôte, et `/proc/sys/fs/binfmt_misc` n'est pas monté. Une tentative d'`execve` d'un binaire invité depuis l'invité échoue (observé en `-strace` : `execve("…/real/clang-18", …) = -1 errno=2`).
5. Monter `binfmt_misc` demanderait un privilège que l'application Android n'a pas ; ce serait de toute façon une modification globale de l'hôte, interdite par le lot.

Les mêmes étapes de liaison échouent pour la sonde `CC_CAN_LINK` de Kconfig, d'où l'écart de configuration : le compilateur ne peut pas lier un programme de test à l'intérieur de qemu.

**HYPOTHÈSE** : un hôte x86-64 exécuterait la toolchain nativement et le script fonctionnerait sans shim. C'est le mode pour lequel il a été écrit, et c'est celui des runners GitHub Actions.

## 7. Écart de configuration observé

`K3.config` (cible) contre `.config` partiel :

| Symbole | Cible | Partiel | Effet connu |
|---|---|---|---|
| `CC_CAN_LINK` | y | absent | sonde de liaison échouée ; n'affecte pas les fonctions ARM64/UML utilisées, aucune option `CONFIG_RUST=y` n'existe dans cette configuration |
| `AS_HAS_NON_CONST_ULEB128` | y | absent | choix d'encodage DWARF ; `DEBUG_INFO_DWARF_TOOLCHAIN_DEFAULT` reste sélectionné |
| `PAHOLE_VERSION` | 131 | 130 | version de `pahole` de l'hôte, utilisée seulement par BTF |
| `RUSTC_VERSION`, `RUSTC_LLVM_VERSION`, `RUSTC_LLVM_MAJOR_VERSION`, `RUSTC_HAS_SPAN_FILE`, `RUSTC_HAS_UNNECESSARY_TRANSMUTES`, `RUSTC_HAS_FILE_WITH_NUL`, `RUSTC_HAS_FILE_AS_C_STR` | valeurs de l'hôte | 0 ou absent | métadonnées du compilateur Rust ; aucun `CONFIG_RUST=y` |

**VÉRIFIÉ** : aucune option de fonctionnalité du noyau n'est concernée. Le diff complet est `provenance/K3-4-partial-config.diff` ; le constat est `provenance/K3-4-partial-attempt.json`. Cela ne rend pas la configuration identique au sens du critère (b) : je le rapporte comme un écart, pas comme une équivalence prouvée.

## 8. Reproductibilité : ce qui aurait été étudié et ce qui l'est

Aucune paire de builds complète n'existe, donc le verdict (a) est **non conclu**. Les sources de non-déterminisme à traiter dans le protocole sont documentées ici :

| Source | Mécanisme | Preuve / moyen de normalisation |
|---|---|---|
| Horodatage | `UTS_VERSION` inclut la date de compilation | **VÉRIFIÉ** dans les chaînes du binaire K3 historique (`#1 SMP Sun Dec 20 20:03:47 UTC 2026`) ; `KBUILD_BUILD_TIMESTAMP` ou `SOURCE_DATE_EPOCH` |
| Utilisateur et hostname | `LINUX_COMPILE_BY` / `LINUX_COMPILE_HOST` | **VÉRIFIÉ** : `compile.h` du build partiel contient `root` / `localhost` ; la référence historique contient `runner` / `runnervmee2he` ; `KBUILD_BUILD_USER` / `KBUILD_BUILD_HOST` |
| Chemins absolus | debug info, chaînes `__FILE__`, répertoires de build | **HYPOTHÈSE** forte : deux arbres à chemins différents ne peuvent pas être identiques sans `-ffile-prefix-map` ou un chemin de build commun ; ce serait une option de compilation, pas une simple normalisation d'environnement |
| Build ID | `--build-id=sha1` | **VÉRIFIÉ** dans le Makefile (`LDFLAGS_vmlinux += --build-id=sha1`, `Makefile:1223`) ; conséquence du contenu, pas une cause indépendante |
| Métadonnées de toolchain dans `.config` | versions de clang/LLD/pahole/rustc | **VÉRIFIÉ** (§7) ; elles diffèrent si l'hôte diffère |
| Ordre des objets | ordre des archives et du lien | **HYPOTHÈSE** à tester : les Makefiles définissent l'ordre, mais un build parallèle pourrait changer l'ordre des membres d'archives ; à comparer par `ar t` et par les hashes des objets |

La normalisation d'environnement (`KBUILD_BUILD_TIMESTAMP`, `KBUILD_BUILD_USER`, `KBUILD_BUILD_HOST`, `SOURCE_DATE_EPOCH`) est prévue dans le script avec `--normalize`. Elle n'a **pas** été étudiée jusqu'au verdict : aucun build complet n'a existé pour comparer. Elle ne peut de toute façon pas corriger les chemins absolus ni la sonde `CC_CAN_LINK` sans changer les options de compilation.

## 9. Protocole d'équivalence fonctionnelle sur matériel (critère c, non exécuté)

À exécuter seulement après accord explicite séparé de Rom, sur une copie isolée du disque, jamais l'original, et sans campagne simultanée avec G2.

**Préconditions** : APK de test signé, app installable à côté du Launcher actuel sans le remplacer, disque de test ext4 en copie, sauvegarde, batterie notée, charge hôte notée, températures si lisibles (elles ne le sont pas depuis adb shell selon BACKEND19).

**Variantes** : noyau reproduit, K3-4 historique (`63a15406…`), K2 de secours.

**Tests, chacun PASS / FAIL / NA :**

1. Démarrage jusqu'au shell avec la ligne de commande réelle (`mem=2048M`, `ncpus=1/2/4`, `seccomp=on`, `ubd0=` image de test, `hostfs=` vide).
2. `nproc`, `/proc/cpuinfo`, `/proc/stat` cohérents pour 1, 2 et 4 vCPU ; trois cycles de démarrage/arrêt par point ; arrêt propre (`UML_BACKEND_POWERDOWN_OK`, `EXIT=0`, ext4 valide sans récupération).
3. Absence de `panic`/`oops`, et scan de dmesg des `BUG:`/`WARNING:` indépendamment du marqueur de succès.
4. `seccomp=on` avec `ncpus=4` : 4 CPU montent ; sans seccomp, le message « SMP is not supported with ptrace userspace » et 1 CPU, comme documenté.
5. Namespaces, cgroups (`memory`, `pids`), FUSE, SquashFS, OverlayFS, loop : même batterie PASS/FAIL que K2/K3.
6. UBD : lecture, écriture, `fsync`, image en lecture seule (`ubd0r`), médias secondaires (`ubd1r`…).
7. Réseau vectoriel : ping/curl vers passt, IPv4 et IPv6, DNS.
8. hostfs : écriture dans le répertoire partagé ; vérifier qu'aucun chemin extérieur n'est accessible autrement que par les permissions de l'application (le modèle UML n'est pas un chroot).
9. Benchmarks P1–P4 et R1–R3 du §8 du rapport K-A0, séries alternées, médianes, seuil `max(10 %, 3 × MAD)` gelé après K-A2.
10. Repos 60 s : CPU invité occupé, ticks Android, RSS.
11. Démarrage/arrêt répétés, redémarrage après arrêt brutal, absence de processus ou montage résiduel.
12. ULPM/Debup représentatifs sur copie jetable.

**Go/No-Go** : mêmes PASS/FAIL que K3-4, aucun `BUG:`/`WARNING:` nouveau, benchmarks dans l'enveloppe de variance, arrêt propre 3/3, aucune fuite de processus ou montage. **Retour arrière** : réinstaller l'APK précédent ou revenir à K2.

## 10. Livrables du dépôt (branche `feat/k-a1-reproduction`)

| Fichier | Contenu | Hash |
|---|---|---|
| `configs/K3.config` | configuration cible K3-4, inchangée | `6cb0aed8…1ddb` |
| `configs/README.md` | provenance et règle de non-édition | — |
| `patches/uml/functional/0001-cpu-accounting-k1bis.patch` | patch fonctionnel, octets d'origine | `56f5393b…fc40` |
| `patches/uml/README.md` | métadonnées du patch (origine, but, risque, amont) | — |
| `patches/uml/optimization/README.md` | convention des futurs patches d'optimisation | — |
| `scripts/build-k3.sh` | build reproductible, vérifications strictes, provenance JSON | voir le rapport de commit |
| `provenance/toolchain-ndk-27.0.12077973.json` | archive NDK, SHA-1 officiel, SHA-256 local | `2f17eb8b…a1dc` |
| `provenance/K3-4-partial-attempt.json` | constat de l'essai bloqué | — |
| `provenance/K3-4-partial-config.diff` | écart de configuration observé | 36 lignes |
| `UPSTREAM.md` | base épinglée, patchs, classification | — |

Aucun binaire n'est livré : aucun n'a été produit. Aucune fusion, aucun tag, aucune release, aucun remplacement du noyau consommé par DebAI.

## 11. Limitations de ce lot

- Aucune reproduction : ni identité binaire, ni même un binaire comparable.
- Le critère (b) ne peut pas être évalué au-delà du constat que la configuration n'est pas identique.
- La normalisation des sources de non-déterminisme n'a pas été testée faute de builds complets.
- L'équivalence fonctionnelle est un protocole, pas un résultat.
- La page hôte du S24+ (4 Kio) reste documentée, pas re-mesurée ici.
- Le shim qemu et les bibliothèques amd64 extraites sont un montage d'environnement local, documenté et réversible ; ils ne modifient pas la toolchain épinglée (l'archive NDK est vérifiée, les binaires d'origine sont conservés sous `real/`).

## 12. Proposition pour débloquer K-A1

1. **Recommandé** : exécuter `scripts/build-k3.sh` sur un hôte Linux x86-64 (poste ou runner CI x86-64) avec le NDK 27.0.12077973 dans `PATH`. Le script est prêt, strict, et ne dépend pas de GitHub Actions.
2. Si Rom préfère rester sur cet hôte ARM64 : autoriser explicitement une compilation **non fidèle** avec le clang Debian 19 natif, à présenter comme expérience séparée (elle ne peut pas prétendre au critère b) ; ou fournir un NDK ARM64, ce qui n'existe pas pour r27.
3. La campagne matérielle du §9 reste un lot séparé, après un binaire reproduit et l'accord de Rom.

## 13. Décision

Le lot K-A1 s'arrête sur un échec d'assertion d'environnement, conformément à la consigne : la toolchain épinglée ne peut pas être exécutée complètement sur cet hôte, et la configuration cible n'est pas reproduite octet pour octet. Les fichiers de structure, la configuration, le patch, le script et la provenance de la toolchain sont livrés ; le rapport ne revendique aucune reproduction.

Décision à Rom : exécuter K-A1 sur un hôte x86-64, autoriser l'expérience native clang 19, ou arrêter ici.

---

## 14. K-A1bis — exécution sur l'hôte i7-860

### 14.1 État de la session

Rom a donné le GO pour exécuter K-A1bis sur son PC i7-860 (x86-64). **Cet agent tourne dans la session du téléphone** (`uname -m` : aarch64, Debian sous proot Android) et n'a aucun accès à l'i7-860 : `omalauncher devices` renvoie une liste vide, `~/.ssh` ne contient ni configuration ni clé, et aucun autre canal vers ce PC n'est configuré. Aucune commande n'a donc été exécutée sur l'i7-860, et je n'invente ni connexion ni résultat.

Un run GitHub Actions x86-64 a été lancé comme **témoin croisé** (run `51103583132`, workflow `k-a1bis-witness.yml`) : il exerce exactement `scripts/build-k3.sh` sur un runner x86-64 avec le NDK épinglé. Il ne remplace pas les deux builds indépendants de l'i7-860 et n'est pas une condition de réussite du lot. Son résultat est rapporté séparément dès qu'il est disponible.

### 14.2 Protocole exact à exécuter sur l'i7-860

Prérequis à valider par Rom avant toute installation (rien n'est installé automatiquement) : `build-essential git curl unzip python3 flex bison bc libssl-dev libelf-dev dwarves cpio patch gcc-aarch64-linux-gnu libc6-dev-arm64-cross`, au moins 20 Gio libres, et le NDK 27.0.12077973.

Attention à l'identité octet pour octet de la configuration : même avec le NDK correct, `PAHOLE_VERSION` et les symboles `RUSTC_*` sont des métadonnées de l'hôte. La cible `6cb0aed8…` porte `PAHOLE_VERSION=131` et des valeurs rustc précises ; si l'i7-860 a un `pahole` ou un `rustc` différents, l'assertion stricte échouera et le script listera exactement ces symboles. Ce serait un écart de métadonnées, pas une option de noyau, mais il empêcherait de dire « config identique ». Rom doit décider à l'avance s'il accepte ce delta explicite ou exige l'installation des versions correspondantes.

```sh
# 0. Identité de l'hôte, à joindre au manifeste
uname -a; cat /etc/os-release | head -2; nproc; locale | head -3
make --version | head -1; ld --version | head -1; pahole --version; python3 --version

# 1. Toolchain épinglée et vérifiée
curl -fL --retry 5 https://dl.google.com/android/repository/android-ndk-r27-linux.zip -o ndk.zip
echo "5e5cd517bdb98d7e0faf2c494a3041291e71bdcc  ndk.zip" | sha1sum -c -
unzip -q ndk.zip
NDK=$PWD/android-ndk-r27
PATH=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH
export PATH NDK
export NDK_ARCHIVE_SHA256=2f17eb8bcbfdc40201c0b36e9a70826fcd2524ab7a2a235e2c71186c302da1dc

# 2. Deux arbres sources indépendants, même commit épinglé
for n in 1 2; do
  git clone --no-checkout https://github.com/zalexdev/linux-um-arm64.git work/src$n
  git -C work/src$n checkout 32e5e10b81d8882bdaf77b71e4106a941840c750
done

# 3. Deux compilations brutes indépendantes (aucun cache ; désactiver ccache si présent)
export CCACHE_DISABLE=1
scripts/build-k3.sh --src work/src1 --out work/raw/build1 --ndk "$NDK" --jobs 8
scripts/build-k3.sh --src work/src2 --out work/raw/build2 --ndk "$NDK" --jobs 8

# 4. Normalisation dans des arbres neufs, aux mêmes chemins que les bruts
for n in 1 2; do
  rm -rf work/src$n
  git clone --no-checkout https://github.com/zalexdev/linux-um-arm64.git work/src$n
  git -C work/src$n checkout 32e5e10b81d8882bdaf77b71e4106a941840c750
  scripts/build-k3.sh --src work/src$n --out work/norm/build$n --ndk "$NDK" --jobs 8 --normalize
done

# 5. Comparaisons (jamais d'écrasement des bruts)
sha256sum work/raw/build*/linux work/norm/build*/linux
sha256sum work/raw/build*/stub_exe work/norm/build*/stub_exe
diff -u work/raw/build1/.config work/raw/build2/.config && echo configs-identiques
cat work/raw/build1/provenance.json work/raw/build2/provenance.json
```

Interprétation prévue :

- `raw1` contre `raw2` : verdict (a) tel quel, avec les sources de non-déterminisme par défaut de l'hôte (horodatage, `root@host`, chemins absolus, Build ID).
- `raw1` contre `norm1` : effet isolé de l'horodatage, de l'utilisateur et du hostname, à **chemin identique**.
- `norm1` contre `norm2` : effet résiduel des chemins absolus et de tout autre écart, à environnement normalisé.
- Si `norm1` diffère de `norm2`, une cinquième compilation normalisée à chemin identique à `norm1` est nécessaire pour distinguer un effet de chemin d'un non-déterminisme résiduel. À décider par Rom.
- La normalisation d'environnement ne peut pas corriger les chemins absolus ni la sonde `CC_CAN_LINK` ; si un chemin de build commun est nécessaire, il faut le décider explicitement (ce serait une option de build, pas une simple variable d'environnement).

Chaque `provenance.json` contient déjà : noyau et distribution de l'hôte, architecture, nombre de CPU, locale, versions de make, binutils `ld`, pahole, python, flex, bison, bc, patch, clang et LLD, parallélisme `-j`, horodatage et variables de normalisation. Les artefacts bruts et normalisés restent dans des répertoires distincts.

### 14.3 Corrections du script en K-A1bis

- `8bb6eb1` : `--src`, `--out` et `--ndk` sont canonicalisés en chemins absolus avant que `make` n'entre dans l'arbre source. Le premier run témoin (`51103583132`) a échoué avec `C compiler 'out1/clang-no-pie' not found` : `CC` était un chemin relatif résolu depuis `src1`, pas depuis le répertoire d'invocation. Aucune autre modification n'a été faite ; le correctif ne change ni code ni configuration du noyau.

### 14.4 Témoin x86-64 (GitHub Actions)

Runs successifs de `k-a1bis-witness.yml` sur `ubuntu-latest`, NDK 27 vérifié, configuration stricte (`6cb0aed8…` reproduite octet pour octet à chaque fois). `stub_exe` vaut toujours `27273efe…0f55`, identique à l'historique.

| Run | Normalisation | Noyau build 1 | Noyau build 2 | Paire identique |
|---|---|---|---|---|
| `51109297740` | aucune | `6204b274…` | `c5a7f7c3…` | non |
| `51126336159` | `KBUILD_BUILD_TIMESTAMP` | `c3594d74…` | `dfcdedc6…` | non |
| `51138189380` | timestamp + `-ffile-prefix-map` + `-fdebug-prefix-map` | `f91d0109…` | `f91d0109…` | **oui** |
| `51142553111` | timestamp + `-fdebug-prefix-map` seul | `f13b1f67…` | `f13b1f67…` | **oui** |
| `51150377044` | faux `date` + `-fdebug-prefix-map` seul | `c5fe36aa…` | `f973b97a…` | non |

**Identité de paire** : elle est obtenue quand l'horodatage est fixé par `KBUILD_BUILD_TIMESTAMP`. Mais cette méthode n'est pas neutre (§ ci-dessous). Avec un faux `date`, qui conserve la structure réelle des deux passes de `UTS_VERSION`, toutes les sections sont identiques entre les deux builds **sauf `.init.ramfs`** : les trois en-têtes cpio de l'initramfs portent l'heure de création des fichiers et diffèrent de quelques minutes. `.text`, `.rodata` et `.data` sont identiques.

**Attribution des 353 octets de `.text` (prouvée)** : en comparant les `System.map` brut et normalisé, le seul décalage commence entre `linux_proc_banner` (+0) et `exitcode_proc_ops` (+32). La chaîne `linux_banner` est `… # SMP \n` dans un build brut, `… # SMP Sun Dec 20 20:03:47 UTC 2026\n` dans un build normalisé par `KBUILD_BUILD_TIMESTAMP` : fixer cette variable remplit aussi la passe **temporaire** de `UTS_VERSION`, ce qu'un build réel ne fait pas (`init/Makefile:33-38`). Le désassemblage comparatif ne montre que des champs d'immédiat d'adresse (par exemple `raw_verify_header` référençant `ethtool_stats_keys`, décalé de 32 octets) et aucune instruction différente. **Cause nommée : la méthode de normalisation, pas le noyau historique.** Pistes écartées : compilateur, configuration, patch, utilisateur/hostname (identiques), format de l'horodatage.

**`-ffile-prefix-map` n'est pas neutre** : il canonicalise 60 chaînes `./include/...` en `include/...`, soit 120 octets, et `.rodata` rétrécit de 128 octets. Un `-fdebug-prefix-map` seul ne touche pas `__FILE__` et conserve la taille et les 60 chaînes.

**Comparaison à l'historique** : le binaire de référence `63a15406…` n'est plus disponible localement : les deux copies de travail ont été écrasées par un autre processus pendant la session. Les hashes de sections relevés avant cette perte restent la référence :

| Section | Historique `63a15406…` | Build faux `date` (`c5fe36aa…`) |
|---|---|---|
| `.text` | `691484c5…` | identique |
| `.rodata` | `4e260e49…` | identique |
| `.data` | `1cb14aec…` | identique |
| `.init.text` | `77d06d0d…` | identique |
| `.exit.text` | `ba82371c…` | identique |
| `.eh_frame` | `23da64c5…` | identique |
| `.notes` | `8f5006f4…` | identique |
| `__param` | `4841b0d8…` | identique |
| `.got` | `1d5333f7…` | identique |
| `.eh_frame_hdr` | `514ff709…` | identique |
| `.init.ramfs` | non relevé | `d4a67c28…` (build 1), `caa1ea11…` (build 2) |

Toutes les sections relevées de l'historique coïncident avec le build normalisé par faux `date`, sauf `.init.ramfs` non comparable. L'identité binaire exacte avec `63a15406…` n'est **pas** revendiquée : elle n'est pas vérifiée, et le binaire de référence n'est plus là pour la vérifier.

### 14.5 Verdicts K-A1bis

| | Verdict |
|---|---|
| (a) reproductibilité entre les deux builds i7-860 | **EN ATTENTE** — i7-860 inaccessible. Témoin x86-64 : paire bit à bit identique si l'on fixe `KBUILD_BUILD_TIMESTAMP` (mais la bannière est altérée) ; toutes sections identiques sauf `.init.ramfs` avec un faux `date` (méthode neutre). |
| (b) fidélité à `63a15406…a0c9` | **EN ATTENTE** pour le verdict du lot. Témoin x86-64 : configuration et stub identiques ; toutes les sections historiques relevées sont reproduites sauf `.init.ramfs` ; identité binaire exacte non prouvée. |
| (c) équivalence fonctionnelle | **PROTOCOLE SEULEMENT**, §9 |

Rien n'est revendiqué avant les résultats de l'i7-860. Décision finale à Rom.
