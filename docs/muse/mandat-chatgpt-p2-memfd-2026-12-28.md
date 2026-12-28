# Mandat ChatGPT — P2 memfd-physmem, tranche A : patch et analyse

Date : 2026-12-28
Décision de Rom : préparer le mandat P2 memfd pour ChatGPT (2026-12-28).
Contexte : étude des patchs UML de Podroid et inventaire P0 poussés sur
`docs/audits-muse` (`1920762`, `7619d72`), P1 assertion d'options critiques
clos et fusionné sur `main@710f368`, CI verte. P0 a prouvé que la physmem
UML de DebAI et APKarchy est adossée à `TMPDIR` dans `filesDir`, donc sur
flash, sans memfd. P2 est découpé en tranches à GO distincts :
A patch + analyse sur branche isolée (ce mandat), B intégration CI chez le
consommateur K5 après relecture Muse, C mesure A/B sur S24+. Ce mandat ne
lance que la tranche A.

## Message prêt à coller à ChatGPT

```text
ChatGPT, lot P2 tranche A : patch memfd-physmem adapté pour Ruraam-UML,
branche isolée, aucune CI, aucune intégration consommateur, aucun test
appareil. La mesure et l'intégration APKarchy seront des GO distincts
de Rom après relecture Muse.

Contexte vérifié par Muse :
- Ruraam/Ruraam-UML main à 710f368 (P1 fusionné, CI verte).
- Base noyau commune : zalexdev/linux-um-arm64@32e5e10b8, Linux
  7.2.0-rc4, base K3-4/K5. Podroid épingle exactement la même base.
- Étude et inventaire : branche docs/audits-muse,
  docs/muse/etude-podroid-uml-2026-12-28.md et
  docs/muse/inventaire-p0-physmem-hostfs-arret-2026-12-28.md. Lis-les.
- Fait P0 : TMPDIR du processus UML pointe dans filesDir/.../tmp des
  deux lanceurs, physmem sur flash avec writeback, aucun memfd chez
  nous. APKarchy journalise TMPDIR_IS_TMPFS=false.
- Patch de référence Podroid : memfd-physmem.patch, touche
  arch/um/os-Linux/mem.c, create_tmp_file(). Tente
  memfd_create("uml-physmem", MFD_CLOEXEC) puis ftruncate à la taille
  RAM, sauf si UML_PHYSMEM_FILE est présent. Défauts relevés par
  l'étude : repli absent si ftruncate échoue (sortie fatale), variable
  vide désactive aussi le memfd, pas de scellement, effet non mesuré.

Ta tâche :
1. Vérifie main à 710f368 avant tout. Si la tête diffère, arrête-toi
   et rapporte.
2. Récupère l'arbre zalexdev/linux-um-arm64 au commit épinglé
   32e5e10b8 et lis create_tmp_file() dans arch/um/os-Linux/mem.c,
   plus le chemin qui consomme le descripteur retourné (mapping
   physmem, stub SKAS exécuté, héritages de descripteur).
3. Écris le patch adapté, pas copié tel quel. Exigences :
   - memfd tenté en premier, sauf si UML_PHYSMEM_FILE est présent ET
     non vide ; variable vide = non définie, sémantique documentée.
   - Repli complet sur le chemin historique fichier temporaire si
     memfd_create OU ftruncate échoue : fermeture du descripteur,
     journalisation de la raison avec errno, jamais de sortie fatale
     pour un échec memfd.
   - Journalisation du chemin effectivement pris (memfd ou fichier),
     pour que la mesure tranche C sache ce qu'elle mesure.
   - MFD_CLOEXEC : prouve depuis le code de l'arbre épinglé que le
     stub SKAS n'a pas besoin d'hériter ce descripteur tel quel, ou
     retire CLOEXEC en justifiant. Preuve par fichier et fonction,
     pas par affirmation.
   - Scellement : analyse MFD_ALLOW_SEALING et les seals SHRINK/GROW
     après ftruncate. N'ajoute que ce que tu prouves compatible avec
     les usages ultérieurs du descripteur ; F_SEAL_WRITE est a priori
     incompatible avec un mapping physmem inscriptible, dis-le si tu
     le confirmes. Si le scellement n'est pas prouvable dans ce lot,
     documente-le en réserve, ne l'ajoute pas.
   - Filtre seccomp de l'application Android hôte : dis ce qui est
     connu sur l'autorisation de memfd_create, en distinguant déclaré
     et démontré. Aucune affirmation d'appareil sans test appareil.
4. Livrables, branche feat/p2-memfd-physmem depuis main, deux fichiers
   seulement :
   - patches/uml/memfd-physmem.patch : patch applicable par git apply
     sur l'arbre épinglé, en-tête de provenance (idée et patch de
     référence Podroid, GPLv2, adaptations Ruraam listées).
   - docs/memfd-physmem.md : mécanisme, sémantique de
     UML_PHYSMEM_FILE, analyse CLOEXEC et scellement avec preuves,
     risques (pression mémoire LMK contre writeback flash, seccomp),
     protocole de mesure A/B tranche C (boot, fork+exec, écriture
     invitée avec fsync, writeback hôte /proc/vmstat, pression
     mémoire, arrêt propre, noyau de rollback), critères Go/No-Go sur
     chiffres, limitations honnêtes.
5. Vérifications dans ce lot, et seulement celles-ci : git apply
   --check du patch sur l'arbre épinglé propre, relecture du diff
   complet, cohérence doc/patch. Aucune compilation noyau, aucune CI
   déclenchée volontairement, aucun APK produit.
6. Pousse la branche, rapporte : hash de branche, diff résumé,
   preuves CLOEXEC/scellement, réserves. Pas de fusion : relecture
   Muse puis GO distinct de Rom pour la tranche B.

Interdits :
- Ne pas toucher APKarchy, DebAI-Launcher, ni aucun rootfs. Le rootfs
  APKarchy de 19 793 969 152 octets ne doit jamais être remplacé ni
  retéléchargé.
- Ne pas modifier main, la liste critique K5, le checker, les tests
  ni le workflow P1.
- Aucun lot P3/P4, aucune release, aucun tag, aucune PR.
- Aucune promesse de gain : l'effet memfd n'est pas mesuré, le doc
  doit le dire.
```

## Décisions embarquées dans ce mandat

À signaler à Rom : coller ce message tel quel vaut validation de ces
choix de Muse.

- Découpage P2 en tranches A/B/C à GO distincts, A limitée au patch et à
  l'analyse sur branche isolée sans CI.
- Sémantique `UML_PHYSMEM_FILE` : présent et non vide désactive le memfd,
  vide vaut non définie.
- Repli complet exigé sur échec memfd ou ftruncate, contre le patch
  Podroid d'origine.
- Scellement seulement si prouvé compatible, sinon réserve documentée.
- Aucune compilation dans la tranche A : `git apply --check` seulement.
