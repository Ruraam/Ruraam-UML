# Addendum mandat P2 tranche B — signature, noyau seul, rollback APK stable

Date : 2026-12-28
Décision de Rom, verbatim : « On garde la même signature pour mettre à
jour et si boot pas on refait un apk stable pour remettre à jour par
dessus, on ne touche à rien d'autre qu'au noyau car je ne veux pas perdre
l'avancement sur la stack graphique qu'on à fait ».

Cet addendum complète `mandat-chatgpt-p2-tranche-b-2026-12-28.md` et prime
en cas d'ambiguïté. Il ne lance ni installation ni mesure : tranche C
toujours sur GO distinct.

## Règles ajoutées

1. **Même signature.** L'APK candidat tranche B doit porter exactement la
   même signature que l'APK APKarchy actuel issu de `defb3a4`, pour
   permettre une mise à jour en place conservant `filesDir` et le rootfs
   existant de 19 793 969 152 octets. Aucune désinstallation, aucun
   changement de clé, aucune migration de signature dans ce lot. Le
   rapport CI doit inclure l'empreinte du certificat de signature de
   l'APK produit et sa comparaison à la référence `defb3a4` ; si
   l'empreinte diffère, arrêt et rapport, APK candidat inutilisable.
2. **Noyau seul.** Le diff tranche B est limité au patch memfd et à la
   plomberie workflow. Stack graphique intouchée : pin DebAI `a5b0c0a`,
   agent/transport lot 2, Presenter/Surface P3, debai-wl, config K5.
   Tout écart de diff hors patch + workflow se rapporte avant CI.
3. **Rollback par APK stable.** Si, en tranche C ultérieure, l'APK
   candidat ne boote pas, le retour se fait par un APK stable reconstruit
   depuis `defb3a4` sans le patch memfd, même signature, installé en mise
   à jour par-dessus. Jamais par désinstallation. La stratégie
   `versionCode` doit permettre candidat puis stable par-dessus :
   documenter les `versionCode` actuel, candidat et rollback dans le
   rapport tranche B, sans les modifier dans ce lot sauf nécessité
   démontrée et rapportée.
4. **Rootfs.** Aucun téléchargement, remplacement ou rebuild du rootfs
   existant, dans aucune tranche, sans GO explicite distinct de Rom.

## Texte à ajouter au message ChatGPT tranche B

```text
Addendum de Rom, à appliquer au mandat tranche B :
- Même signature que l'APK actuel issu de defb3a4, pour mise à jour en
  place conservant filesDir et le rootfs existant. Rapport : empreinte
  du certificat de signature de l'APK produit, comparée à la référence
  defb3a4. Empreinte différente = arrêt et rapport, APK inutilisable.
  Aucune désinstallation, aucun changement de clé.
- Noyau seul : diff limité au patch memfd et à la plomberie workflow.
  Stack graphique intouchée : pin DebAI a5b0c0a, agent/transport lot 2,
  Presenter/Surface, debai-wl, config K5. Tout écart se rapporte
  avant CI.
- Rollback prévu : si l'APK candidat ne boote pas en tranche C, retour
  par APK stable reconstruit depuis defb3a4 sans memfd, même signature,
  mise à jour par-dessus, jamais désinstallation. Documente dans ton
  rapport les versionCode actuel, candidat et rollback, et prouve que
  la séquence candidat puis stable s'installe par-dessus. Ne modifie
  pas les versionCode dans ce lot sauf nécessité démontrée et
  rapportée avant.
- Rootfs existant de 19 793 969 152 octets : aucun téléchargement,
  remplacement ou rebuild, dans aucune tranche.
```
