---
name: publication-app-store
description: "Signer, envoyer sur TestFlight et publier CoproFirst-iOS sur l'App Store — prérequis du compte Apple Developer, fiche en français et en anglais, confidentialité déclarée, compte de démonstration pour la revue, exception App Store de la licence. À charger avant toute étape de signature, de TestFlight ou de soumission."
---

<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Publication sur l'App Store

## 🔴 Rien ne part en revue chez Apple sans le « oui » écrit de Philippe

Règle de Philippe (02/11/2026). Le pourquoi et le détail sont dans la mémoire
`feedback_aucune_soumission_sans_validation_rendu` de la banque du projet ;
ce qui suit est son application au dépôt.

| | |
|---|---|
| **Interdit** sans son « oui » écrit **pour CETTE version**, captures à l'appui | soumission à l'App Store ; version proposée aux testeurs **externes** de TestFlight (elle passe par la revue d'Apple) ; tout `deliver`, `pilot` vers un groupe externe, « Submit for Review » |
| **Permis** — c'est ce qui lui sert à juger | simulateur ; installation sur son iPhone depuis Xcode ; TestFlight **interne** |

Une validation ne vaut pas pour la version suivante. Une automatisation de
publication (fastlane, workflow) n'a **aucune voie** vers la revue : pas de lane
ni de job qui soumet d'office. `scripts/verifier-depot.sh` refuse ces gestes
dans `fastlane/` et `.github/workflows/` — la soumission reste un geste manuel,
fait après le « oui ».

> Ce qu'il faut vérifier se lit dans
> `standards/14` §3 bis ; les **règles d'Apple en vigueur** se relisent avant
> chaque soumission — cette skill dit où en est CoproFirst-iOS, pas ce qu'Apple exige.

## Fondations (posées du 01 au 11/11/2026)

| Étape | État |
|---|---|
| Compte Apple Developer | ✅ ouvert le 01/11/2026, **au titre de particulier** : le vendeur affiché sur l'App Store est le nom civil du titulaire — il ne s'écrit **pas** dans ce dépôt public |
| Équipe | `GUX8KASNTG` — pas un secret (elle figure dans chaque app signée) ; `DEVELOPMENT_TEAM` de `project.yml` |
| Signature | automatique (`CODE_SIGN_STYLE: Automatic`), **au poste seulement** ; la CI ne signe pas (`CODE_SIGNING_ALLOWED=NO`, passé par les scripts qui construisent : `tests-simulateur.sh`, `verifier-archive-montre.sh`, et `verifier-montre-dependante.sh` au poste), aucun certificat ni secret Apple dans GitHub |
| Identifiant d'app | `fr.coprofirst.app` — **figé** le 01/11/2026 : c'est un contrat (liens universels `GUX8KASNTG.fr.coprofirst.app`, APNs, App Store Connect) |
| Exception App Store de la licence | ✅ posée au premier commit (`LICENSES/LicenseRef-CoproFirst-AppStore.txt`) |
| Icône | ✅ rendue du logo du site (`scripts/importer-logo.sh`), 1024 px opaque ; licence `LicenseRef-CoproFirst-Logo`, qui couvre l'app publiée par son auteur (coprofirst#2474) ; `verifier-logo.sh` en CI |
| Liens universels | capacité Associated Domains enregistrée le 10/11/2026 (droits dans `project.yml`) ; l'AASA est servi (coprofirst#2459) ; l'ouverture dans l'app est codée ; la liste des domaines (`project.yml`) n'est pas arrêtée — #18 clos pour abandon le 17/11/2026 |
| Push APNs | capacité Push enregistrée le 10/11/2026 (`aps-environment` dans `project.yml`, `production` à l'archive). Côté app livré par #17 : autorisation demandée dans la cloche, jamais au lancement ; appareil enregistré à l'ouverture d'une résidence, retiré à la déconnexion (`Fonctions/Notifications/Push/`). Droit `time-sensitive` (avis urgents, décision du 03/11/2026) ajouté par #17 ; capacité « Time Sensitive Notifications » **acceptée par Philippe le 11/11/2026**, enregistrée au compte à la prochaine compilation signée au poste. Réception réelle **INCONNUE** jusqu'à la première vraie alerte. Depuis #283 : seule l'alerte d'une actualité urgente sonne, et le relais est **allumé** depuis le 25/12/2026 (`RelaisPush`, #318, #809). Le droit *time-sensitive* est accordé : les profils que délivre Apple au poste le portent |
| Extension de notification | `CoproFirstAvertissement` (`project-avertissement.yml`, #809), identifiant `fr.coprofirst.app.avertissement`, embarquée dans l'app iPhone ; droit `keychain-access-groups` seul. Son identifiant s'enregistre au compte à la **première compilation signée** : avec l'accord de Philippe. Elle ne joue ni au simulateur ni en CI (builds non signés, `simctl push` ne la réveille pas) : la bannière détaillée se constate sur un iPhone, à une vraie alerte |
| Confidentialité | manifeste embarqué (`CoproFirst/PrivacyInfo.xcprivacy`) et texte de la fiche prêts le 11/11/2026 (#19) : [`confidentialite.md`](confidentialite.md), tenus au code par `scripts/verifier-confidentialite.py` ; **saisis** dans App Store Connect par Philippe pour la 1.0, puis pour la 1.1 (*Product Interaction*, Analytics, #199) ; *Customer Support* publié le 25/12/2026 sur son accord, hors version (#813) ; à tenir à jour à chaque version. La consultation hors ligne (#101) garde la dernière lecture **sur l'appareil** : rien ne part, la déclaration ne change pas, mais la fiche (§3) et la politique de confidentialité du site le disent |

## Ce qui reste un geste de Philippe

- **Connecter Xcode au compte** (Xcode › Réglages › Comptes) : c'est lui qui
  s'identifie, au poste. Je ne saisis, ne demande ni ne lis jamais un mot de
  passe Apple, un code de double authentification, une clé `.p8` ou un
  certificat — ni dans le dépôt, ni dans une conversation (`standards/03` §3).
- Dire « envoie » pour CETTE version : l'archive part alors du poste (« Envoi » du tableau plus bas) ou
  de l'Organizer, à son choix. La soumettre à
  la revue — après son « oui » écrit pour cette version. L'app et les contrats d'Apple
  existent depuis la 1.0.
- Tenir à jour, à chaque version, la politique de confidentialité, les étiquettes
  « App Privacy », la **description** et la note de revue : le pas à pas (Où / Quoi) et
  les textes exacts sont dans [`confidentialite.md`](confidentialite.md) §9 et §5. La
  description se change là d'abord : `scripts/verifier-confidentialite.py` refuse
  qu'elle nie une donnée du manifeste (#238) et, par `scripts/fiche_magasin.py`, qu'elle
  promette de joindre ce que l'app laisse au site, ou que la description et les notes de
  revue décrivent un relais des notifications autre que celui de `RelaisPush.courant` (#343).
- Le jour où la CI devra signer ou envoyer sur TestFlight : une clé d'API App
  Store Connect créée par Philippe, rangée dans les secrets de GitHub par lui —
  la CI la lit, personne ne la voit passer.

## De bout en bout : une version, du numéro au magasin (#426)

Une version n'est **publiée** que lorsque le magasin la SERT. Chaque pas ci-dessous a sa
preuve ; un pas sans preuve est INCONNU, et rien ne se dit « publié » avant le pas 9. Le
28/11/2026, la 1.2 était envoyée depuis la veille, sans étiquette ni soumission, et rien ne
le disait : la procédure s'arrêtait à « Philippe la soumet ».

| # | Pas | Qui | Preuve |
|---|---|---|---|
| 1 | Monter `MARKETING_VERSION` et `CURRENT_PROJECT_VERSION` (`project.yml`), Nouveautés dans « Les versions publiées » ; ouvrir le ticket « Version X.Y » | moi | la PR fusionnée, CI de `main` verte |
| 2 | Archives Release depuis un worktree épinglé sur `origin/main` : iPhone avec `ARCHIVE_AVEC_MONTRE=true` ; Apple TV à part, quand la version l'embarque (`PLATEFORMES` de `verifier_publication.py`, tableau plus bas) ; « Validate App » | moi | `scripts/verifier-archive-montre.sh` vert sur l'archive ; l'Organizer valide |
| 3 | Envoyer chaque archive à App Store Connect, **sur l'accord écrit de Philippe pour cette version** : par `xcodebuild -exportArchive` (« Envoi », tableau plus bas), ou lui par l'Organizer. L'envoi ne soumet rien | moi, ou Philippe | `Distributions › uploadEvent › state = success` dans le plist de l'archive |
| 4 | Attendre le traitement d'Apple (un courriel ITMS dit un refus) ; installer par TestFlight **interne** pour juger le rendu | Philippe | App Store Connect › TestFlight : le build X « Prêt à tester » |
| 5 | Dans App Store Connect › Distribution, créer la version X.Y **iOS** et, si la version embarque l'Apple TV, la version X.Y **tvOS** ; y rattacher le build ; Nouveautés, description, notes de revue, **en français et en anglais** depuis la 1.4 ([`fiche-anglaise.md`](fiche-anglaise.md)) ; captures iPhone, iPad 13 pouces, **Apple Watch** (iOS, depuis la 1.2) et, le cas échéant, **Apple TV** (tvOS) ; App Privacy ; **choisir la publication** (manuelle ou automatique : le bouton radio, voir « Publication ») | Philippe | ce qu'il voit, confirmé au pas 7 par `--confirme` |
| 6 | **Déclarer** la version dans coprofirst, **avant** son étiquette (coprofirst#4008) : `python3 scripts/avant_soumission.py` (sans `--etiqueter`) dit la ligne à ouvrir, commit compris — joué sur le commit **de l'archive** (si `main` a avancé : `--commit-archive`, pas 7) ; un ticket coprofirst la porte (entrée `EN_CIRCULATION`, contrat figé, greffes `--figer-greffes`, `Annonce` au commit entier de l'archive), jusqu'à sa branche `main` | moi | l'étape « déclaration coprofirst » du contrôle est verte |
| 7 | `python3 scripts/avant_soumission.py --confirme …` vert sur le commit des archives, puis `--etiqueter` (pose `vX.Y.Z` sur ce commit annoncé, sous 14 jours) — **après** le « oui » écrit de Philippe pour CETTE version. Au plus tôt, `HEAD` = `origin/main` ; si `main` a avancé depuis l'archive, dans un worktree détaché au commit de l'archive, avec `--commit-archive <sha> --archive <chemin.xcarchive>` : le commit doit être un ancêtre de `origin/main`, et l'archive porter sa version et son build (#482) | moi | sortie 0, étiquette poussée |
| 8 | « Ajouter pour vérification », puis soumettre (iOS, et tvOS s'il y a lieu) | Philippe | état « En attente de vérification », puis « Prêt à la distribution » |
| 9 | Constater la publication : `python3 scripts/verifier_publication.py` — la fiche publique du magasin, iPhone et iPad, la montre parmi ses appareils, et la fiche tvOS pour l'Apple TV quand `PLATEFORMES["tv"]` dit la version qui l'embarque | moi | sortie 0, collée dans le ticket de la version, qui se ferme alors |

Le passage planifié « Publication constatée » (`.github/workflows/publication.yml`) rejoue le
pas 9 chaque jour sur la plus haute étiquette : une étiquette non servie après
`DELAI_REVUE_JOURS` jours ouvre un ticket. Une publication **manuelle** approuvée attend le
geste « Publier cette version » de Philippe : c'est le pas 9 qui la voit en attente.

## Les versions publiées

Chaque version soumise porte son étiquette `vX.Y.Z` ; celle qui est **en ligne** ne se lit
que chez le magasin, jamais à l'étiquette : `python3 scripts/verifier_publication.py`
(<https://apps.apple.com/fr/app/coprofirst/id6834326392>).

- **1.0** (build 1, `v1.0.0`) : approuvée le 14/11/2026 à 00:27, en ligne le 13/11 à 23:26 UTC.
- **1.1** (build 2, `v1.1.0`) : en ligne le 18/11/2026 (#263), iPhone et iPad (#219).
- **1.2** (build 3, `v1.2.0` sur `8d1121d`) : **soumise le 28/11/2026** vers 15 h 10, iOS seul,
  publication automatique dès l'approbation (#427). Sans l'Android (décision de Philippe du
  26/11). **Avec l'app Apple Watch** (« Oui, allume-la » pour la liaison de #226), archive
  iPhone avec `ARCHIVE_AVEC_MONTRE=true` ; relais des notifications éteint (#318). **Sans
  l'Apple TV** : son build 1.2 (3) est envoyé et traité, mais Philippe l'a écartée le 28/11
  après l'essai (décision « B », #427 : « fonctionnalité à revoir, elle s'adresse qu'au CS ») ;
  aucune version tvOS n'est créée, la refonte est #429. `PLATEFORMES["tv"]` vaut `None`
  jusqu'à la version qui la publiera.

Nouveautés de la 1.2 (*What's New in This Version*), collées par Philippe le 28/11 :

```text
• Signalez au conseil syndical une affaire, une suite ou la réponse de l'assistant. Masquez ce que publie un voisin, pour vous seul.
• Affaires : modifiez ou supprimez votre réponse.
• Carnet d'entretien : un contrat qui n'a pas encore commencé est marqué « À venir ».
• Le menu ne montre que les pages auxquelles vous avez accès, comme sur le site.
• Premier accès avec un mot de passe temporaire : vous choisissez le vôtre avant tout.
• Sondages et annonces : pourcentages et prix identiques à ceux du site.
• iPad : la liste et la fiche côte à côte sur tous les écrans, en portrait aussi ; ⌘F pour chercher.
• iPhone pliable : le Fil en carnet, une journée par double page.
• Apple Watch : les alertes de votre résidence au poignet, en lecture seule, même sans réseau.
• Meilleure lecture en très grand texte, et de nombreuses corrections.
```

- **Apple TV, première version tvOS** (#320) : la TV du compte (#443), seule (décision du
  29/11/2026 : elle n'attend pas l'Android). Le 29/11, Philippe a ajouté la plateforme tvOS
  sous la même fiche (« Ajouter une plateforme », achat universel) : version **1.2**
  « À finaliser avant soumission », publication **automatique** (son choix), passée en
  **1.3** le même jour (`v1.2.0` est l'iPhone, #466). Il a déposé
  les 4 captures 1920 × 1080 (simulateur, API simulée : Fil, tuile agrandie, code en clair
  et en sombre), le texte promotionnel et la description de `confidentialite.md` §9. Le
  même jour, il a validé le rendu sur sa télévision : « Oui, rendu validé ». Ce n'est pas
  un accord de soumission. ⚠️ Le build tvOS **1.2 (3)** envoyé le 28/11 est l'**écran de
  hall** écarté : il ne se rattache jamais à cette version. Le build de la TV du compte
  monte `CURRENT_PROJECT_VERSION` ; la version, déjà publiée en 1.2 pour l'iPhone, se
  monte avec lui, et le champ « Version » de la page tvOS se règle sur elle.
  Le 30/11, l'archive **1.3 (4)** (`main` 0418e48, avec la mesure de la TV, #467) est
  faite au poste, envoyée et rattachée à la page tvOS ; ses notes de revue disent la
  mesure (#470). CI de `main` verte à ce commit (le lot d'interface 3/6, tombé sur une
  requête d'accessibilité expirée, relancé vert) ; « oui » écrit de Philippe le 30/11.
  **Soumise le 30/11/2026 à 19 h 14**, tvOS seule, publication **automatique**. App Store
  Connect a d'abord refusé l'ajout : une page tvOS exige la **« Politique de confidentialité
  Apple TV »** (App Store › Confidentialité de l'app › Politique de confidentialité, un texte :
  l'Apple TV n'ouvre pas d'adresse), versionnée dans `confidentialite-apple-tv.md`. Avant
  l'approbation, la politique du site doit décrire la TV (coprofirst-site#189) : elle disait
  « pas publiée ». ⚠️ Les pas 6 et 7 n'ont été joués qu'après l'envoi : `main` avait avancé
  depuis l'archive, et `avant_soumission.py` exigeait `HEAD` = `origin/main` — depuis #482,
  `--commit-archive` et `--archive` jugent le commit de l'archive (pas 7). Une version sur
  l'Apple TV seule s'inscrit dans `TV_SEULE` de `verifier_publication.py`.
  Le champ « Nouveautés » a disparu de la page après l'enregistrement : rien à coller.
  S'il revient, ce texte, sans écran de hall ni conseil :

```text
Première version pour Apple TV : vos alertes, le Fil et la Communauté de votre résidence sur grand écran, appairée depuis votre iPhone.
```

- **1.4** (build 7, #571 ; reconstruite le 19/12/2026 depuis `main` — #649, plancher v3.155.0,
  « Dossier », puis les libellés « DOSS. » et « Tous » (#707), les épinglées (#704), le liseré du Fil
  (#703) — ; un build 5 tiré sans #649, puis un build 6 envoyé le 19/12 sans #707, ne se soumettent pas) — **en préparation**, la première **bilingue** (#540) : l'app parle
  français et anglais, la fiche aussi, iOS **et** tvOS. Demande de Philippe du 12/12/2026 :
  la sortir quand le chantier anglais de l'app est fusionné. Ce n'est pas le « oui » de la
  soumission : il vient après les captures **en anglais** (rendu jamais vu par lui à ce jour).
  L'anglais s'**ajoute** à la fiche, **R.-U. et É.-U.**, même texte (son choix du 12/12 ; « Ajouter une langue » sur chaque page de version, une
  langue ne se gère que sur une version modifiable) : textes, mots-clés, politique Apple TV et
  pas à pas dans [`fiche-anglaise.md`](fiche-anglaise.md) ; la description française dit
  désormais les deux langues ; les notes de revue citent les libellés **anglais** de l'app,
  retrouvés au catalogue par `scripts/fiche_magasin.py`. Captures : un jeu **par langue**
  (iPhone, iPad 13 pouces, Apple Watch, Apple TV). Le pas 9 lit aussi les magasins britannique et américain
  (`verifier_publication.py`, « Fiche en anglais »).

Nouveautés de la 1.4, en français (l'anglais : `fiche-anglaise.md`) — iPhone, iPad, Apple Watch :

```text
• CoproFirst parle aussi anglais : l'application suit la langue de votre appareil, et vous la changez dans Profil › Langue.
• Apple TV : appairez la TV de votre compte depuis Profil › Mes TV.
• Dossier daté : « Ajouter à mon agenda » depuis le menu Partager.
• Communauté : chaque rubrique s'ouvre sur un court descriptif.
• Fil et consommations : les jours et les années sont ceux de Paris, où que vous soyez.
• Renouvellements : plus aucun contrat ne disparaît du relevé.
• De nombreuses corrections.
```

Apple TV :

```text
• CoproFirst sur Apple TV parle aussi anglais : elle suit la langue de votre appareil.
• Elle se parcourt à la télécommande : un clic ouvre un élément en entier ; la barre du haut mène aux Alertes, au Fil, à la Communauté et aux Réglages.
```

- **1.5** (build 11, #829) — **en préparation** : l'envoi du 11 à TestFlight interne a l'accord écrit de Philippe
  (27/12/2026, une fois ses contrôles verts) ; la soumission en attend un autre. Deux builds envoyés à TestFlight ne se soumettent pas : le 8 (`880d1b06`,
  26/12), où la cloche coupait un titre et la barre du Fil le logement (#834) ; le 9 (`ae1f3031`, 27/12), où la liste
  des Dossiers coupait des mots (#839). Le 10 (`ad5f1acb`, 27/12), archivé, n'a jamais été envoyé : le menu de
  l'iPhone Duo ouvert y prenait une seconde colonne à côté de l'heure (#852). Le 11 part de `main`, au plancher v4.44.0 (contrat 4.19.0 : la déclaration
  coprofirst se fait à ce plancher, plus à v4.5.0) ; il porte aussi la sortie à venir d'un bail (#832), les photos du
  plan des lots (#747), la case courriel du Profil (#831), l'arrivée ou l'achat déclaré (#837) et la cloche par jour
  (#838), à essayer.
  iPhone, iPad et Apple Watch, **sans l'Apple TV**, qui garde la 1.4 (`SANS_TV` de `verifier_publication.py`). La première qui affiche une actualité ⚡ hors
  de l'app (#809). Avant l'App Store, constater sur un iPhone, par TestFlight interne, une vraie
  alerte ⚡. La connexion par le navigateur (#804) y est, **sans être annoncée ni essayée** : elle ne se
  joue ni sur 5hostachy.fr (feuille d'iOS) ni sur la démo (pas de passkey) — décision de Philippe du
  26/12/2026, « Publier sans l'annoncer ». L'annoncer demande l'essai sur appareil. Le pas à pas, les
  essais et les captures à refaire sont dans #829.

Nouveautés de la 1.5, en français (l'anglais : `fiche-anglaise.md`) — iPhone, iPad, Apple Watch :

```text
• Une actualité marquée urgente par votre résidence peut sonner sur votre iPhone et s'afficher avec le début de son texte, si vous l'acceptez.
• La cloche : le titre, les étiquettes, puis trois lignes du texte ; un toucher ouvre ce dont parle l'alerte.
• Connexion avec une passkey dans l'app, si votre résidence la propose.
• Mes lots & accès : « Ma fiche » et son PDF, et « Où se trouve mon lot » sur le plan de l'étage.
• Baux : le locataire rend un lot, le bailleur retire un locataire sans bail ; chacun commente un bail et en lit l'historique.
• Baux : une sortie enregistrée à l'avance laisse le bail en cours jusqu'au jour dit, et peut s'annuler.
• Un badge peut être confié à une personne extérieure ; le bailleur remet et reprend les badges de chaque bail.
• Dossiers et Fil : qui a la main, et le nombre de suites, sur chaque carte.
• Demander l'accès : le formulaire de votre résidence s'ouvre dans l'app.
• Conseil syndical : les fiches des personnes et des lots, les baux et l'arrivée d'un locataire.
• Profil : dites que vous venez d'emménager ou d'acheter, si vous le souhaitez ; le conseil syndical prépare votre arrivée.
• iPhone Duo ouvert : le menu passe sous l'heure, et la page gagne en largeur.
• Meilleure lecture en très grand texte et en thème sombre, et de nombreuses corrections.
```

`main` avance ensuite sous le dernier numéro : la version suivante monte
`MARKETING_VERSION` et `CURRENT_PROJECT_VERSION` (`project.yml`).

Fait pour la 1.0, à ne pas refaire — et à reprendre pour chaque version :

| Sujet | Ce qui a été fait, et ce qu'il faut savoir |
|---|---|
| **Archive** | `ARCHIVE_AVEC_MONTRE=true bash scripts/generer-projet.sh` — l'app Apple Watch n'est embarquée qu'ainsi (`project-archive.yml`, #226) ; vérifier qu'elle est dans l'archive : `Products/Applications/CoproFirst.app/Watch/CoproFirst.app` (la CI le rejoue sans signature : `scripts/verifier-archive-montre.sh`, #324). La signature automatique enregistre au compte l'App ID de la montre (`fr.coprofirst.app.watchkitapp`) à la première archive. Puis, sous le verrou commun du poste (#255), `python3 ~/.claude/bin/verrou_poste.py prendre --libelle "xcodebuild archive (CoproFirst-iOS)" -- xcodebuild archive -configuration Release -destination 'generic/platform=iOS' -archivePath "~/Library/Developer/Xcode/Archives/<date>/CoproFirst <jj-mm-aa hh.mm>.xcarchive"` depuis un **worktree épinglé sur le commit voulu** : Xcode › Window › Organizer la voit. La signature est automatique. Dans un worktree neuf, `mkdir -p .build` avant d'y écrire un journal. **Le numéro de build doit monter à chaque envoi** (`CURRENT_PROJECT_VERSION`). |
| **Envoi** (1.5, 26/12/2026) | Deux passes de `xcodebuild -exportArchive -archivePath <archive> -exportOptionsPlist <plist> -allowProvisioningUpdates`, sous le même plist : `method` `app-store-connect`, `teamID` `GUX8KASNTG`, `signingStyle` `automatic`, `manageAppVersionAndBuildNumber` `false` (sinon Xcode peut changer le build), `testFlightInternalTestingOnly` `false` (à `true`, le build ne pourrait plus aller à l'App Store), `uploadSymbols` `true`. **1.** `destination` `export`, avec `-exportPath <dossier>` : rien ne part. Contrôler l'IPA : app, extension et montre signées « Apple Distribution », `aps-environment` `production`, `get-task-allow` `false`, version et build. C'est là que se crée au compte l'identifiant d'une extension neuve : à l'archive, elle est signée par le profil générique. **2.** `destination` `upload` : l'envoi. Preuve : « Upload succeeded », puis `uploadEvent › state = success` dans le plist de l'archive. Xcode emploie le compte où Philippe s'est connecté : aucune clé ni mot de passe. Un envoi ne se rejoue pas : le numéro de build est pris. |
| **Archive Apple TV** (1.2, 27/11/2026) | `-scheme CoproFirstTV -destination 'generic/platform=tvOS'`, même worktree épinglé. Tant qu'aucun appareil tvOS n'est enregistré au compte, Apple refuse le profil de développement (« Your team has no devices »), même avec `-allowProvisioningUpdates`. Chemin éprouvé : archive avec `CODE_SIGNING_ALLOWED=NO`, puis signer l'app (et `Frameworks/*.dylib`) au poste avec l'identité « Apple Development » (`codesign --force --sign … --generate-entitlement-der`) et inscrire `ApplicationProperties › Team` dans le plist de l'archive (`<archive>.xcarchive/Info.plist`) ; sans signature, l'Organizer refuse « No Team Found in Archive ». Un `xcodebuild -exportArchive` local (méthode `app-store-connect`, `destination` `export`) prouve la re-signature App Store sans rien envoyer. Le build tvOS a son propre envoi, sous le même identifiant. |
| **Icônes** (1.2, 27/11/2026) | App Store Connect refuse l'archive iPhone dont la montre embarquée n'a pas d'icône (ITMS-90713, ITMS-90391). La montre a son catalogue (`CoproFirstWatch/Ressources/Assets.xcassets`, rendu par `scripts/images_logo.py`) et `scripts/verifier-archive-montre.sh` exige une icône compilée et nommée de l'iPhone et de la montre. Avant d'envoyer, « Validate App » dans l'Organizer joue les mêmes contrôles sans déposer de build. |
| **Contrôler l'app construite, pas `project.yml`** | Le 12/11/2026, l'archive Release sortait **iPhone et iPad** (XcodeGen posait `1,2` sur la cible) et une version écrite en dur. `ConformiteAppStoreTests` lit le plist de l'app construite ; relire aussi `codesign -d --entitlements` et la présence des symboles de simulation (aucun). |
| **Jouer le geste exigé par la revue** | La feuille « Supprimer mon compte » **ne s'ouvrait pas** (attachée à la `Section` d'une `List`) et aucun test ne le voyait. `SuppressionCompteUITests` joue le parcours. Toute règle d'Apple qui demande un geste dans l'app se joue **à l'écran** avant l'envoi. |
| **Captures** | iPhone « Dynamic Island, écran moyen » : **1206 × 2622**, PNG sans transparence, 10 au plus. Produites au simulateur par défaut, thème clair, avec `TEST_RUNNER_CAPTURES` ; dans App Store Connect, l'onglet **« Aperçus d'app et captures d'écran »** — pas « En-tête et résultats de recherche », dont la zone n'accepte que 5244 × 2950. **iPad** (app universelle depuis #219) : captures **iPad 13 pouces** (2064 × 2752 ou 2048 × 2732, portrait ou paysage), au simulateur « iPad Pro 13-inch » (`APPAREIL=ipad`). iPhone Duo : 2 captures neuves à la 1.2 (#427) ; **chaque capture du Duo se REGARDE bords compris** — le menu sous l'heure, dans sa bande, jamais en seconde colonne : le défaut se voyait sur celles de la 1.4 et personne ne l'a relevé avant Philippe, le 27/12/2026 (#852). **Depuis la 1.2** : captures **Apple Watch** sur la version iOS (une seule taille pour toutes les langues ; à la 1.2, Ultra 4, 3 captures), et, quand une version tvOS sort, captures **Apple TV** (1920 × 1080 ou 3840 × 2160, paysage) — tailles à relire sur la page « Screenshot specifications » d'Apple avant de produire. |
| **Fiche** | Textes, notes de revue (`notes-revue.md`), compte de démonstration `user-copro@demo.coprofirst.fr`, confidentialité (à la 1.0 : 8 types, tous « Fonctionnement de l'app », liés à l'identité, sans suivi ; depuis la 1.1, ce que dit `confidentialite.md` §5), classification **4+** (contenu généré par les utilisateurs : Oui ; réseaux sociaux et messagerie : Non), gratuite, **174 pays** (la Chine continentale retirée le 30/11/2026 : « Conformité de l'app » y exige une évaluation de sécurité, une déclaration du contenu généré par IA et un numéro ICP, sans objet pour une app française), **Mac et Vision décochés**. |
| **Publication** | Le choix « manuelle » du 13/11 n'a **pas** tenu : l'app est sortie dès l'approbation. **Vérifier le bouton radio avant « Ajouter pour vérification »** si l'on veut garder la main. |
| **UE (DSA)** | Statut **non-commerçant** déclaré le 13/11/2026 (Business › Conformité) : app gratuite, libre, à titre personnel. À revoir si l'offre hébergée payante démarre — ticket #194. |

Reste ouvert : les notifications push n'ont jamais été reçues pour de vrai — la description
et les notes de revue qui les annoncent (#809) ne se collent qu'après une réception constatée
sur un iPhone, et aucune version qui les affiche ne part chez Apple avant que la page de
confidentialité du site le dise, acceptée par Philippe et en ligne (coprofirst-site#329) ; le geste de suppression n'a été joué que sur l'API simulée ;
la suppression est une **demande** traitée par l'administration (arbitrage du 12/11/2026).

## Avant CHAQUE soumission : la commande de contrôle (#205)

`python3 scripts/avant_soumission.py` juge le commit exact à soumettre (`HEAD` =
`origin/main`, ou le commit de l'archive donné par `--commit-archive`, avec `--archive` : #482) et refuse sur le moindre rouge comme sur un INCONNU : CI complète verte
(interface comprise ; jugée sur le commit exact, donc jamais par le run d'une PR : au push de `main`, les jobs que la PR
a jugés verts sur le même arbre ne se rejouent pas (#856) — le contrôle dit alors INCONNU et donne `gh run rerun <n>`, qui joue
tout sur ce commit ; le passage de la nuit suffit aussi ; à défaut d'un push, `gh workflow run ci-a-la-demande.yml --ref <branche>`), concordance avec le contrat servi en production, contrôle du dépôt,
aucun ticket `bloque-soumission` ouvert,
version **déclarée** sur `main` de coprofirst (plancher et commit annoncé, #789 : absente, rouge ; coprofirst
illisible, INCONNU), écrans principaux en sombre et en très grand
texte au simulateur (captures dans `.build/Soumission/`), menu de l'iPhone Duo OUVERT, joué au poste parce que la CI
le saute (`scripts/ecran_pliable.py`, un test sauté = INCONNU, #852) — **avant de lancer, OUVRIR la charnière** de
l'« iPhone Duo » d'usine : outil du simulateur `set_posture`, `state: open`, relu par `posture` ; le script ne
l'ouvre pas, fermée il refuse. La remettre ensuite comme elle était. Ce que seul Philippe voit —
captures déposées, notes de version, étiquette App Privacy, rendu validé — se confirme
nommément par `--confirme`. La liste fait foi dans le script
(`CONFIRMATIONS`), elle ne se recopie pas ici. Tout vert, `--etiqueter` relit la
déclaration puis pose et pousse `vX.Y.Z` (poussée refusée : l'étiquette est retirée du poste, on relance) ; le compte rendu (`--rapport`) va dans la note de publication. L'ordre
est **déclarer, puis étiqueter, puis soumettre** : une étiquette que coprofirst ne déclare pas rougit la CI de
toutes ses PR (24/12/2026, app Android). Une annonce laissée sans étiquette plus de 14 jours la rougit aussi :
redater l'`Annonce`, ou retirer l'entrée si la version ne sort pas. Une version
refusée à la revue garde son étiquette : elle se déclare de même, ou sort par `SORTIES`. La parité avec
l'Android n'en est pas une condition (18/11/2026 : sortir ensemble est une occasion). La
soumission reste le geste de Philippe. Une étiquette dit « soumise », jamais « publiée » :
la publication se constate au pas 9 de « De bout en bout ».

## La première soumission — historique (1.0, 13/11/2026)

Tout ce qui suit a été fait pour la 1.0 ; ce qui reste à rejouer à chaque version est
dit sur la ligne.

- [x] Manifeste de confidentialité, et texte de la fiche confronté à ce que l'app **et
      chaque paquet** transmettent : [`confidentialite.md`](confidentialite.md) (#19).
- [x] Politique de confidentialité (URL) et étiquettes « App Privacy » **saisies** dans
      App Store Connect par Philippe (1.0, puis 1.1), à partir de `confidentialite.md` §9 —
      à relire contre les règles d'Apple en vigueur à chaque version.
- [x] Suppression du compte **dans l'app** : une DEMANDE lancée depuis le Profil, traitée
      par l'admin de la résidence sous un délai annoncé (arbitrage de Philippe, 12/11/2026) —
      livrée par #166 (PR #182), route coprofirst#2699 en production. **À rejouer sur la
      démo avant de soumettre** (jamais vue à l'écran) ; à confronter à la règle d'Apple en vigueur.
- [x] Notes de revue : le texte est prêt dans [`notes-revue.md`](notes-revue.md), suppression
      du compte comprise (à relire contre l'app de la version soumise). Il dit que la communauté est fermée (comptes validés par la résidence),
      que tout contenu se signale au conseil syndical, qui modère, la réponse de l'IA
      comprise, et qu'un résident peut masquer ce que publie un autre (#286, décision du
      17/11/2026, qui remplace l'arbitrage du 12/11 de #167). Ces gestes sont au plancher
      depuis v3.121.2 (#313) : toute résidence qui s'ouvre les sert.
- [x] Texte et avis d'Apache-2.0 des paquets embarqués dans « À propos » (#168), tenus par
      `scripts/verifier-dependances.py`.
- [x] Accès au code source depuis l'interface (AGPL §13, condition 3 b de l'exception) :
      À propos › « Code source de l'app » (`Fonctions/APropos/AProposView.swift`).
- [x] Compte de démonstration pour la revue, sur `demo.coprofirst.fr`, sans donnée réelle
      (`user-copro@demo.coprofirst.fr`, « Fiche » plus haut).
- [ ] Aucune donnée personnelle dans une charge de notification — côté app, tenu
      (#17 : l'app ne lit que l'abonnement opaque `a`, le jeton ne s'écrit nulle part) ;
      la charge est composée par le relais (coprofirst#2494), à vérifier à sa mise en route.
- [ ] Clé d'API App Store Connect : hors du dépôt (`.gitignore`), dans les secrets de
      la CI le moment venu. La clé APNs (`.p8`) n'entre **ni** dans ce dépôt **ni** dans
      sa CI : elle vit chez le relais de la plateforme seul (spec push N1).
