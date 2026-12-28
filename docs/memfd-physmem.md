# P2 tranche A — memfd physmem pour Ruraam-UML

Date : 2026-12-28  
Statut : patch préparé et poussé sur branche isolée ; aucune compilation, CI,
production d'APK, intégration consommateur ou mesure appareil dans cette tranche.

## 1. Périmètre et provenance

- Dépôt cible : `Ruraam/Ruraam-UML`.
- Base de branche : `main` à `710f3680442fa535bfb76ccb703e33c048c350e4`.
- Branche : `feat/p2-memfd-physmem`.
- Arbre noyau visé : `zalexdev/linux-um-arm64` au commit complet
  `32e5e10b81d8882bdaf77b71e4106a941840c750` (préfixe épinglé
  `32e5e10b8`), Linux 7.2.0-rc4.
- Référence conceptuelle : `memfd-physmem.patch` de Podroid 1.3.0.
  Le patch Ruraam est une adaptation indépendante, pas une copie : il ajoute
  le repli aussi sur échec de `ftruncate`, définit explicitement le cas de la
  variable vide, journalise le backing effectivement choisi, conserve le
  chemin historique pour `check_tmpexec()` et ajoute les seals de taille.
- Le code repris est GPL-2.0 ; le patch conserve l'en-tête SPDX de l'arbre et
  documente la provenance GPLv2.

Le P0 établit que les deux lanceurs pointent actuellement `TMPDIR` dans leur
`filesDir/.../tmp`, donc sur le stockage privé de l'application, et qu'aucun
memfd n'est actuellement utilisé. Le patch vise ce cas précis. Il ne change
pas `TMPDIR` ni le comportement de repli historique.

## 2. Mécanisme du patch

Le patch ne touche que `arch/um/os-Linux/mem.c`.

Pour les appels de création de mémoire via `create_mem_file()` :

1. Si `UML_PHYSMEM_FILE` est absente ou vide, appeler
   `syscall(__NR_memfd_create, "uml-physmem", MFD_CLOEXEC |
   MFD_ALLOW_SEALING)`.
2. Si `memfd_create` échoue, capturer immédiatement `errno`, journaliser
   le numéro et son texte, puis continuer sur le tempfile historique.
3. Si la création réussit, faire `ftruncate(fd, len)`. En cas d'échec,
   capturer `errno`, fermer le descripteur, journaliser l'échec et continuer
   sur le tempfile historique. Aucun de ces deux échecs memfd ne provoque
   `exit()`.
4. Après un `ftruncate` réussi, demander `F_SEAL_SHRINK | F_SEAL_GROW`.
   Si le noyau hôte refuse les seals, journaliser l'erreur et conserver le
   memfd non scellé ; le refus de scellement n'invalide pas le backing.
5. Journaliser le type de backing et sa taille. Le chemin fichier indique
   également le `tempdir` utilisé.

Le chemin historique reste identique : `make_tempfile()`, puis
`lseek64(len - 1)` et écriture du dernier octet. Si ce chemin historique
échoue lui-même, le comportement fatal préexistant est conservé : la garantie
de repli porte sur les échecs memfd, pas sur l'impossibilité générale de créer
un fichier temporaire.

### Sémantique de `UML_PHYSMEM_FILE`

Cette variable est un interrupteur de compatibilité, pas un chemin de fichier :

- absente : memfd tenté en premier ;
- présente avec valeur vide (`UML_PHYSMEM_FILE=`) : équivalent à absente,
  memfd tenté en premier ;
- présente avec une valeur non vide (par exemple `1`) : memfd désactivé,
  tempfile historique forcé.

La valeur non vide n'est pas interprétée comme un nom de fichier. Le chemin
historique continue d'utiliser `TMPDIR` / `TMP` / `TEMP` et la sélection
existante de `tempdir`. Cette sémantique permet la comparaison A/B avec le
même binaire patché.

Le patch passe un paramètre à `create_tmp_file()` pour que
`check_tmpexec()` continue explicitement à créer un fichier temporaire
historique : ce test doit vérifier l'exécution depuis le répertoire temporaire,
pas depuis un autre type de backing : ce test valide le chemin tempfile dont dépendent le repli du stub et le chemin historique.

Note de journalisation : `create_mem_file()` sert aussi au test d'une page
dans `can_drop_memory()` (`arch/um/os-Linux/process.c`). La ligne
`UML memory backing: ... size=...` est donc émise pour le backing physmem
principal et pour ce petit fichier de test. La taille permet de distinguer la
RAM invitée du test d'une page ; le chemin réel est consigné dans les deux cas.

## 3. Preuve du cycle de vie du descripteur et de CLOEXEC

Le choix `MFD_CLOEXEC` est conservé. Il ne faut pas le retirer.

Preuve dans l'arbre épinglé :

1. `arch/um/kernel/physmem.c::setup_physmem()` affecte le résultat de
   `create_mem_file(len)` à `physmem_fd`, puis le mappe en lecture/écriture/
   exécution via `os_map_memory(..., physmem_fd, ..., 1, 1, 1)`. La fonction
   écrit également la page du syscall stub dans ce même descripteur.
2. `arch/um/kernel/physmem.c::phys_mapping()` retourne ce même
   `physmem_fd` pour les adresses physiques de la mémoire invitée.
3. `arch/um/os-Linux/skas/mem.c::map()` récupère le FD correspondant via
   `get_stub_fd()` et le place dans la description de syscall
   `STUB_SYSCALL_MMAP`.
4. `arch/um/os-Linux/skas/process.c::userspace_tramp()` obtient
   `init_data.stub_code_fd` et `init_data.stub_data_fd` par deux appels à
   `phys_mapping()`. Les deux correspondent donc au FD de physmem.
   `arch/um/os-Linux/file.c::os_set_exec_close()`, appelé par
   `create_mem_file()`, effectue explicitement
   `fcntl(fd, F_SETFD, FD_CLOEXEC)`.
   Avant `execveat`, la fonction applique `FD_CLOEXEC` à tous les FD
   (via `close_range(..., CLOSE_RANGE_CLOEXEC)` ou
   `cloexec_all_fds()`), puis exécute explicitement
   `fcntl(init_data.stub_data_fd, F_SETFD, 0)`. Comme code et données
   proviennent du même `physmem_fd`, cette opération retire CLOEXEC du
   descripteur nécessaire au stub avant l'`execveat` de `stub_exe_fd`.
5. `arch/um/kernel/skas/stub_exe.c::real_init()` mappe le code et les données
   depuis ces FD. En mode seccomp, il ferme ensuite les descripteurs mémoire
   après les mappings (par `close_range` lorsque disponible, sinon par
   `close`). Dans le chemin ptrace, ce bloc de fermeture n'est pas exécuté :
   le FD hérité reste ouvert pendant la vie du stub. Dans les deux cas, le
   `execveat` initial a déjà eu lieu après la remise à zéro de CLOEXEC.
   Les mappings restent adossés au fichier même après fermeture du FD.

En mode seccomp, `arch/um/os-Linux/skas/process.c::wait_stub_done_seccomp()`
transmet également les FD de syscall via `SCM_RIGHTS`. Le drapeau
`FD_CLOEXEC` du descripteur source n'empêche pas l'envoi par `sendmsg`.
Le descripteur reçu est utilisé par le stub pour les mappings ; le stub ne
ré-exécute pas un programme après cette phase.

Conclusion : CLOEXEC protège les autres execs et les chemins de création sans
empêcher le transfert intentionnel du FD au stub. Le code de trampoline
révoque explicitement CLOEXEC sur le seul FD mémoire nécessaire juste avant
l'`execveat`. Aucun besoin de supprimer `MFD_CLOEXEC` dans
`create_mem_file()`.

## 4. Analyse du scellement

Le patch demande `MFD_ALLOW_SEALING`, puis applique
`F_SEAL_SHRINK | F_SEAL_GROW` seulement après le `ftruncate` initial.

Compatibilité établie par les usages du FD :

- `setup_physmem()` fixe la taille à la création ; les chemins retrouvés
  mappent la mémoire et écrivent dans son contenu, sans redimensionner le
  fichier.
- `physmem_fd` est utilisé comme backing pour des mappings partagés
  inscriptibles. Les seals de taille ne bloquent ni `mmap(MAP_SHARED)`, ni
  les écritures invitées, ni l'écriture initiale de la page stub.
- `can_drop_memory()` teste `MADV_REMOVE` sur un mapping partagé. Les seals
  SHRINK/GROW empêchent les changements de longueur par `ftruncate`, pas
  l'éviction de pages par `MADV_REMOVE`.
- `F_SEAL_WRITE` n'est pas ajouté : il interdirait les écritures et/ou les
  mappings partagés inscriptibles requis par la physmem. Le code
  `setup_physmem()` et le mapping du stub démontrent ce besoin.
- `F_SEAL_SEAL` n'est pas ajouté : il n'apporte rien à l'invariant de taille
  requis ici et empêcherait une évolution ultérieure du jeu de seals.

Si `F_ADD_SEALS` échoue, le patch conserve le memfd et journalise que celui-ci
reste non scellé. Ce cas ne déclenche pas de sortie fatale ni de repli fichier :
le scellement est un durcissement, pas une condition fonctionnelle du backing.

## 5. Seccomp Android hôte : déclaré / démontré / inconnu

**Déclaré dans le code amont :**

- `arch/um/os-Linux/skas/process.c::init_stub_exe_fd()` tente déjà
  `memfd_create` pour le binaire exécutable du stub, avec repli vers un
  tempfile.
- Le commentaire de `tools/um-arm64/harness/verifybench.sh` signale qu'un
  Android 16 / S26 Ultra refuse l'`execve` d'un stub depuis un memfd et
  nécessite `stub_exe=<path>`. C'est une restriction d'exécution d'un memfd
  exécutable, pas une preuve de refus de `memfd_create` pour le memfd de
  données de physmem.

**Démontré dans le code UML :**

- Le filtre seccomp interne du stub est installé dans
  `arch/um/kernel/skas/stub_exe.c::real_init()`, après le démarrage du stub.
  Sa liste de syscalls autorisés ne comprend pas `memfd_create`.
- Ce filtre interne s'applique au processus stub, pas au processus hôte UML
  qui appelle `create_mem_file()` pendant l'initialisation. Il ne démontre
  donc ni autorisation ni interdiction par le filtre Android de l'application.

**Inconnu pour Ruraam à ce stade :**

- Aucun fichier de ce dépôt ne déclare la politique seccomp Android du
  processus applicatif hôte.
- Aucun test appareil de Ruraam n'a démontré que `memfd_create` est autorisé
  par le filtre Zygote / application sur les appareils visés.
- Le patch traite un refus éventuel (`EPERM`, `ENOSYS`, etc.) comme un
  échec memfd journalisé et retombe sur le tempfile. Il ne prétend pas que
  l'appel sera autorisé sur le S24+ ou sur un autre appareil.

Aucune affirmation de compatibilité appareil n'est faite dans cette tranche.

## 6. Risques et arbitrages

### Flash / writeback contre pression mémoire / LMK

Le tempfile actuel dans `filesDir` est adossé au stockage privé : les pages
sales peuvent participer au writeback hôte. Le memfd est adossé à shmem
(tmpfs) et évite le writeback direct de ce backing vers le fichier temporaire
sur flash. Cela ne signifie pas « zéro I/O » : la pression mémoire peut
entraîner du swap/zram selon la configuration Android.

Le compromis change :

- fichier sur flash : une partie de la pression peut se traduire en pages
  sales et writeback stockage ;
- memfd/shmem : la RAM invitée devient de la mémoire shmem hôte, potentiellement
  compressée/swappée ; sous forte pression, le LMK peut tuer le processus
  applicatif plutôt que de laisser le backing se dégrader par writeback.

Le memfd peut donc réduire les écritures flash liées au backing physmem, mais
augmenter la pression mémoire directement visible par Android. Aucun gain de
latence, de boot, de batterie ou de durée de vie flash n'est présumé.

### Autres risques

- Le repli fichier peut rester sur flash si `TMPDIR` est dans `filesDir` ;
  c'est le mode de compatibilité, pas une résolution du writeback.
- Le scellement peut être refusé par l'hôte ; le log doit alors être conservé
  avec les résultats de mesure.
- Le compteur global `/proc/vmstat` est bruité par l'activité système et peut
  être inaccessible à l'application. Une lecture impossible ne doit pas être
  remplacée par une estimation.
- Le patch n'évalue pas la sécurité générale de hostfs, l'arrêt UML ou les
  autres patchs Podroid.

## 7. Protocole A/B proposé pour la tranche C

Cette section est un protocole futur, pas une action autorisée dans la tranche A.
La tranche B (intégration CI APKarchy) précède la tranche C (mesure A/B) et
requiert son GO distinct. Les critères chiffrés ci-dessous servent à décider
l’adoption après la mesure C ; ils ne sont pas une porte préalable à B.

### Variables contrôlées

- Même appareil, même version Android, même build applicatif, même noyau patché,
  même configuration UML, même rootfs invité et même taille RAM.
- A/B avec le même binaire : **A** lance avec `UML_PHYSMEM_FILE=1`
  (tempfile historique) ; **B** lance avec la variable absente ou vide
  (memfd prioritaire).
- Garder le même `TMPDIR` dans les deux cas et vérifier le log du backing
  avant de retenir un échantillon.
- Appareil au repos, température et niveau de batterie consignés ; alterner
  l'ordre A/B pour limiter le biais thermique et les tâches de fond.
- Dix paires de mesures après deux démarrages de chauffe non comptabilisés.
  Conserver les logs bruts et les valeurs individuelles, pas seulement les
  médianes.

### Mesures par run

1. **Boot** : temps entre le lancement du processus UML et le marqueur invité
   `guest-ready`.
2. **Fork + exec** : exécuter le même microbenchmark invité, même nombre
   d'itérations, et mesurer médiane et p95. Le memfd physmem n'est pas supposé
   accélérer ce chemin.
3. **Écriture invitée + fsync** : écrire un payload fixe (par exemple
   256 Mio, ou la moitié de la RAM invitée si elle est inférieure) sur le
   stockage invité, puis appeler réellement `fsync(fd)` depuis un petit
   helper C. Mesurer la durée de l'écriture et du `fsync` séparément.
4. **Writeback hôte** : prendre des instantanés de `/proc/vmstat` avant
   l'écriture, immédiatement après `fsync`, puis après 30 secondes au repos.
   Enregistrer au minimum les deltas de `nr_dirtied` et `nr_written`, et
   les valeurs de `nr_dirty` / `nr_writeback` (jauges). Noter la taille de
   page hôte. Ces compteurs sont globaux : faire les runs appareil au repos
   et ne pas les présenter comme attribution exacte au seul processus UML.
   Si le fichier est inaccessible, le critère writeback reste non mesuré.
5. **Pression mémoire** : répéter avec une charge invitée contrôlée (par
   paliers documentés, sans dépasser la RAM cible), consigner `MemAvailable`,
   PSI si lisible, zram/swap si exposé, et les événements LMK / kill du
   processus. Ne pas provoquer une pression non bornée.
6. **Arrêt propre** : arrêter l'invité par le chemin normal, vérifier le code
   de sortie et les marqueurs d'arrêt propre ; recommencer à froid pour
   confirmer qu'aucun état temporaire ne bloque le redémarrage.

### Critères Go / No-Go proposés

**Critères d’adoption après la mesure C (ils ne conditionnent pas l’exécution de B) :**

- 10/10 démarrages B atteignent `guest-ready`, 10/10 arrêts sont propres,
  sans crash ni kill LMK ;
- le log confirme le memfd de la taille RAM attendue sur 10/10 runs B et le
  tempfile historique sur 10/10 runs A ; aucun repli inattendu n'est masqué ;
- le delta médian `nr_written` sur la fenêtre écriture + 30 s est réduit d'au
  moins 80 % en B par rapport à A, avec des paires cohérentes. Si les compteurs
  sont inaccessibles ou trop bruités pour conclure, le critère principal
  n'est pas satisfait ;
- aucune régression supérieure à 5 % sur la médiane boot, fork+exec ou
  fsync, et aucune régression supérieure à 10 % sur leurs p95 ;
- pas de hausse observable des kills LMK/OOM en B, ni d'échec supplémentaire
  d'arrêt propre sous pression mémoire.

**NO-GO** si une de ces portes échoue, si le memfd n'est pas sélectionné de
façon stable, si le writeback n'est pas mesurable, ou si le coût mémoire se
traduit par des kills / arrêts non propres. Les seuils sont des critères de
décision proposés, pas des résultats acquis.

### Rollback

Conserver le noyau précédent vérifié dans un emplacement distinct, avec son
SHA-256 et sa provenance. Installer le noyau candidat dans un emplacement
séparé ; ne jamais écraser l'artefact précédent. En cas de No-Go, repointer le
sélecteur vers le noyau précédent et vérifier son hash avant redémarrage.
Aucune opération sur le rootfs n'est nécessaire ni autorisée par ce protocole.

## 8. Vérifications réellement effectuées dans la tranche A

- Tête `main` vérifiée avant intervention : `710f3680442fa535bfb76ccb703e33c048c350e4`.
- La branche `feat/p2-memfd-physmem` a été créée depuis cette tête.
- Blob amont `arch/um/os-Linux/mem.c` récupéré au commit épinglé :
  `72f302f4d197f8d84fbf2242af3aa0ac57fc27c4`.
- L'empreinte Git calculée du fichier source local de vérification correspond
  exactement à ce blob amont.
- `git apply --check` du patch a réussi dans un worktree de vérification
  propre contenant ce fichier exact et aucun changement préalable.
- Limite de portée : le worktree de contrôle était minimal (le patch ne touche
  qu'un fichier), pas un clone intégral de tous les objets du noyau. Le contrôle
  valide les hunks contre le blob amont exact ; il ne constitue pas un build
  ni une validation de compilation.
- Relecture statique du diff complet et cohérence patch/documentation :
  effectuées avant publication.

Aucune compilation noyau, aucun test automatisé, aucune CI déclenchée
volontairement, aucun APK, aucune mesure appareil et aucune intégration
consommateur n'ont été effectués.

## 9. Porte suivante

Relecture Muse effectuée : aucun bloquant statique, réserves documentaires
mineures corrigées dans la tranche B. La tranche B (intégration CI APKarchy)
précède la tranche C (mesure A/B), laquelle attend un GO distinct de Rom.
Aucun autre lot n'est engagé.
