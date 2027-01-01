<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# CoproFirst pour iOS

Application iOS native de [CoproFirst](https://github.com/philippe-tressard/coprofirst),
le logiciel libre de gestion de copropriété : présentation du produit, entrée dans
une installation (démo, adresse saisie, QR, lien universel), puis les
fonctionnalités de l'application web, par étapes.

Licence : AGPL-3.0-or-later, avec une permission additionnelle pour l'App Store
(« Licence », en fin de page). GitHub l'affiche « Other » : il ne reconnaît pas l'AGPL
quand `LICENSE` porte aussi la permission.

## État

Ce que l'app sait faire : « Écrans livrés » ci-dessous et
[`Parite/PARITE.md`](Parite/PARITE.md) ; ce qui manque : les issues ouvertes.
**L'app est publiée sur l'App Store** — iPhone et iPad, gratuite :
<https://apps.apple.com/fr/app/coprofirst/id6834326392>. La 1.0 y est entrée le
14/11/2026, la 1.1 (build 2, étiquette `v1.1.0`) le 18/11/2026 (#263), la 1.2 (build 3), avec
l'Apple Watch, le 28/11/2026 (#427), l'Apple TV en 1.3 (build 4) le 30/11/2026 (#320), la 1.4 (build 7), première en français et en
anglais (#540), le 20/12/2026, et la 1.5 (build 11) le 28/12/2026 (#829). Ce que le
magasin sert : `python3 scripts/verifier_publication.py`. Comment elle sort : « Sortir une version ».

## Sortir une version

Une version sort sur l'App Store, et la soumission à la revue d'Apple reste un geste de
Philippe :

1. la version se lit dans `project.yml` (`MARKETING_VERSION`, et `CURRENT_PROJECT_VERSION`,
   qui monte à chaque envoi) ; chaque version soumise porte son étiquette `vX.Y.Z` (`v1.0.0`,
   `v1.1.0`), posée par le contrôle avant soumission ;
2. chaque PR est construite et testée par la CI (`ci.yml`), **sans signer** — sauf une PR
   qui ne touche que la documentation ou l'outillage déclaré hors build (la liste de
   `scripts/hors_build.py`, #486), dont la CI saute le build et les tests macOS
   (`scripts/ci_documentation_seule.py`, #204) ; une PR d'une seule cible (Apple TV, montre ou
   iPhone, dérivée de `project.yml`) ne joue que ses jobs, plus le build commun et les unitaires
   qui portent SwiftLint (`scripts/portee_cibles.py`, #459) ; une PR en brouillon n'en joue aucun avant d'être « prête » : son check requis manque, en gris (à la demande : `ci-a-la-demande.yml`, #826, #856) ;
   une fusion ne rejoue pas ce que sa PR a jugé vert sur le même arbre, et chaque nuit tout joue sur `main` (`scripts/deja_juge.py`, #856) ; qui fusionne sur `main` se lit au champ
   `fusion` du registre (`CLAUDE.md`, « Dépôt ») ;
3. au poste : l'archive Release, signée automatiquement (équipe `GUX8KASNTG`) ; Philippe
   l'envoie à App Store Connect, juge le rendu (simulateur, son iPhone, TestFlight
   interne), puis la soumet — rien ne part en revue sans son « oui » écrit pour cette
   version ;
4. **avant** son étiquette, la version se déclare dans coprofirst, sur `main` (coprofirst#4008) :
   la CI du serveur refuse une étiquette non déclarée, et le contrôle avant soumission refuse de
   la poser (#789). Il dit la ligne à ouvrir (#354) : déclarer, puis étiqueter, puis soumettre ;
5. une étiquette dit « soumise », jamais « publiée » : la version n'est publiée que lorsque
   l'App Store la sert, constaté par `python3 scripts/verifier_publication.py` (#426), qui
   refuse de dire « publiée » avant — et que le passage planifié « Publication constatée »
   rejoue chaque jour sur la dernière étiquette.

Le contrôle de cohérence qui précède chaque soumission, et l'étiquette qu'il pose :
`python3 scripts/avant_soumission.py` (#205) — il refuse sur le moindre rouge comme sur un
INCONNU, et ne soumet rien. Le pas à pas de bout en bout (« De bout en bout », #426 : archive, envoi, App Store Connect, soumission, publication constatée) et ce qui est
un geste de Philippe : skill
[`publication-app-store`](.claude/skills/publication-app-store/SKILL.md).

## Construire

Prérequis : **Xcode au moins à la version `XCODE_MINIMUM` d'`outillage.env`** — la plus
ancienne prouvée, celle de la CI ; `scripts/generer-projet.sh` refuse un Xcode plus ancien. Le
code appelle des API du SDK d'iOS 26 (`safeAreaBar`, `navigationSubtitle`…) ; **Xcode 27**
compile en plus la posture de l'iPhone pliable (`#if compiler(>=6.4)`,
`CoproFirst/Navigation/Posture.swift`), que Xcode 26 laisse de côté. Puis un runtime iOS du simulateur (`xcodebuild -downloadPlatform iOS`) et
l'outillage.

### Outillage

Les versions épinglées sont dans [`outillage.env`](outillage.env), la seule liste. La CI
installe exactement celles-ci ; Homebrew pose la **dernière** version, et XcodeGen
(`scripts/generer-projet.sh`) comme SwiftLint (au commit, `scripts/style-avant-commit.sh`)
sont comparés à leur épingle : un SwiftLint d'une autre version rend le commit INCONNU, et
se remplace par le `portable_swiftlint.zip` de la release épinglée, placé avant Homebrew
dans le `PATH`. `.swift-format` règle le
formateur intégré à Xcode (Editor › Structure › Format File) ; aucun contrôle ne le
lance, SwiftLint `--strict` juge le style (#357) :

```bash
brew install xcodegen swiftlint
```

`reuse`, à sa version épinglée — sans lui, le hook refuse le commit (INCONNU) :

```bash
( . ./outillage.env && pipx install "reuse[charset-normalizer]==$REUSE_VERSION" )
```

Armer le hook pre-commit, qui refuse un commit en retard sur `origin/main` (le contrôle de retard partagé de claude-config, #738), joue SwiftLint `--strict` (#491), vérifie que les essais d'interface partagés compilent chez la montre et la TV (`scripts/verifier-essais-partages.py`), puis rejoue `scripts/verifier-depot.sh` :

```bash
git config core.hooksPath .githooks
```

### Ouvrir le projet

```bash
bash scripts/generer-projet.sh
```

```bash
open CoproFirst.xcodeproj
```

Le greffon `swift-openapi-generator` demande, à la première ouverture, d'être
autorisé par Xcode (« Trust & Enable ») ; en ligne de commande :
`-skipPackagePluginValidation`.

### Tester au simulateur

Les tests au simulateur jouent, au poste, le système le plus récent installé ; la CI joue
le sien, `OS_SIMULATEUR_CI` d'[`outillage.env`](outillage.env). Le résumé du passage
nomme les deux (ligne « Système »). Pour jouer au poste ce que la CI jugera — son runtime
installé (`xcodebuild -downloadPlatform iOS -buildVersion 26.5`) et un « iPhone 17 Pro »
à son nom d'usine sous ce runtime :

```bash
OS_SIMULATEUR=ci bash scripts/tests-simulateur.sh
```

### L'Apple TV : la TV du compte

La cible `CoproFirstTV` (tvOS 17) fait d'une Apple TV la TV d'un compte, appairée par code depuis
Profil › Mes TV. Ce qu'elle montre, comment elle s'appaire, ce qu'elle garde et comment la jouer au
simulateur : [`Documentation/APPLE-TV.md`](Documentation/APPLE-TV.md).

### L'Apple Watch

La cible `CoproFirstWatch` (watchOS 10) montre au poignet la cloche de la dernière résidence ouverte
sur l'iPhone, en lecture seule. Sa liaison, ce qu'elle garde hors ligne, son widget et comment la jouer
au simulateur : [`Documentation/APPLE-WATCH.md`](Documentation/APPLE-WATCH.md).

## Écrans livrés

Accueil, En savoir plus, connexion en un écran (résidence reconnue par son
adresse ou son QR code — aucun annuaire ; « Demander l'accès » et « Mot de passe oublié ? » ouvrent le site dans l'app, #822), Face ID proposé après la première
connexion — l'activation dit ce qui garde la session : Face ID, ou le seul
verrouillage de l'appareil quand la biométrie manque —, démo, puis le fil de la résidence, jour par jour, et ses dossiers.
Un compte au mot de passe temporaire (les deux comptes initiaux d'une installation neuve,
`mot_de_passe_a_changer`, #377) n'ouvre que « Choisir votre mot de passe » et la
déconnexion ; choisi, la résidence s'ouvre. Un administrateur sans passkey (#742) n'ouvre que
« Enregistrer votre passkey » : le site, dans l'app ; la page fermée, le compte relu ouvre la résidence. À la connexion, le compte se lit avant que la
résidence s'ouvre (#405) : la porte vient seule, et la barre est celle du compte dès l'arrivée.
« Se connecter avec une passkey » ouvre la même session, comme le site (#725) : dans l'app là où les droits déclarent
le domaine (`PasskeysDeLApp`, coprofirst#3904), par le navigateur ailleurs (#804, dès le contrat 4.20.0 et iOS 26).
« Nouveau dossier » et « Modifier le dossier » se composent selon la saisie réglée au
Profil pour le compte, Essentielle ou Complète, comme sur le site.
Pendant la saisie, la résidence dit ce qu'elle en fera, à mesure qu'on écrit
(coprofirst v3.88.1, contrat 1.26.0) : qui lira le nouveau dossier, le lieu choisi en
clair (dans le dossier comme dans une affiche de hall), et le nom affiché d'une
personne qu'on nomme (le Profil, une fiche de l'annuaire du conseil). Sans réseau, la
dernière réponse reste et rien n'empêche de saisir.
La **photo de profil** se change dans Profil (#893) par le sélecteur du système, sans accès à la
photothèque : un aperçu, puis l'envoi réduit, sans lieu ni date ; la résidence la voit. Elle s'y retire (v4.76.0).
Une suite de l'Historique d'un dossier se corrige — et s'efface, pour
l'administrateur — depuis son entrée, quand la résidence en sert le droit
(coprofirst v3.84.0, contrat 1.19.0). Quand le dossier ne suit pas la correction —
une suite plus récente a changé son état —, une alerte le dit avec la phrase de la
résidence, et propose d'appliquer l'état au dossier (contrat 1.30.0, #187).
Sa propre réponse du fil des messages se modifie ou se supprime, tant que le dossier
n'est pas clos, depuis le « ⋯ » de sa bulle (coprofirst v3.96.0, #211) ; la supprimer
la retire aussi de l'Historique.
Un dossier peut faire intervenir **plusieurs prestataires** (coprofirst v3.90.0,
contrat 1.28.0, #181) : la fiche les dit un par ligne, la carte du Kanban montre le
premier puis « +N », et « Modifier le dossier » en ajoute, en retire et les réordonne
quand la résidence en sert le droit.
Au Fil, la carte d'un dossier de catégorie Bug s'efface quand la résidence le dit
(`meta.affaire.discret`, coprofirst#3848, #733) : l'allure d'une carte archivée, sa gouttière
et son classement « Bug » en gris, urgent ou non (le liseré et « Urgent » restent rouges) ; la
liste des dossiers reste pleine.
Un dossier ouvert se lit en fil, sur un rail : la demande, la suite, les comptes
rendus, la synthèse — pastille pleine pour le réalisé ; un toucher ouvre une entrée
quatre secondes, un double toucher ou un appui long la garde ouverte (#178).
Fermé, il dit déjà combien de suites il porte : « 🕘 3 suites » sur sa carte, au Fil
comme dans Dossiers, le nombre que le serveur compte pour le lecteur (coprofirst#3853) —
rien sans suite, ni d'une résidence qui ne le sert pas encore.
Un contrat résilié dit, sur sa carte, par qui il est remplacé et dès quand ; celui qui
prend la suite dit qui il remplace (coprofirst v3.91.0, contrat 1.29.0, #185) — rien de
plus d'une installation antérieure. La saisie d'un contrat reste au site.
Les **avis du conseil syndical sur un prestataire** se lisent par exercice et par
intervention, tels que la résidence les regroupe (#207). Le conseil y note un prestataire
— « ⭐ Noter », sur sa fiche ou sur la carte d'un contrat : le dossier jugé (les siens
d'abord, avec la recherche de la page Dossiers ; un dossier où il n'intervient pas
l'y ajoute, après confirmation), l'état (Mauvais, Neutre, Excellent), les points forts
et faibles qui composent le commentaire, un texte libre — et retire un avis, après
confirmation. L'auteur corrige le sien : ses cases se recochent. Chaque geste suit le
droit que la résidence sert (`est_moderateur`, `peut_modifier`).

**Le détail, fonctionnalité par fonctionnalité** — signaler et masquer, partager un dossier, les badges
et les baux du conseil, le matériel et les clés, l'iPhone pliable, les notifications, la consultation
sans réseau, la mesure d'audience — se lit dans
[`Documentation/ECRANS-LIVRES.md`](Documentation/ECRANS-LIVRES.md) : un lot qui livre un écran l'y décrit.

Où en est chaque onglet du site — fait, prévu (et par quel ticket), ou réservé
au site — et la feuille de route : [`Parite/PARITE.md`](Parite/PARITE.md),
jugé en CI.

Pour les essayer sans réseau, un build **Debug** accepte des arguments de lancement :
`-api-simulee` (une résidence inventée, aucune requête ne part) et
`-ecran en-savoir-plus|connexion|faceid|demo|fil|affaires|retour|retour-mot-de-passe`
(`-faceid-refuse` : Face ID annulé à chaque demande ; `-protection appareil|aucune` :
la session gardée sans biométrie ; `-saisie complete` : la saisie Complète d'un
dossier, au lieu d'Essentielle ; avec `-ecran retour`, `-hors-ligne gardee|perimee|sans-lecture` :
l'appareil sans réseau, et une dernière lecture gardée, trop ancienne, ou absente). Le code
en lit d'autres (`-posture`, `-compte`, `-contrat`, `-push`, `-lien`…), décrits là où ils
sont lus ; leur liste entière :
`git grep -h -o -E '"-[a-z][a-z-]+"' -- CoproFirst CoproFirstWatch | sort -u`.
Un build Release ne compile pas la simulation
(`scripts/verifier-simule.py`, #84).

Ce que l'app retient d'un compte — profil dans chaque résidence, courriel de la
dernière connexion — va au Trousseau de l'appareil ; l'identifiant du compte, gardé avec
le profil le temps d'une session (« votre compte » dans Utilisateurs, #94), s'efface à
la déconnexion ; les réglages ne gardent que la
résidence (adresse, nom, présentation). La dernière lecture d'une résidence (hors
ligne, #101) va dans `Application Support`, chiffrée et exclue des sauvegardes.

**Langue (#540).** L'app parle français et anglais, l'iPhone, l'Apple TV et l'Apple Watch
compris. La langue est celle que le compte a choisie dans Profil › Langue (Automatique,
🇫🇷 Français, 🇬🇧 English, enregistrée dans le compte et appliquée sans relancer) ;
« Automatique », l'état de qui n'a rien choisi, suit l'appareil (#546). Chaque requête dit au
serveur la langue appliquée (`Accept-Language`), pour ses refus. Le vocabulaire de copropriété est celui du glossaire du serveur, une traduction par notion
(« website administrator », « Report an issue », « handover item » : glossaire 1.2.0, #558, #559),
et un texte que le site traduit se dit en anglais comme le site le dit (`catalogueAnglais`, deux
divergences déclarées : #568) ; ce que la
copropriété rédige reste dans sa langue. La FAQ ouvre le Manuel utilisateur de la langue
appliquée, l'anglais dès que la résidence le sert (contrat 3.5.0, #554) — l'avis sur un prestataire excepté : sa phrase générée
par les cases (« Points forts : … ») se lit dans la langue du lecteur, comme sur le site, et son
texte libre tel qu'écrit (#553) ; à la saisie, l'aperçu « Commentaire généré » aussi, la phrase
enregistrée restant française (#593). Les tests jouent en français, forcé par leurs
schémas.

## Charte

Le contrat d'API, les couleurs, les natures du fil, l'ordre des pages, les onglets
et les tables des menus sont **générés** depuis CoproFirst, jamais recopiés :
`python3 scripts/generer.py` écrit
`openapi.json`, `CoproFirst/Charte/Palette*.swift` (la charte et les palettes d'une
résidence, claires et sombres, teintes du Kanban comprises), `NaturesDuFil.swift`,
`CoproFirst/Navigation/PagesParDefaut.swift`, les `Fonctions/<Menu>/Genere/` et la
liste des onglets du site (`Parite/ONGLETS-DU-SITE.md`). Le contrôle du dépôt
refuse une couleur écrite à la main dans l'app.

Une seule règle de provenance : les générateurs lisent une **version publiée** de
CoproFirst (l'archive de son étiquette et les pièces jointes de sa release), nommée
dans l'en-tête « GÉNÉRÉ » de chaque fichier — jamais un clone ni une branche. Seule
exception, déclarée : le contenu de la vitrine se lit dans `coprofirst-site` à un commit
épinglé, une copie par langue de l'interface (`scripts/generateurs/vitrine.py`, #51, #592). Il y
en a un par domaine dans `scripts/generateurs/`, que `generer.py` découvre et lance
tous ; `--sources` liste les fichiers de CoproFirst qu'ils lisent.

**Le plancher.** L'app parle à des installations de versions différentes : elle se
génère sur la plus ancienne version servie par une installation connue, écrite à un
seul endroit, `scripts/generateurs/_plancher.py`, avec sa raison. Un contrat plus
récent rendrait obligatoires des champs qu'une installation plus ancienne n'envoie
pas. **Monter le plancher est une décision**, prise quand toutes les installations
connues ont dépassé la nouvelle version : on change `_plancher.py` et on régénère
(`python3 scripts/generer.py`) dans la même PR. `--version vX.Y.Z` ou `--derniere`
permettent de voir ce qu'une montée changerait.

Un champ qu'une installation plus récente sert déjà, au-dessus du plancher, se lit en
tolérant son absence — l'écran garde alors son geste d'avant — et l'API simulée le
déclare au juge (`AuDessusDuPlancher`) ; la méthode est dans la skill
`swiftui-patterns`.

**Concordance** (`scripts/concordance.py`) — deux verdicts, jamais confondus :

- **écart au plancher** : ce qui est généré n'est plus ce que le plancher régénère,
  ou une réponse de l'API simulée sert un champ que le serveur ne sert pas
  (`scripts/verifier-fixtures.py`). Rouge, en CI à chaque PR et chaque jour ; le
  workflow quotidien « Concordance avec CoproFirst » ouvre ou complète un ticket
  `concordance` ;
- **montée possible** : une version publiée au-dessus du plancher. Une information,
  jamais un rouge : un ticket `a-monter`, ouvert une fois et tenu à jour, dit ce que
  la montée exigerait (champs devenus requis, fichiers qui changeraient), et que le
  workflow ferme quand il n'y a plus rien à monter (#946).

Une version illisible donne INCONNU — rouge, jamais vert.

## Contrat d'API

Le client est **généré** depuis
[`openapi.json`](Paquets/ClientAPI/Sources/ClientAPI/openapi.json) à chaque build ;
aucune route ne s'écrit à la main. Sa provenance est dans
[`PROVENANCE-OPENAPI.md`](Paquets/ClientAPI/PROVENANCE-OPENAPI.md).

## Licence

[AGPL-3.0-or-later](LICENSES/AGPL-3.0-or-later.txt), avec une
[permission additionnelle](LICENSES/LicenseRef-CoproFirst-AppStore.txt) (article 7)
qui autorise la distribution par l'App Store et TestFlight. Le dépôt suit la
spécification [REUSE](https://reuse.software) ; les dépendances et leurs licences
sont dans [`DEPENDANCES.md`](DEPENDANCES.md).

« CoproFirst » fait l'objet d'une demande de marque (n° 5307183) : voir la
[politique de marque](https://github.com/philippe-tressard/coprofirst/blob/main/MARQUE.md)
du projet.
