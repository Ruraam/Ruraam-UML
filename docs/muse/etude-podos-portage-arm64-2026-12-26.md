# Étude de portage ARM64 des patchs UML de PodUtils/podos

- Date : 2026-12-26
- Demandée par Rom : « Étude de portage ARM64 des patchs podos, poussée sur Ruraam-UML »
- Statut : étude documentaire uniquement. Aucun code porté, aucun build, aucun
  test matériel, aucune fusion. Chaque lot proposé ci-dessous exige un GO
  distinct de Rom avant exécution.
- Source étudiée : `PodUtils/podos`, branche `main`, commit
  `54e6f3583efab2038bd089045e15559fde4013d9`, en particulier
  `kernels/README.md`, `docs/design.md`, `TODO/PROGRESS.md` et le répertoire
  `kernels/linux/patches/linux-7.4/`.
- Cible : Ruraam-UML, noyau UML ARM64 pour Linux sur Android sans root ni KVM,
  base actuelle connue : Linux 7.2.0-rc4 + série `zalexdev/linux-um-arm64`
  (59 commits, aucun intégré upstream en 7.3/7.4, état relu le 2026-12-24),
  variantes K3-4 (SMP 4 vCPU, `seccomp=on`) et K5 (VirtIO debai-wl), page
  invité 16 Kio, HZ=100. Ces faits de base viennent de l'état Ruraam-UML
  connu ; ils n'ont pas été re-vérifiés ligne à ligne dans le code du noyau
  pour cette étude.

## 1. Verdict en une phrase

podos ne fournit pas un noyau utilisable par Ruraam-UML — sa cible UML est
x86_64 uniquement, pour hôte Linux classique, sans Android ni Bionic — mais
sa série de patchs UML est majoritairement écrite dans le code générique
`arch/um`, pas dans le code x86 : c'est donc un réservoir de correctifs et
d'optimisations largement transposables à l'ARM64, à condition de les
rebaser sur notre base, de réécrire la politique d'hôte pour Android, et de
re-mesurer sur le S24+ avant toute promesse de gain.

## 2. Ce que podos a construit

podos est la distribution de PodUtils : un seul arbre noyau (Linux 7.4) et un
seul userland (Debian 13 épinglé), déclinés pour chaque façon d'exécuter un
noyau : natif x86_64/arm64, KVM, PVM, UML, QEMU TCG multi-architectures,
Linux sur WebAssembly (unkernel), LKL. Les artefacts sont reproductibles,
signés (cosign keyless, `SHA256SUMS`), accompagnés de manifestes
`artifact.json`, et chaque release embarque les résultats de ses boot checks
et de ses benchs par cible.

La cible qui nous concerne est `uml-smp` : UML statique, SMP en mode seccomp
(images de confiance uniquement), mode ptrace 1 CPU en repli pour le code non
fiable, réseau par le pilote vectoriel (transport `bess` sur socket Unix,
servi par un stack TCP/IP userspace type slirp4netns/passt, sans
`/dev/net/tun` ni root). Elle empile environ 121 patchs sur Linux 7.4
(liste exacte dans `kernels/README.md`, cible `uml-smp`). Deux variantes
voisines existent : `uml-smp-bbr3` (13 patchs BBRv3 en opt-in) et
`uml-inproc` (série séparée d'environ 60 patchs : le noyau invité tourne
dans le processus de chaque programme invité, x86 avec FSGSBASE).

Le projet est jeune (créé le 2026-12-01, 1 595 commits et 38 releases au
2026-12-26, aucun fork ni étoile) et manifestement piloté par agents, avec
une documentation d'une densité inhabituelle : chaque patch porte un en-tête
motivé, un « Review » qui nomme les risques, et un « Reproducer » qui pointe
le boot check qui le prouve. Le TODO public affiche 48 entrées ouvertes,
23 partielles, 162 fermées : les limitations sont écrites, pas cachées.
C'est un niveau de preuve documentaire comparable à ce que Ruraam-UML vise,
et leur harness de boot/bench par release est directement inspirant pour
notre Phase 1 (releases reproductibles, protocole de benchmark).

## 3. Les mesures podos, et ce qu'elles ne prouvent pas chez nous

Mesures podos sur hôte x86_64 (conteneur cloud 4 vCPU, noyau hôte 6.18),
avant/après leur série seccomp (patchs 0014 à 0023) :

| Opération | Avant | Après |
| --- | ---: | ---: |
| Appel système (`getppid`) | 29,3 µs | 4,8 µs |
| `clock_gettime` via vDSO | 28,5 µs | 74 ns |
| Page fault | 44,6 µs | 7,8 µs |
| `fork`+`wait` | 1,06 ms | 0,29 ms |
| `fork`+`exec` | 1,87 ms | 0,54 ms |

Et sur la mémoire : après libération de 256 Mio dans l'invité, le fichier
mémoire hôte passe de 341 à 97 Mio en 0,6 s (page reporting, patch 0040),
contre 332 Mio sans le patch.

Trois réserves obligatoires avant de transposer ces chiffres :

1. L'essentiel du gain sur l'appel système vient du **spin** avant le
   hand-off futex (patch 0017) : avec `uml_spin=0`, l'appel système repasse
   à 30,0 µs sur leur hôte. Spinner sur un téléphone coûte batterie et
   thermique ; la politique de spin Android est à concevoir, pas à copier.
2. Leur pinning CPU (patch 0033) suppose des cœurs hôtes homogènes et
   disponibles. L'Exynos 2400 du S24+ est hétérogène (big.LITTLE), Android
   restreint les cpusets des applications, et épingler un stub sur un
   petit cœur peut coûter plus que ça ne rapporte.
3. Notre goulot mesuré (fork+exec environ 3,3× plus lent sous UML, Backend19)
   n'a pas été re-mesuré avec leur protocole. Aucun gain chiffré n'est
   transférable : seuls les mécanismes le sont, et chaque lot devra porter
   son bench avant/après sur S24+, protocole alterné, médianes et écarts.

## 4. Méthode de classement

Chaque patch de la cible `uml-smp` est classé dans une des catégories :

- **A — Transposable** : code générique `arch/um` ou générique noyau,
  portage = rebase sur notre base + adaptation mineure + test.
- **B — Concept transposable, réécriture nécessaire** : le mécanisme vaut
  pour ARM64/Android, mais le code ou la politique d'hôte doit être
  réécrit (page 16 Kio, Bionic, SELinux, cpuset, thermique).
- **C — Spécifique x86** : sans objet tel quel ; équivalent ARM64 à
  concevoir séparément si le besoin est prouvé.
- **D — Hors périmètre** : autre cible podos, ou décision déjà arbitrée
  chez nous dans l'autre sens.
- **V — À vérifier chez nous d'abord** : le défaut ou le manque peut déjà
  être corrigé, absent ou différent dans notre base 7.2-rc4 + zalexdev ;
  aucun portage avant un reproducer sur notre noyau.

Le classement repose sur les noms de patchs, leurs en-têtes lus pour les
patchs structurants (0017, 0023, 0030, 0040, 0067, 0068, 0070, 0131) et la
documentation `kernels/README.md`. Ce n'est pas un audit ligne à ligne des
121 patchs : la première étape de chaque lot proposé est la lecture complète
du ou des patchs visés, confrontée au code ARM64 réel.

## 5. Inventaire par famille

### 5.1 Hand-off seccomp, stubs et création de processus (notre goulot fork+exec)

| Patch | Objet | Classe |
| --- | --- | --- |
| 0014 | Lier le stub sans `-n` | V (chaîne de lien ARM64/Bionic à vérifier) |
| 0015 | Masquer le signal IPI paresseusement | A |
| 0016 | Le stub garde le FD mémoire physique | A, avec la réserve confiance §7 |
| 0017 | Spin avant hand-off futex, réveil seulement si l'autre dort | B (politique spin Android à réécrire) |
| 0019 | Un stub commuté dort au lieu de spinner | A |
| 0020 | Recycler les processus stub des MM détruits (pool de 8) | A |
| 0022 | Spin adaptatif | B (même réserve que 0017) |
| 0033 | Épingler CPU UML et stub sur des CPU hôtes (`uml_pin`) | B (big.LITTLE, cpuset Android) |
| 0035 | Correctifs de revue : drainer le pool, nettoyer un stub réutilisé | A (indissociable de 0020) |
| 0039 | Le filtre seccomp du stub vérifie les arguments de ses appels | B (arguments et numéros d'appels ARM64) |
| 0055 | Un stub du pool ne garde pas sa pile de démarrage | A |
| 0066 | Kick dédié pour arrêter le code invité (prérequis threads) | A |
| 0067 | Threads d'un processus invité en parallèle (`uml_threads`) | A/B (code générique + `arch/x86/um` à porter) |
| 0074 | Mots du hand-off dans une seule ligne de cache | A |
| 0076 | Handler du stub sans alignment check | C (x86) |
| 0078 | Le stub ne crée des threads qu'avec `uml_threads` | A |
| 0111 | Un stub du pool garde peu de mappings de son dernier processus | A |
| 0132 | Le spin interroge le check d'hôte pour les CPU disponibles | B |
| 0135 | Terminer un stub sans ptrace en mode seccomp | A |
| 0171 | `current` et numéro de CPU en une instruction | V (dépend du port ARM64) |
| 0172 | Pas de verrou sur le chemin vers le code invité si rien à synchroniser | A |
| 0178 | Un stub ne fait aucun batch sans tous ses FD | A |

Le point dur est 0067 : aujourd'hui, un processus invité multithread n'a
qu'un processus hôte et un tourniquet, donc ses threads tournent un par un
quel que soit le nombre de vCPU. Quatre threads qui calculent font le
travail d'un seul. Pour OpenCode, les compilateurs et tout userland moderne
dans DebAI/APKarchy, c'est probablement le gain fonctionnel le plus
important de toute la série — mesuré chez eux : calcul 4 threads environ
4× plus rapide, appels système environ 5×, mais mmap/munmap intensif
parfois 2× plus lent selon l'hôte, d'où l'opt-in `uml_threads=N`, défaut 1.
Il exige d'abord la correctness TLB du §5.2.

### 5.2 Mémoire virtuelle, TLB et correctness SMP

| Patch | Objet | Classe |
| --- | --- | --- |
| 0018 | PTE présente sans accès : démapper plutôt que `PROT_NONE` | A/V |
| 0021 | Une vieille PTE ne donne aucun accès hôte, exec inclus | A/V |
| 0024 | `set_ptes` avance le PFN d'une page | V (bug 7.4 ou aussi 7.2 ?) |
| 0027 | Pas de boucle de fault ni SIGSEGV quand l'hôte refuse un mapping (`vm.max_map_count`) | A/V |
| 0028 | Remapper une page seulement sur fault parasite | A/V |
| 0030 | THP PMD 2 Mio, un seul mapping hôte | B (page invité 16 Kio : feuille PMD et contiguïté à repenser) |
| 0036 | `user_page()` lit PMD et PTE une fois | A |
| 0037 | Un flush TLB attend le stub et les copies user du MM (shootdown) | V puis A — **prioritaire** |
| 0048 | La sync des mappings retire sa marque atomiquement | V puis A |
| 0052 | `pgd_alloc` exécute le constructeur que `pgd_free` défait | V (bug 7.4 documenté) |
| 0053 | Saut vers une page sans exec : SIGSEGV au lieu de boucle | V puis A |
| 0060/0061 | MM dont le stub ne démarre pas ; tâche d'un stub mort sans verrou | A/V |
| 0062 | Compléter les données de page fault cachées par l'hôte | V (gVisor chez eux ; Android ?) |
| 0069/0173 | L'hôte remplit d'un coup les mappings de mémoire écrite | A |
| 0100–0103 | Marques PMD/upper, flush de MM entier, fault sous verrou PMD | V puis A |
| 0110 | Base de segment hors adresses user refusée | C (x86) |
| 0121 | Folios privés 16–64 Kio par défaut | B (interagit avec notre page 16 Kio) |
| 0151 | Une copie vers un programme re-faute si la page a disparu | A/V |
| 0164 | Barrières SMP comme sur x86 natif | C, équivalent ARM64 à auditer (modèle mémoire plus faible : plus critique, pas moins) |

0037 mérite d'être lu en premier : avant ce patch, chez podos, un thread
sur un autre CPU écrivait dans des pages qu'un collapse THP ou une
compaction avait copiées ailleurs — écritures perdues, jusqu'à un tick
après le flush. Si notre base ARM64 SMP a le même trou, c'est un bug de
correctness silencieux dans K3-4/K5 aujourd'hui, avant toute optimisation.
Même logique pour 0056 (§5.5, idle) et 0027 (SIGSEGV au plafond de
mappings hôte). Ces trois-là sont des audits à reproducer chez nous, pas
des portages à l'aveugle.

### 5.3 Mémoire hôte : rendre la RAM à Android

| Patch | Objet | Classe |
| --- | --- | --- |
| 0034 | Fichier mémoire sur tmpfs quand `TMPDIR` est sur disque | B (chemins Android, `/dev/shm` absent) |
| 0040 | Page reporting : percer le fichier mémoire des blocs libres | A/B (support `fallocate` punch sur le FS de l'app à prouver) |
| 0065 | Memfd pour la mémoire invitée si aucun tmpfs utilisable | B (memfd sous SELinux/Bionic à prouver) |
| 0070 | `um_host_free` : le cache invité fait de la place à l'hôte | B (MemAvailable et limites cgroup lisibles depuis une app ?) |
| 0143 | Un thread hôte perce les trous du page reporting | A |
| 0044 | zswap : page incompressible vers le swap device | V (notre config zswap/zram) |
| 0165/0200 | Reclaim memcg et page_alloc avant l'OOM killer | V (générique mm, intérêt selon config) |

C'est la famille la plus « téléphone » de la série. Aujourd'hui, un invité
qui a touché 4 Gio une fois les garde côté hôte jusqu'à l'arrêt ; Android
répond par le LMK qui tue l'application. 0040 rend les blocs libres,
0070 surveille la pression hôte et rend aussi du page cache, avec réserve
configurable et retour des pages quand la place revient. Ensemble, ils
transforment `mem=` d'une réservation de fait en plafond négocié. Les
inconnues sont Android : `fallocate(FALLOC_FL_PUNCH_HOLE)` sur le stockage
interne (F2FS/ext4 selon appareil), memfd autorisé pour une app, lecture de
`/proc/meminfo` et des limites cgroup depuis le sandbox applicatif. Chaque
inconnue se tranche par un test borné sur le S24+, pas par débat.

### 5.4 Disque (ubd), hostfs et réseau vectoriel

| Patch | Objet | Classe |
| --- | --- | --- |
| 0046 | Petit buffer pipe ubd (aide de test) + compteur de requeues | A (outil de qualification) |
| 0047 | Bitmap COW sur disque : bits des écritures requeue/échouées | V (si COW utilisé chez nous) |
| 0049 | Carte des zones modifiées du disque (checkpoint) | B (réserve : snapshots) |
| 0050 | Flush invité = sync du fichier hôte | A/V |
| 0080/0081 | ext4 : discard en ligne borné, remount nodiscard | V (DebAI ext4 ; APKarchy Btrfs exclusif arbitré, ne pas rouvrir) |
| 0082 | Discard ubd sans COW en un appel hôte | A |
| 0083–0085 | hostfs : propriétaire unique, confinement du partage, xattrs user | A/B (partages DebAI) |
| 0086 | Un disque grandit pendant que l'invité tourne | A |
| 0122 | Flush ubd sans bloquer les autres requêtes | A |
| 0140 | Un appel qui attend le disque hôte ne bloque aucun CPU | A |
| 0142 | Bitmap COW lu via buffer | V |
| 0180–0182/0184 | hostfs : longueur, limite de taille, inode, cohérence nom/fichier | V puis A (pertes de données documentées chez eux) |
| 0002 | Pilote réseau vectoriel lié statiquement | V |
| 0011 | Vector : timer TX après down/up, double free, use-after-free | V puis A |
| 0071 | Aucun device réseau non demandé au boot | A (sobriété) |
| 0123 | Statistiques vector sans arrêter le CPU | A |
| 0127–0129 | Pair bess redémarrable, octets en vol, file pleine sans poll | A/B (pair = processus Android) |
| 0190 | Pas de tunnel fallback dans un nouveau netns | V |

Le réseau `bess` + stack userspace est la voie sans tun ni root qu'Android
impose de toute façon ; 0127 (le pair peut mourir et revenir sous un invité
en marche) correspond exactement au cycle de vie d'un processus Android
tué puis relancé. À confronter à ce que DebAI/APKarchy utilisent déjà
avant de décider.

### 5.5 Cycle de vie, hôte hostile et comptabilité

| Patch | Objet | Classe |
| --- | --- | --- |
| 0005 | Mode userspace rapporté dans le log noyau | A (diagnostic) |
| 0012 | Tick en code user invité compté en temps user | V — confronter à K1/K1bis, notre dette K1ter |
| 0013 | Poweroff en contexte noyau sur SIGTERM/SIGINT hôte | A/B (signaux Android, arrêt propre) |
| 0051 | Fault noyau sur entrée d'exception table vers son fixup | C (x86), équivalent ARM64 à vérifier |
| 0056 | Idle SMP : un SIGIO juste avant le sommeil le termine | V puis A — **prioritaire** (requêtes disque jusqu'à 18,6 s chez eux) |
| 0059 | SIGTERM/SIGINT termine l'invité avec ses données sur disque | A/B |
| 0063 | Un trap seccomp dit le numéro et l'adresse de l'appel | B (ARM64) |
| 0064 | `/proc/cpuinfo` montre le CPU hôte | B (format ARM64, détection systemd) |
| 0073/0126 | gVisor | D (pas notre hôte) |
| 0075 | Un irq_work n'attend pas le tick | A/V |
| 0120 | Le CPU qui sort arrête d'abord les autres | A/V |
| 0125 | 250 ticks par seconde | D en l'état : HZ=100 est notre décision, à re-arbitrer seulement avec mesures énergie/latence |
| 0130 | Une liste de codes de sortie pour le lanceur | A (contrat lanceur, très Ruraam) |
| 0131 | Tester ce que l'hôte refuse avant de démarrer, `--check-host` | B — **forte valeur Android** |
| 0133 | Aucun segment du programme writable+executable | B (W^X, politique Android) |
| 0134 | Une ligne quand l'hôte refuse le processus d'un stub | A |
| 0170 | Une entrée d'interruption reste allouée | A/V |
| 0174 | Registres FP restent dans le stub (ptrace) | C/B |
| 0175–0177 | Événements SIGIO par handler, check d'hôte, mode choisi | A/B |
| 0029/0031/0032/0150 | Instructions string, small code model, SIMD CRC/crypto, heap NX | C (x86) ; équivalents ARM64 NEON à mesurer si besoin prouvé |
| 0112 | Routine xor choisie par courte mesure | A/V |

0131 est peut-être le patch le plus rentable hors performance : sonder
l'hôte avant de démarrer, échouer avec une ligne et un code de sortie fixe
(14 refusé, 15 insuffisant), et offrir `--check-host` au lanceur. Android
est l'hôte hostile par excellence (SELinux, seccomp applicatif, limites de
processus, phantom process killer) ; aujourd'hui nos échecs de démarrage se
diagnostiquent au log, après coup. Même famille : 0013/0059 pour l'arrêt
propre quand Android tue ou que l'utilisateur ferme, en cohérence avec
l'invariant « redémarrage sur PRoot après crash » côté DebAI.

### 5.6 vDSO et horloge

| Patch | Objet | Classe |
| --- | --- | --- |
| 0023 | vDSO invité lit l'horloge via le vDSO hôte | B (réécriture ARM64) |
| 0042 | Le stub ne garde que le vDSO hôte, SIGBUS vers l'invité | B |
| 0043 | SIGBUS invité reçoit sa vraie adresse de fault | B |
| 0054/0057 | Pages stub en fin d'espace d'adressage, vDSO déplacé au-dessus | B (ASLR Android, `personality()` refusé) |
| 0162 | Horloge hôte en mode ptrace aussi | B/D selon §5.8 |

Le mécanisme suppose que l'horloge hôte est lisible sans trap
(`arch_sys_counter` est dans leur liste blanche, bon signe pour ARM64) et
que le vDSO hôte reste mappé dans chaque stub au-dessus de `TASK_SIZE`.
Sous Android/Bionic, l'adresse et le contenu du vDSO, l'accès au compteur
système depuis un processus applicatif et la géométrie d'adressage avec
page 16 Kio sont à établir par un spike. Gain potentiel élevé
(`clock_gettime` sans trap), risque de conception réel : lot séparé,
après le hand-off.

### 5.7 `hostdev=` : devices hôtes dans l'invité (GPU)

0068 + 0186–0188 : les `ioctl`/`mmap` d'un device caractère hôte
s'exécutent dans le processus stub du programme invité, mémoire à la même
adresse, donc pointeurs valides tels quels. Prouvé chez eux sur NVIDIA
(CUDA/PyTorch, forme antérieure du patch) ; la forme actuelle n'a pas
encore tourné sur GPU selon leur propre en-tête. Limites écrites : appels
qui créent un FD en échec (donc export DMA-BUF impossible), mémoire
retenue par le driver connue pour NVIDIA seulement, tout l'invité partage
le device.

Pour Ruraam : c'est une référence de conception pour l'accès Xclipse
(G4), pas un raccourci. Le driver Mali/Xclipse d'Android, SELinux sur les
nœuds device depuis une app, et l'absence d'export DMA-BUF ferment
probablement la voie directe ; debai-wl reste notre fondation graphique
arbitrée. Classe B/D : réserve documentée, aucun lot sans spike SELinux
préalable sur S24+.

### 5.8 Mode ptrace durci, BBRv3, uml-inproc, autres cibles

- 0160–0163 (ptrace : stub sans FD mémoire entre batches, filtre seccomp
  du stub, `seccomp=never` explicite) : durcissement pour code invité non
  fiable. Notre modèle est mono-utilisateur de confiance sur le téléphone
  de Rom ; valeur réelle seulement si Ruraam-UML vise un jour des images
  tierces non fiables. Classe D/réserve, sauf 0163 (nommer le mode et ses
  garanties dans le log) qui est de la bonne hygiène de contrat.
- BBRv3 (13 patchs, variante opt-in) : hors périmètre mobile actuel.
  Classe D.
- uml-inproc (environ 60 patchs) : architecture différente (noyau dans le
  processus de chaque programme, réécriture des instructions syscall en
  sauts, x86/FSGSBASE). Idées à garder en réserve conceptuelle
  (limites mémoire vraies, OOM honnête), aucun portage envisageable à
  horizon visible. Classe D.
- 0001/0003/0004/0006/0007/0008/0009/0090/0113 (loongarch, packaging .deb,
  rtc, outils x86, drm/msm, riscv, tracing) : autres cibles podos.
  Classe D. Note : 0009 touche drm/msm (Adreno), sans rapport avec
  Xclipse.

## 6. Le problème de base : 7.4 chez eux, 7.2-rc4 chez nous

Tous ces patchs sont écrits contre Linux 7.4. Notre base qualifiée est
7.2.0-rc4 + zalexdev, série en fin de vie depuis le 2026-11-01, et la
recommandation déjà sur la table (2026-12-24, non arbitrée) est un rebase
distinct vers la LTS 7.3 sur GO de Rom, 7.4 écarté. Porter des patchs
podos sur 7.2-rc4 puis rebaser, c'est payer deux fois les conflits.

Séquence recommandée par cette étude (recommandation Muse, pas décision) :

1. **Audits de correctness d'abord, sur la base actuelle** : reproduire ou
   écarter chez nous les défauts 0037, 0056, 0027, 0180–0184, 0011 avec
   des tests inspirés de leurs boot checks. Si un défaut est présent dans
   K3-4/K5, son correctif minimal se porte sur la base qualifiée sans
   attendre le rebase : c'est un bug en production chez Rom, pas une
   optimisation.
2. **Décision de base ensuite** : le rebase 7.3 LTS (ou autre arbitrage de
   Rom) devient le socle des portages de performance, qui sont les plus
   gros et les plus conflictuels.
3. **Portages par lots mesurés** (§8), jamais la série entière d'un coup :
   121 patchs d'un bloc rendraient toute régression inattribuable, ce qui
   viole notre règle d'un lot validé à la fois.

## 7. Confiance et sécurité : ce que le mode seccomp implique

podos l'écrit noir sur blanc : en mode seccomp, le stub garde le FD du
fichier mémoire physique (patch 0016), donc tout code invité peut en
principe lire et écrire toute la mémoire invitée, noyau compris. Chaque
utilisateur local de l'invité est root de l'invité. Leur réponse : images
de confiance seulement en seccomp, ptrace + sandbox externe pour le reste.

Chez nous, l'invité est le Linux personnel de Rom sur son téléphone :
le modèle de confiance est cohérent, à condition de l'écrire dans le
contrat Ruraam-UML (ce que 0005/0163 font chez eux : le log dit le mode et
ce qu'il vaut). En revanche, toute fonction future « lancer une image
tierce » hériterait de cette frontière : à nommer dès maintenant pour ne
pas la découvrir après.

## 8. Lots proposés, dans l'ordre, aucun lancé

Estimations en jours-ingénieur, non mesurées, pour un exécutant type SubQ
avec relecture Muse et qualification S24+ par Rom. Chaque lot : lecture
complète des patchs, reproducer avant correctif, bench avant/après alterné
sur S24+ quand il y a un gain revendiqué, limitations écrites.

- **Lot P0 — Audit correctness SMP/idle/hostfs** (0037, 0048, 0056, 0027,
  0028, 0100–0103, 0180–0184, 0011) : tests de reproduction sur K3-4/K5,
  verdict défaut par défaut, correctifs minimaux seulement pour les
  défauts prouvés. 3–6 jours. C'est le seul lot qui peut révéler un bug
  actuel ; il ne dépend pas de la décision de base.
- **Lot P1 — Rendre la RAM à Android** (0040, 0143, 0070, 0065, 0034) :
  spikes hôte d'abord (punch hole, memfd, MemAvailable/cgroup depuis
  l'app), puis portage. 4–8 jours. Gain attendu : survie sous pression
  mémoire, pas de la vitesse brute.
- **Lot P2 — Hand-off et pool de stubs** (0020, 0035, 0055, 0111, 0015,
  0019, 0074, 0172, 0178, puis 0017/0022 avec politique spin Android
  bornée et désactivable, défaut à arbitrer par Rom après mesure
  batterie/thermique). 5–10 jours. C'est le lot fork+exec.
- **Lot P3 — Threads parallèles** (0066, 0067, 0078), après P0 et P2 :
  opt-in `uml_threads`, défaut 1, mesures compilation/OpenCode et
  mmap intensif. 5–10 jours, le plus risqué en correctness.
- **Lot P4 — Contrat d'hôte** (0131, 0130, 0134, 0005, 0013, 0059) :
  `--check-host`, codes de sortie, arrêt propre. 3–5 jours. Bénéfice
  lanceur immédiat, risque noyau faible.
- **Lot P5 — Réseau bess durci** (0011 si non fait en P0, 0127–0129,
  0123, 0071), seulement si le chemin réseau actuel le justifie après
  confrontation à DebAI/APKarchy. 3–6 jours.
- **Lot P6 — vDSO horloge ARM64** (concept 0023/0042/0043/0054/0057) :
  spike Bionic/compteur d'abord, portage seulement si le spike prouve la
  géométrie. 4–8 jours après spike.
- **Réserve** : hostdev/Xclipse, THP 0030, folios 0121, ptrace durci,
  BBRv3, uml-inproc, HZ=250. Aucun sans décision explicite nouvelle.

## 9. Licence et attribution

Le dépôt podos est sous 0BSD, mais les patchs modifient le noyau Linux :
leur réutilisation relève de la GPL-2.0 du noyau, cohérente avec la
politique déjà écrite dans `UPSTREAM.md` (source correspondante complète
avec chaque release binaire). Chaque patch repris garde son en-tête
d'origine et est classé « local fix » ou « backport » selon la provenance
réelle, avec le commit podos épinglé. Aucun patch ne doit être repris sans
son reproducer ou un équivalent ARM64.

## 10. Limitations de cette étude

- Lecture des en-têtes des patchs structurants et de la documentation
  podos, pas audit ligne à ligne des 121 patchs ni de leur code de boot
  check complet.
- Aucun build, aucun test sur S24+, aucune mesure : tous les chiffres
  cités sont ceux de podos sur x86_64, avec leur protocole.
- L'état de notre base (7.2-rc4 + zalexdev, K3-4/K5, page 16 Kio, HZ=100)
  vient de la mémoire de projet au 2026-12-26 ; les classes V existent
  précisément pour les points à re-vérifier dans le code avant tout lot.
- Les estimations de lots sont des ordres de grandeur d'ingénierie, pas
  des engagements.

## 11. Décision demandée à Rom

Rien n'est lancé par cette étude. Les arbitrages qui débloquent la suite :

1. GO ou non pour le lot P0 (audit correctness, lecture + tests, aucun
   portage de performance).
2. Arbitrage de base (rester 7.2-rc4 qualifiée, rebase 7.3 LTS, autre),
   qui conditionne P1 à P6.
3. Politique spin Android si P2 est un jour validé : défaut éteint,
   borné, ou adaptatif — après mesures, pas avant.
