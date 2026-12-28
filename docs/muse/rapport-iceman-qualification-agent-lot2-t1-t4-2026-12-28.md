# Rapport qualification agent APKarchy lot 2 — T1→T4 (2026-12-28)

Mandat : `docs/muse/mandat-iceman-qualification-agent-lot2-2026-12-28.md` (Ruraam/Ruraam-UML, branche `docs/audits-muse`, `origin/docs/audits-muse@df6b8ac`).
Exécution : appareil SM-S926B (e2s) via ADB `127.0.0.1:35119` (reconnecté si besoin). Qualification faite dans l'ordre T1→T4.
Aucune modification rootfs, aucun bouton de maintenance (Installer/Retirer watcher P4, réparation rootfs, déploiement/restauration agent), aucun redéploiement agent, aucune installation/désinstallation/`pm clear`, aucun test memfd, aucun changement noyau/config/pin. Aucune fusion/publication/correctif.

## Préambule / état initial (preuves `00-*`, `01-*`)

- APK : `dev.ruraam.apkarchy` versionCode 4 / versionName 0.1.2, SHA-256 `cd8168e728bedcd3efada95fd1a4004ad1c85de6070c8425e7cebf890ae1459c` (`00-apksigner.txt`), certificat `c5bddb73ae95f702fedf1be3f6779a3f8d32d4ed45532d206313e0d4ef1ec18f` (`00-package.txt`).
- Rootfs : `19793969152` octets ; marqueur `files/guest/rootfs.release.sha256` = `349f4a4922186f76d9a43bdbbeba44c6bde0ec46e35be5ddb5a76c28617f4937` (`00-appdata.txt`).
- Boot normal prouvé (`01-after-boot-state.txt`, `01-hostfs-and-log.txt`) : `debai-wl: listening on /data/user/0/dev.ruraam.apkarchy/files/uml-runtime/vhost.sock`, `APKARCHY_DEBAI_BACKEND_READY=1`, `APKARCHY_STATE=guest-ready-systemd`, agent `event-release v3` prêt sur `/run/apkarchy/wayland-0`, console tty1 Omarchy avec `apkarchy login:`. PIDs au boot : app 31425, backend 31670, noyau UML 31689.

## T1 — Idle / CPU au repos

### Protocole
- Guest démarré, agent prêt, aucun client graphique actif au-delà de l'état normal de l'app.
- Mesure de référence retenue : **T1e** (fenêtre propre 67,192 s, pas d'interaction, app au premier plan avant mesure, pas de croissance journal). Les mesures T1/T1b/T1c/T1d existent dans les logs mais sont contaminées par observation/UI/logcat (croissance journal observée pendant ces fenêtres) ; elles ne sont pas utilisées comme verdict.
- Mesure 10 min : **non exécutée** (pas d'acceptation explicite de Rom dans la fenêtre de qualification).

### Commandes / méthode (brutes dans fichiers)
- Échantillonnage CPU via `/proc/<pid>/stat` (ticks utime/stime) pour backend `libdebaivhost.so` (pid 31670), noyau UML `libuml-k5.so` (pid 31689), app (pid 31425), et enfants `uml-userspace` (ppid 31689). Taille journal via `wc -c -l files/logs/uml.log` avant/après + vérification préfixe identique. Recherche `release_wait` / `APKARCHY_PRESENTER_RETIRING` dans le journal. `ps -A` snapshots.
- Artefacts : `T1e-idle-60s-raw.txt`, `T1e-procs-start/end.txt`, `T1e-log-start/end.txt`, `T1e-host-start/end.txt`, `T1e-foreground-start/end.txt`, `T1e-analysis.txt`, `T1e-state.txt`, `T1e-logcat-after.txt`.

### Chiffres bruts (T1e, référence)
Source : `T1e-analysis.txt`
- Durée : 67,191956 s (61 échantillons).
- CPU backend (`libdebaivhost.so`, pid 31670) : ticks 0 -> 0, delta 0, **0,00 s, 0,00 % d'un cœur**.
- CPU noyau UML (`libuml-k5.so`, pid 31689) : ticks 36895 -> 39769, delta 2874, **28,74 s, 42,77 % d'un cœur**.
- CPU app (pid 31425) : ticks 4555 -> 4699, delta 144, **1,44 s, 2,14 % d'un cœur**.
- Enfants `uml-userspace` (agrégé sur snapshot) : delta total 570 ticks, **5,70 s, 8,40 % d'un cœur** (dominant pid 32197 delta 495 ticks = 4,95 s = 7,29 % ; autres 1-66 ticks). `gone_children` observés pendant fenêtre : `['30911','30940']` (churn processus invité, pas orphelins APKarchy).
- Journal `files/logs/uml.log` : 93077 -> 93077 octets, delta **0** ; 1362 -> 1362 lignes, delta **0** ; préfixe identique.
- `release_wait` occurrences : **0**.
- `APKARCHY_PRESENTER_RETIRING` : 68 (compteur historique total dans le log, pas une croissance pendant T1e ; log inchangé).
- État final T1e : `guest-ready-systemd`, pid 31689, app au premier plan, aucun processus orphelin détecté (`T1e-state.txt`).

### Verdict T1
**PASS (fenêtre 67 s propre).** Critère lot 1 visé éliminé sur la fenêtre mesurée : backend à 0 % CPU, aucune croissance journal, aucun `release_wait`. Le CPU noyau UML ~42,8 % d'un cœur reste présent (coût noyau/guest, hors bug de polling agent observé historiquement) ; le dominant uml-userspace pid 32197 représente 7,29 % sur la fenêtre. Réserve : mesure 10 min non réalisée (non acceptée explicitement). Les mesures T1/T1b/T1c/T1d sont conservées mais non concluantes comme référence repos à cause de contamination par observation/UI.

## T2 — Reconnexions répétées

### Protocole
- Partie A : 10 cycles détach/rattache Presenter via `adb shell input keyevent KEYCODE_HOME` puis `adb shell am start -W -n dev.ruraam.apkarchy/.MainActivity`, avec vérification après chaque cycle (agent prêt, backend vivant, noyau vivant, pas d'orphelin, pas d'erreur host nouvelle).
- Partie B : 10 cycles connexion/déconnexion client P4 (`Probe P4` → `8 frames`), chaque probe attendu PASS `clean_disconnect=1`, avec même vérification santé après chaque cycle.
- Arrêt au premier blocage réel prévu ; les scripts ont été interrompus sur des faux positifs de classification puis repris après inspection des logs bruts.

### Commandes / méthode
- Harness : `/tmp/opencode/t2_resume2.py` (fonctions ADB/UI/processus) + scripts T2 dans `/tmp/opencode/` (journaux `T2/run.log`, `T2/run-partB-resume*.log`).
- Vérification processus : `ps -A` filtré u0_a395, contrôle app/backend/kernel/uml-userspace, absence d'orphelins.
- Preuves par cycle : `T2/T2-cycle-01..10-*.txt`, `T2/state-cycle*-*.txt`, `T2/T2-probe-cycle-01..10-*.txt`, `T2/state-probe*-after.txt`, dumps UI/XML.

### Chiffres bruts
- Partie A : **10/10 cycles PASS**. Presenter `generation/request` observé de 13/26 à 23/45 (10 rattachements). Chaque cycle : `state=guest-ready-systemd`, backend/noyau vivants, `proc_problems=none`, aucune nouvelle erreur host.
- Partie B : **10/10 probes PASS**. IDs `p4-probe-1-1` à `p4-probe-1-10`, 8 frames chacun, `WL_PROBE_PASS ... clean_disconnect=1` pour chaque probe. État sain après chaque cycle ; Presenter resté gen 23 pendant Partie B.
- Drops host observés (explicites, comptés) : `APKARCHY_PRESENT_DROPPED ... reason=staging-pool-exhausted` total 18 sur la campagne Partie B (ex. cycle 2 = 2 drops, cycles 4-9 = 3, cycle 10 = 1). Drops agent TX explicites `transport: every slot is still held, frame dropped` observés (ex. cycle 1 = 2, cycle 4 = 3, cycle 5 = 3, cycle 6 = 3, cycle 7 = 3, cycle 8 = 3, cycle 9 = 3, cycle 10 = 3) — drops explicites, pas perte silencieuse.
- Faux positifs ayant interrompu le harness (conservés) : `FAIL-c1-ui-dialog*.txt` / classification sur `PROBE_REQUESTED timeout_ms=5000` (timeout lecture Wayland, pas un échec probe) et sur lignes `frame dropped` explicites. Reprise après inspection : aucun blocage réel.
- État final T2 (sain) : `state=guest-ready-systemd`, pid 31689, `agentlog_ok=True`, `guestready_ok=True`, `proc_problems=none`, `uml-userspace` children 21 (`T2/state-probe10-after.txt`). Log uml final Partie B : 163085 octets (delta +69827 sur la reprise B).

### Verdict T2
**PASS.** 10/10 détach/rattache Presenter + 10/10 probes 8 frames avec déconnexion propre (`clean_disconnect=1`) sans blocage. Aucun orphelin, backend/agent vivants après chaque cycle. Drops observés = explicites (`staging-pool-exhausted`, `every slot is still held, frame dropped`), comptabilisés/visibles, pas silencieux.

## T3 — P4 D detach/attach sous charge

### Protocole
- Préflight : MainActivity au premier plan, `Awake`, `guest-ready-systemd`, pid 31689, log baseline 163448 octets / 2506 lignes (`T3/T3-initial-*`), rootfs/marqueur inchangés, pas de campagne P4 active.
- Charge : `P4 DÉBUT` puis `Probe P4` **1000 frames** (choix volontaire au lieu de 10000 pour rester sous le cap `MAX_TERMINAL_FRAMES=4096` de P4MetricsCollector et éviter timeout watcher 540 s / polling 600 s, tout en gardant charge soutenue et comptabilité terminale non tronquée).
- Pendant la charge : attendre premières frames validées, envoyer `HOME` pour détacher la Surface ; confirmer détachement (`RETIRING`/`DESTROYED`/`DESTROY_CONFIRMED` génération 27) ; maintenir détachement ~0,6 s avec au moins 5 validations `release-without-surface` observées ; revenir via `am start -W -n dev.ruraam.apkarchy/.MainActivity` ; confirmer rattachement (`CREATED` génération 28) ; attendre fin probe PASS + `P4 FIN` + `campaign-end`.
- Comptabilité : croiser métriques campagne APK (`APKARCHY_P4_METRICS campaign-begin/end`), événements `APKARCHY_DEBAI_FRAME_VALIDATED` (surface-copy / release-without-surface), agent log (commits, tx slot, drops explicites, releases), probe output hostfs complet (`apkarchy-p4-probe.output`, `seq=1..1000`, PASS).

### Commandes / méthode
- Harness : `/tmp/opencode/t3.py` (exécuté depuis `/root/qualif-agent-lot2-20261228/T3`), avec UI dump dynamique (`uiautomator dump`) pour trouver les boutons `P4 DÉBUT`, `PROBE P4`, `1000 frames`, `P4 FIN` (coordonnées dynamiques), lecture incrémentale `uml.log` via `tail -c +N`.
- Artefacts principaux : `T3/run-t3.log`, `T3/T3-metrics-campaign-begin.txt`, `T3/T3-metrics-campaign-end.txt`, `T3/T3-probe-result-file.txt`, `T3/T3-probe-output.log`, `T3/T3-agent-delta.log`, `T3/T3-uml-delta.txt`, `T3/T3-events.txt`, `T3/T3-timeline.txt`, `T3/state-T3-final.txt`, `T3/T3-rootfs-check.txt`.
- Tentative 1 (documentée, non qualificative) : `T3/run-t3-attempt1-*.log`, `T3/T3-attempt1-*` — le script a perdu le contrôle après détachement (MainActivity passée hors premier plan pendant le pilotage UI), probe terminée mais séquence de rattachement/fermeture non pilotée proprement ; récupération manuelle ensuite (reattach + P4 FIN) a produit métriques `campaign-end` cohérentes (`bridge_slots_received=369 ... in_flight=0 terminal_missing=0`) mais la tentative est classée **NON CONCLUANTE** comme run de qualification T3 car la méthode n'a pas été entièrement contrôlée bout-en-bout. Aucune action interdite.
- Tentative 2 : run qualificatif.

### Chiffres bruts (tentative 2 qualificative)
Source : `T3/run-t3.log`, `T3/T3-metrics-campaign-*.txt`, `T3/T3-probe-result-file.txt`, `T3/T3-agent-delta.log`, `T3/T3-timeline.txt`.

Timeline (heure locale CET, script) :
- 05:04:24.807 baseline log 660181 octets / 9401 lignes ; agent baseline 196542 octets ; presenter baseline gen 27 / request 53.
- 05:04:29.468 `P4 DÉBUT` tap (256,1163) ; campaign `p4-1-7294695-2` open ; begin-metrics.
- 05:04:34.472 `1000 frames` tap (720,1606) ; probe `p4-probe-1-12` demandé (timeout_ms=5000, socket `/run/apkarchy/wayland-0`).
- 05:04:35.528 `HOME` envoyé après 73 validations `action=surface-copy` (charge active).
- 05:04:35.796 détachement confirmé : `APKARCHY_PRESENTER_RETIRING presenter_id=27 request=54 action=detach`, `DESTROYED generation=27`, `DESTROY_CONFIRMED presenter_id=27`.
- 05:04:36.733 `am start -W` reattach (pendant probe encore active ; 187 releases-without-surface, 130 surface-copy à ce moment).
- 05:04:37.001 `APKARCHY_PRESENTER_CREATED presenter_id=28 generation=28 request=55`.
- 05:04:37.328 probe résultat observé : `APKARCHY_P4_PROBE_RESULT id=p4-probe-1-12 outcome=PASS exit_code=0 frames=1000` ; `APKARCHY_P4_PROBE_OUTPUT_END id=p4-probe-1-12`.
- 05:04:42.752..43.891 `P4 FIN` tap (1184,1163), `APKARCHY_P4_CAMPAIGN_CLOSE_REQUESTED campaign=p4-1-7294695-2 transport_last=1540`, `APKARCHY_P4_CAMPAIGN_END ... state=finished`, end-metrics.

Probe (source probe output hostfs complet, `T3-probe-output.log`) :
- `APKARCHY_P4_PROBE_FRAME seq=1..1000` présents (1000 lignes), dernier `seq=1000`.
- `APKARCHY_WL_PROBE_PASS frames=1000 buffers=3 clean_disconnect=1`.
- Résultat fichier : `id=p4-probe-1-12 outcome=PASS exit_code=0 frames=1000`.

Agent (delta `T3-agent-delta.log`, sans préfixe DEBAI_AGENT dans fichier agent) :
- commits `frame surface=5 ...` : **1000**.
- TX acceptés `transport: frame slot=...` : **353**.
- drops explicites `transport: every slot is still held, frame dropped` : **647**.
- releases `transport: slot ... released` : **353**.
- Bilan agent : 1000 produits = 353 acceptés + 647 drops explicites. **Aucune perte silencieuse côté agent**.

Métriques campagne APK (end, `T3-metrics-campaign-end.txt`) :
- `campaign=p4-1-7294695-2 guest_epoch=1 transport_first=835 transport_last=1540` (span 706).
- `bridge_slots_received=353 bridge_validated=353 bridge_invalid=0 bridge_validation_unresolved=0 validated_disposition_unresolved=0`
- `guest_slots_acquired=353 guest_slots_released=353 guest_slot_release_failures=0 guest_slots_in_flight=0 guest_slots_peak=3`
- `presenter_received=155 released_without_surface=198`
- `copied=63 copy_failed=0 presented_clean=62 presented_fallback=0 post_failed=0 dropped=93`
- `dropped_by_reason=staging-pool-exhausted:92,surface-detached:1` (explicites)
- `terminal_count=353 terminal_duplicates=0 terminal_missing=0`
- `staging_allocations=6 staging_reuses=57 staging_recycled=61 staging_discarded=3 staging_buffers_allocated_current=3 staging_buffers_allocated_peak=3`
- `generation_histograms=27{copy=n=47;present=n=46;...};28{copy=n=16;present=n=16;...}`

Vérifications comptables :
- `bridge_slots_received == bridge_validated + bridge_invalid` : 353 == 353 + 0 OK.
- `bridge_validated == presenter_received + released_without_surface` : 353 == 155 + 198 OK.
- `presenter_received == presented_clean + presented_fallback + post_failed + copy_failed + dropped` : 155 == 62 + 0 + 0 + 0 + 93 OK.
- Drops = somme raisons : 92 + 1 = 93 OK.
- Slots guest équilibrés : acquired==released==353, in_flight==0, release_failures==0 OK.
- Terminal : count==353, duplicates==0, missing==0 OK.
- Présentations par génération : gen27 copy 47 / present 46 (avant/pdt détachement), gen28 copy 16 / present 16 (après rattachement) — confirme activité de présentation des deux côtés du detach/attach.

Preuve detach/attach sous charge :
- 73 frames validées surface-copy avant HOME ; 198 validations `release-without-surface` pendant surface absente ; probe PASS reçu après rattachement ; générations 27 (détachée) puis 28 (rattachée) présentes dans histogrammes.

### Verdict T3
**PASS (tentative 2 qualificative).** Détach/attach réalisé sous charge de probe 1000 frames avec comptabilité cohérente de bout en bout : 1000 frames produites par probe = 353 acceptées transport + 647 drops agent explicites (`every slot is still held`) ; 353 reçues bridge = 353 terminales (`terminal_missing=0`, `duplicates=0`) = 155 presenter_received + 198 released_without_surface. Aucune perte silencieuse (`bridge_invalid=0`, `validated_disposition_unresolved=0`, `guest_slot_release_failures=0`, `copy_failed=0`, `post_failed=0`). Drops explicites côté host (`staging-pool-exhausted:92`, `surface-detached:1`). Tentative 1 non qualificative (perte de contrôle UI pendant run) conservée avec logs bruts.

## T4 — Arrêt UML sous charge (dernier test, arrêt guest unique)

### Protocole
- Notification Rom avant exécution : `omalauncher notify "T4 APKarchy lot2" "T4 va démarrer: arrêt UML sous charge puis redémarrage. Merci de ne pas toucher l'écran."` (RC=0).
- Précondition : APKarchy foreground, `guest-ready-systemd`, pid 31689, agent prêt, rootfs/marqueur inchangés.
- Charge : `P4 DÉBUT` + `Probe P4` 1000 frames. Dès charge active (probe demandé + >=10 frames validées), tap `ARRÊTER` (coordonnées UI connues du dump, pour latence minimale).
- Observation : arrêt propre dans délai watchdog 30 s, absence `APKARCHY_SHUTDOWN_TIMEOUT`, `APKARCHY_PROCESS_EXIT=0`, état app cohérent, aucun orphelin backend/noyau/agent.
- Redémarrage : tap `DÉMARRER`, attendre `guest-ready-systemd` + preuve tty1/login + agent prêt.

### Commandes / méthode
- Harness : `/tmp/opencode/t4.py` (log `T4/run-t4.log`). UI dumps `T4/T4-ui-*.xml`. Deltas/logs `T4/T4-uml-delta-stop.txt`, `T4/T4-uml-delta-full.txt`, snapshots `T4/T4-pre-*`, `T4/T4-post-stop-*`, `T4/T4-post-restart-*`.
- Tap charge : P4 DÉBUT (256,1163), Probe P4 (256,1354), 1000 frames (720,1606), ARRÊTER (553,971), DÉMARRER (206,971).

### Chiffres bruts
Source : `T4/run-t4.log`, `T4/T4-uml-delta-stop.txt`, `T4/T4-post-*.txt`.
- 05:46:18.431 baseline log 1158100 octets / 16306 lignes, agent 370804 octets. État pré : `guest-ready-systemd`, pid 31689, MainActivity foreground, rootfs marqueur `349f4a49...`.
- 05:46:23.016 P4 DÉBUT ; campaign `p4-1-9808320-3` open + begin-metrics (len 963).
- 05:46:27.176 probe 1000 frames sélectionné.
- 05:46:27.558 `APKARCHY_P4_PROBE_REQUESTED id=p4-probe-1-13 frames=1000 socket=/run/apkarchy/wayland-0 timeout_ms=5000`.
- 05:46:28.188 **ARRÊTER tapé** (rc=0) alors que 99 frames validées déjà observées (charge active, probe en cours).
- 05:46:28.x `APKARCHY_P4_PROBE_RESULT id=p4-probe-1-13 outcome=FAIL reason=guest-stopped exit_code=unknown` (attendu : arrêt pendant probe).
- `APKARCHY_PROCESS_EXIT=0`.
- `APKARCHY_STATE=stopped-by-user`.
- `APKARCHY_P4_CAMPAIGN_END_ERROR campaign=p4-1-9808320-3 state=failed reason=guest-session-ended guest_slots_in_flight=0` (cohérent, in-flight 0).
- 05:46:35.273 shutdown observé (backend/kernel absents, état non guest-ready) soit **~7,1 s** après tap ARRÊTER (< 30 s watchdog).
- `APKARCHY_SHUTDOWN_TIMEOUT` : **0 occurrence** dans delta complet.
- Post-stop : `state=stopped-by-user`, pid enregistré 31689, `exitCode=0`, orphelins backend/kernel/uml-userspace/libumlstub : **0** (`T4/T4-orphans.txt` vide).
- 05:46:40.227 DÉMARRER tapé.
- 05:46:51 `debai-wl: listening .../vhost.sock` (redémarrage backend).
- 05:46:56 `APKARCHY_STATE=guest-ready-systemd`.
- 05:46:57.327 guest-ready observé (guest-ready.txt `ready=1`), **~17,1 s** après tap DÉMARRER.
- Preuve tty1 après redémarrage : `apkarchy login:` présent dans `T4-uml-delta-full.txt` (ligne 3707).
- Agent après redémarrage : `event-release v3`, `agent listening on /run/apkarchy/wayland-0` (`T4-agent-after.log` tail).
- Post-restart : `state=guest-ready-systemd`, pid 4803, exitCode vide, `ready=True`.
- Processus post-restart (`ps -A`) : app 31425 (u0_a395), backend 4794 ppid 31425, kernel 4803 ppid 31425, 20 uml-userspace tous ppid 4803 u0_a395 ; aucun autre processus u0_a395/uml orphelin.

### Verdict T4
**PASS.** Arrêt UML demandé pendant charge graphique active (probe 1000 frames en cours, 99 frames validées au moment du stop) : arrêt propre en ~7,1 s (< 30 s), `APKARCHY_PROCESS_EXIT=0`, aucun `APKARCHY_SHUTDOWN_TIMEOUT`, état `stopped-by-user` cohérent, `guest-session-ended` avec `guest_slots_in_flight=0`, aucun orphelin backend/noyau/agent. Redémarrage normal : `guest-ready-systemd`, `debai-wl: listening`, agent `event-release v3` prêt, tty1 `apkarchy login:` présent, rootfs/marqueur inchangés.

## État final

- Guest : **démarré / prêt** (`guest-ready-systemd`, pid 4803 au moment du snapshot post-redémarrage T4).
- Agent : **prêt** (`event-release v3`, écoute `/run/apkarchy/wayland-0`).
- Journal uml.log : taille avant campagne T4 1158100 octets / 16306 lignes (baseline T4) ; croissance pendant T4 inclut arrêt+redémarrage (deltas sauvegardés). Pas de nettoyage effectué.
- Processus orphelins UML/backend/agent : **non**.
- Rootfs : **intouchable / inchangé** (`19793969152` octets, marqueur `349f4a4922186f76d9a43bdbbeba44c6bde0ec46e35be5ddb5a76c28617f4937`).

## Synthèse verdicts

| Test | Verdict | Réserve |
|---|---|---|
| T1 idle/CPU (fenêtre 67 s) | PASS | 10 min non exécuté (pas d'acceptation explicite). T1/T1b/T1c/T1d contaminés par observation, non retenus. |
| T2 reconnexions (10+10) | PASS | Drops explicites sous pression (staging-pool-exhausted / slot held), pas de perte silencieuse ni blocage. |
| T3 P4 D detach/attach sous charge | PASS | Tentative 1 non qualificative (contrôle UI perdu) ; tentative 2 qualificative avec comptabilité complète. 647/1000 frames droppées explicitement côté agent sous pression de slots (attendu), 353/353 terminales sans perte silencieuse. |
| T4 arrêt UML sous charge + redémarrage | PASS | Probe interrompu par arrêt (FAIL reason=guest-stopped attendu). Arrêt propre 7,1 s, redémarrage OK. |

## Logs / chemins

- `/root/qualif-agent-lot2-20261228/00-*`, `01-*` : préambule/boot.
- `/root/qualif-agent-lot2-20261228/T1e-*`, `T1e-analysis.txt` : T1 référence.
- `/root/qualif-agent-lot2-20261228/T2/` : T2 cycles/probes + résumés.
- `/root/qualif-agent-lot2-20261228/T3/` : T3 préflight, tentative 1 (non qualificative), tentative 2 (qualificative), métriques/probe/agent/rootfs.
- `/root/qualif-agent-lot2-20261228/T4/` : T4 pré/stop/restart, deltas uml, agent après redémarrage.
- `/tmp/opencode/t2_resume2.py`, `/tmp/opencode/t3.py`, `/tmp/opencode/t3_recover.py`, `/tmp/opencode/t4.py` : harness/scripts utilisés.
