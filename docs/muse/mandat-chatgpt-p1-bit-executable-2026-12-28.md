# Mandat ChatGPT — P1 Ruraam-UML : bit exécutable, CI, fusion si verte

Date : 2026-12-28
Décision de Rom : GO ChatGPT bit exécutable, CI, fusion si verte
(2026-12-28).
Contexte : reprise P1 exécutée par ChatGPT jusqu'au workflow
(`feat/p1-critical-options@304448f`, un seul fichier ajouté), CI
`critical-options` run #1 (ID 52195117230) rouge : `Permission denied:
scripts/check-critical-options.sh`, exit 126 sur les 11 cas. Cause :
l'outil de push de Muse ne conserve pas le bit exécutable dans Git, le
checker est arrivé en mode non exécutable alors que le test et les
consommateurs l'appellent directement. Aucune fusion faite, `main`
toujours à `289f276`, état vérifié par Muse sur GitHub. Le contournement
`sh "$checker"` dans le test est écarté par Rom et Muse : il masquerait
le défaut d'interface.

## Message prêt à coller à ChatGPT

```text
ChatGPT, reprise du lot P1 Ruraam-UML après CI rouge, arbitrage de Rom.

Ton diagnostic est confirmé par Muse sur GitHub : branche
feat/p1-critical-options à 304448f, workflow présent, main à 289f276,
aucune fusion. La cause est chez Muse : son outil de push ne conserve
pas le bit exécutable dans Git. Le contournement sh "$checker" est
écarté : le checker doit être exécutable directement, c'est son
interface pour les builds consommateurs.

GO de Rom : correction du bit exécutable par toi, puis CI, puis fusion
si verte. Dans cet ordre :
1. Vérifie les têtes réelles : main 289f276,
   feat/p1-critical-options 304448f. Si elles diffèrent, arrête-toi
   et rapporte.
2. Mets le mode exécutable Git (100755) sur
   scripts/check-critical-options.sh et
   tests/test-check-critical-options.sh, sans modifier leur contenu
   d'un octet. Commit unique, message explicite, sur
   feat/p1-critical-options.
3. Pousse, attends la CI critical-options sur ce nouveau commit,
   rapporte le run exact (numéro, ID, conclusion). CI rouge = pas de
   fusion, rapport tel quel, aucune correction supplémentaire sans
   GO distinct.
4. CI verte seulement : fusionne feat/p1-critical-options dans main
   sans rebase qui réécrirait les commits existants, puis vérifie
   main par relecture : cinq fichiers présents, workflow inclus,
   modes 100755 sur les deux scripts.
5. Rapport final : hash du commit bit exécutable, numéro et
   conclusion du run CI, hash de main après fusion, confirmation que
   rien d'autre n'a été touché.

Interdits inchangés : aucun contenu de fichier modifié dans ce lot,
seuls les modes ; ne pas toucher APKarchy, DebAI-Launcher ni aucun
rootfs (le rootfs APKarchy de 19 793 969 152 octets ne doit jamais
être remplacé ni retéléchargé) ; aucun lot P2/P3/P4 sans GO distinct
de Rom ; aucune release ni tag ; PR seulement si la fusion directe
est impossible, et rapport avant dans ce cas.
```

## Décisions embarquées

- Correction limitée aux modes Git des deux scripts, contenu figé.
- Fusion toujours conditionnée à la CI verte sur le commit corrigé.
- P2/P3/P4 toujours hors périmètre.
