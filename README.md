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

La cible `CoproFirstTV` (tvOS 17, #218) fait d'une Apple TV **la TV d'un compte** (#443,
serveur coprofirst#3182, au plancher depuis #473) : elle montre, en lecture seule, ce que ce compte
voit — ses alertes, le Fil et la Communauté. On y entre dans la résidence par son adresse,
ou par la démo (lot 2) — ni QR, ni lien universel, ni Face ID, que tvOS n'a pas. La TV
affiche alors un code de huit lettres, valable dix minutes ; la personne le saisit depuis
son profil (Profil › Mes TV dans l'app, ou sur le site), avec un nom, et la TV diffuse
aussitôt (RFC 8628, jeton de portée « tv » : les routes de lecture du compte, en GET seul).
L'appairage et sa portée se gardent au Trousseau : rallumée, l'Apple TV reprend seule ;
retirée du profil, ou sans lecture depuis 30 jours, elle affiche un nouveau code. Le menu
Réglages, dans la barre du haut (#582), propose « Désappairer », confirmé : la TV oublie son
accès, que la personne coupe dans son profil. L'**écran de hall** que le conseil appairait depuis l'Espace CS du
site (portée « écran », les annonces de hall d'un périmètre) est coupé par le serveur depuis
le contrat 3.0.0 (coprofirst#3185) et retiré de l'app (#464) : une TV qui en gardait un
l'oublie à son lancement et affiche un nouveau code, à saisir depuis le profil. « À propos » (#320), offert à l'entrée, à l'appairage et
dans Réglages, dit l'adresse du code de l'app et sa licence, puis les paquets embarqués
avec leurs avis et le texte d'Apache-2.0 — la liste et les fichiers de l'iPhone
(`scripts/verifier-dependances.py`). Son icône en couches et l'image de l'étagère sont
rendues depuis le logo (`scripts/importer-logo.sh`, table `scripts/images_logo.py`). En
Debug, `-api-simulee -hall appairage`, `-a-propos`, `-composant <paquet>` et
`-theme clair|sombre` la montrent sans serveur, pour les captures.

**Le Fil en tuiles** (#429, maquette 5.2, gardée entière ; #443 pour ce qu'il lit) : sur fond
clair, le nom et l'heure de l'Apple TV ; en haut, les **alertes** non lues de la cloche (une
tuile, que la TV ne marque jamais lues), l'urgence et les épinglés selon le registre servi ;
au milieu, la **Communauté** (le sondage ouvert le plus récent, l'idée la plus soutenue, la
petite annonce en cours la plus récente, avec son auteur) ; en bas, le reste du **Fil**
(documents compris) en carrousel, qui avance d'une carte toutes les 13 s
(en fondu avec le mouvement réduit). **À la télécommande** (#582) : chaque tuile dit son titre
et deux lignes de texte, se soulève sous le focus (le style « carte » de tvOS) et s'ouvre d'un
clic en plein écran — son texte puis la rangée de ses photos, entières et côte à côte (#928), défilent seuls ; ↑ ↓
font défiler à la main, ← → passent d'une photo à l'autre, Lecture/Pause arrête ou reprend, Retour referme. Un dossier
y montre l'extrait de son texte que sert le Fil (`meta.description`, 300 caractères) et l'événement (« Mise à
jour ») : le texte entier et ses suites se lisent dans l'app, la portée « tv » ne les ouvre pas ; son QR code est agrandi à
côté. Le carrousel ne bouge plus tant que le focus y est, et un glissé au bord le fait avancer. Plus
aucune tuile ne grandit seule. La barre du haut mène de l'Accueil aux menus **Alertes** (toute la cloche, lues
comprises, en « Aujourd'hui », « Hier » et « Plus anciennes » comme sur l'iPhone ; celle qui a le focus se lit à
droite), **Fil** (tout le Fil, jour par jour, filtré par rubrique) et **Communauté** (tous les sondages ouverts, les
idées à soutenir et les petites annonces en cours, en trois colonnes — la tête de chacune est à la une de l'Accueil),
puis à Réglages ; chaque menu compte sa page vue sous le chemin de sa page du site. Deux minutes sans geste —
parcourir un menu en est un — ramènent à l'Accueil. Chaque élément porte son QR code (Core Image, sur l'appareil), qui
ouvre sa page dans l'app ou sur le site : à l'ouverture de sa tuile, et sur la tuile pour l'urgence seule ; les photos
s'y comptent et se voient à l'ouverture. Le registre de chaque élément (urgent, épinglé, fil) est servi
(`FluxItem.registre`), jamais recomposé ; au-delà de trois urgences, les suivantes passent au carrousel. Les lectures
sont celles de l'iPhone, compilées par la cible (`ElementDuFil(item:)`, `NotificationRecue`, `Idee`,
`Annonce`, `SondageResume`), composées par `CompositionDuCompte`. En Debug, `-hall fil|fil-vide` le montre sans
serveur, réglé par `-fil-sans alertes,urgence,epingles,sondage,idee,annonce`,
`-photos paysage,portrait,panorama,illisible,attente` (celles du dossier urgent et de l'annonce), `-ouvrir <tuile>` (une tuile ouverte au
lancement), `-onglet alertes|fil|communaute|reglages` (le menu ouvert au lancement), `-sans-cadence` (la grille
immobile, pour la mesurer), `-mouvement-reduit` et `-grand-texte` (`LancementTVSimule`, `FilSimule` : les jeux de démo
de l'iPhone). Elle embarque son propre manifeste de confidentialité (`CoproFirstTV/PrivacyInfo.xcprivacy` : rien de
collecté, aucune API à raison requise),
jugé sur le code qu'elle compile, comme celui de l'Apple Watch
(`scripts/confidentialite_cibles.py`). Elle compile les
fichiers de l'app que `project.yml` nomme — la charte, le texte du site, l'entrée
(adresse, GET /config, plancher), le coffre du Trousseau — et rejoue leurs tests sur
tvOS, avec les siens (`CoproFirstTVTests/`), et ses tests d'interface
(`CoproFirstTVUITests/`, #429) :

```bash
APPAREIL=tv bash scripts/tests-simulateur.sh
```

### L'Apple Watch

La cible `CoproFirstWatch` (watchOS 10, #226) montre au poignet la cloche de la dernière
résidence ouverte sur l'iPhone : les non lues d'abord, les urgentes devant, puis « Déjà
lues », repliée ; un toucher ouvre l'alerte entière. Elle ne fait que lire — rien ne s'y
marque comme lu. Chaque alerte porte l'icône de son type (`TypesNotification`, publiée par
coprofirst#2802).

**La liaison** (lot 2), **allumée** pour la 1.2 (`LiaisonMontre.active`, geste de Philippe du
26/11/2026 ; celle de Wear OS reste la sienne, coprofirst-android#207) : à l'ouverture d'une résidence, si une montre jumelée porte l'app,
l'iPhone demande un jeton de montre (coprofirst#2771 : la cloche seule, 30 jours) — renouvelé
s'il en a déjà un — et le passe à la montre par WatchConnectivity, avec l'adresse et le nom de
la résidence ; à la déconnexion, il le retire et efface la montre. L'iPhone ne garde que
l'identifiant de la montre ; la montre garde le jeton à son Trousseau et lit `GET
/notifications` avec lui en porteur. Un jeton échu ou refusé : la montre dit de l'ouvrir par
l'iPhone. « Continuer sur l'iPhone » passe par Handoff (`ClocheSurLiPhone`). Mêmes gestes que
la montre Wear OS.

**Hors ligne et widget** (lot 3) : la dernière cloche lue se garde sur la montre (7 jours,
comme l'iPhone ; effacée dès que la montre n'est plus reliée) et se montre sans réseau sous
« Hors ligne — à jour au … ». Le widget watchOS dit, dans la pile, « 2 nouvelles alertes ·
dont 1 urgente » et, sur le cadran, le logo avec un point s'il y a du non lu — jamais un
titre ni une résidence. Il lit le résumé que l'app écrit dans l'App Group
`group.fr.coprofirst.app` après chaque lecture, y compris au rafraîchissement d'arrière-plan
(toutes les 30 min au mieux).

Elle compile les fichiers de l'app que `project.yml` nomme — la charte, le texte du site,
l'alerte servie, le message de liaison — et joue ses tests et ceux du code partagé sur
watchOS (`-api-simulee` : une résidence inventée, `-cloche vide|injoignable|refusee|horsligne|<nombre>`).
Elle n'est **embarquée** dans l'app iPhone qu'à l'archive (`ARCHIVE_AVEC_MONTRE=true bash
scripts/generer-projet.sh`, `project-archive.yml`) : la CI la construit dans son job à part,
et refait l'archive avec la montre embarquée (`bash scripts/verifier-archive-montre.sh`, #324).
Elle importe le client d'API sous son nom habituel, `ClientAPI`, mais reçoit le module
`ClientAPIMontre` : le même code sous un autre nom de cible, sans quoi le greffon OpenAPI
écrivait deux fois le même dossier dans le build commun.

```bash
APPAREIL=montre bash scripts/tests-simulateur.sh
```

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
**Signaler et masquer** (coprofirst v3.118.0, contrat 2.9.0, #286) : un dossier se
signale au conseil syndical (🚩 du bandeau, à qui le lit sans le corriger), comme une
suite écrite par un autre (« ⋯ » de son entrée) et la réponse de l'assistant au
Règlement (sous la mention de l'IA). « Masquer ce que publie… », sur une annonce, une
réponse, un commentaire ou une suite d'un autre résident nommé, cache tout ce qu'il
publie, pour soi seul, après confirmation ; Profil › Personnes masquées le défait.
Ces routes sont au plancher depuis v3.121.2 (#313) : toute résidence qui s'ouvre les
sert, aucune porte ne les garde plus.
**Partager un dossier et l'ajouter à son agenda** (coprofirst v3.128.0, contrat 2.15.0,
#435) : l'icône « Partager » du bandeau remplace 🔗, comme sur le site — « Copier le lien »,
« Partager… » (la feuille de partage d'iOS) et, pour un dossier daté à venir, « Ajouter à
Calendrier », qui ouvre la feuille « Nouvel évènement » d'iOS préremplie du rendez-vous que
la résidence compose (titre, dates, lieu, description, lien) : la personne choisit son
calendrier et ajoute, sans autorisation à donner — l'app ne lit aucun calendrier. « Autre
agenda… » ouvre Google Agenda, Outlook.com, Outlook — Microsoft 365 ou Yahoo Agenda. Le Manuel utilisateur, servi par la résidence, le décrit.
**Reclasser un dossier Bug** (coprofirst v4.6.0, contrat 3.17.0, #717, coprofirst#3733) :
quand l'éditeur juge qu'un dossier Bug concerne la copropriété et non le site, son auteur lit,
sous la carte de la fiche, l'encart du site — la catégorie proposée et qui lira le dossier
reclassé, en gras — puis choisit « Reclasser en « … » » ou « Garder privé », chacun confirmé.
Reclassé, le dossier se lit comme les autres de sa catégorie, avec tout son fil ; gardé privé,
il se clôt. La fiche se relit et l'encart s'en va.
**Confier un badge à une personne extérieure** (coprofirst v4.7.0, contrat 3.18.0, #720,
coprofirst#3777) : dans Mes lots & accès, le copropriétaire du lot confie un badge ou une
télécommande à qui n'a pas de compte (infirmière, proche, artisan) — « Confier », sa fonction et
son nom, un téléphone et un courriel s'il le faut —, corrige la fiche ou la reprend (confirmé :
la fiche s'efface). Le conseil la lit aussi dans Espace CS › Badges & télécommandes, où la
confier se fait sur le site. Le geste ne s'offre que là où la résidence le permet
(`peut_confier`), derrière la porte de sa route.
**Les badges du conseil, une ligne par porteur** (#929, #937, coprofirst#4423, coprofirst#4424) : dans Espace CS › Badges & télécommandes, chaque porteur a sa ligne, repliée à l'arrivée, un seul ouvert à la fois ; au contrat 4.55.0 (v4.90.0), sa clé servie fait la ligne — deux personnes au même nom ont chacune la leur —, son nom sur une résidence plus ancienne. « Porteur non renseigné » se cherche sous ces mots, et ses accès ne redisent pas son tiret.
**Enregistrer un arrivant** (coprofirst v4.9.0, contrat 3.19.0, #723, #744, coprofirst#3918) : dans
Espace CS › Baux, le conseil syndical enregistre le locataire qui emménage (le bail en cours du lot se termine à la
date d'entrée), corrige un bail ou le termine. Au contrat 3.36.0 (v4.25.0, #754), les baux d'une personne font un bloc
et « 🔑 Accès » lui confie ou reprend les badges du lot, sauf si un copropriétaire y est inscrit ; leur historique se lit
là et dans Mes lots. Au contrat 3.38.0 (v4.27.0, #760), « 👋 Message de bienvenue » l'annonce, une seule fois, moins de deux mois après son entrée (#768). Au contrat
3.41.0 (v4.28.0, #756, #758), les badges se lisent sous leur bail, la date d'entrée peut rester inconnue, un badge remis
nomme son locataire ; le bailleur remet et reprend les siens dans Mes lots, un à un, par « 🪄 Auto » ou « 🔑 Accès » (3.36.0, #770). Au contrat 4.1.0 (v4.29.0, #761), un lot dit son nom courant et la désignation du règlement ; partout, il porte le nom que le serveur lui donne (#766). Au contrat 4.5.0 (v4.31.0, #767), chaque bail dit son historique, les baux supprimés sont aux Archives, et le locataire lit tous ses lots loués par propriétaire. Au contrat 4.18.0 (v4.43.0, #820), le locataire rend un lot en disant pourquoi, le bailleur en retire un à qui n'a pas de bail, chacun commente un bail — un mot daté, qui ne se modifie pas —, et les lots rendus sans bail ont leur historique. Au contrat 4.23.0 (v4.47.0, #832), une sortie à venir garde le bail en cours : il se dit « Sortie enregistrée », jour compris, et « Annuler la sortie » la défait, chez le bailleur comme au conseil. Mes lots y mène le conseil (#750). Au contrat 4.14.0 (v4.38.0, #792), « Ma fiche », à tout profil : ses informations réunies, des autres le nom seul, et son PDF. Au contrat 4.12.0 (v4.37.0, #747), Mes lots et « Ma fiche » situent ses lots sur le plan de leur étage, et Espace CS › Plan des lots montre au conseil les niveaux dessinés et la coupe, d'où il ouvre la fiche d'un lot — et d'où la coupe ouvre les photos des sous-sols et des places. Au contrat 4.42.0 (v4.71.0, #887), quand un lot a deux locataires, « Comptes & accès » demande au conseil « Même foyer » ou le départ de l'un des deux ; les Archives de Baux disent qui s'est suivi sur chaque lot. La liste des baux se cherche (locataire, bailleur, lot, courriel, téléphone) et se plie par personne puis par lot, chez le conseil comme chez le bailleur ; au contrat 4.46.0 (v4.78.0, #906), le conseil lit qui loue à côté de chaque locataire.
**L'arrivée ou l'achat déclaré** (coprofirst v4.52.0, contrat 4.28.0, #837, coprofirst#4130) : au Profil, un copropriétaire ou un locataire dit qu'il vient d'acheter ou d'emménager, tout facultatif, et l'efface quand il veut ; le conseil lit ses réponses en approuvant son compte et sur sa fiche, coche les lots de sa société, prépare le bail d'un locataire ou note un bien comme traité.
**Les fiches du conseil** (coprofirst v4.30.0, contrat 4.4.0, #746, #755, #764, #765, coprofirst#3780) : dans
Espace CS › Fiches, le conseil cherche une personne ou un lot (bâtiment, étage, nature, lien, bail, badge, à
vérifier) et lit sa fiche complète, d'où il ouvre le lot, le dossier et chaque personne nommée, avec ou sans compte. En lecture ; le PDF reste au site. **Matériel & clés** (coprofirst v4.79.0, contrat 4.47.0, #910, coprofirst#4362) : dans Espace CS › Matériel & clés, le conseil voit où est chaque clé et chaque matériel et qui l'a en main, le prend, le rend ou le note « vu » d'un appui, le confie à un compte, à une entreprise du carnet ou à une personne sans compte, jusqu'à un jour dit ou en garde permanente, ajoute une fiche, la corrige, l'archive et ouvre ses étiquettes en PDF ; depuis la v4.91.0 (contrat 4.56.0, #934), le rangement se dit en deux temps, son périmètre choisi dans les lieux de la résidence puis le lieu exact, et la carte les lit l'un devant l'autre ; ce qu'une clé ouvre, l'ajout de photos et le dossier d'une panne restent au site. L'onglet est au plancher depuis v4.82.4 (#897) : toute résidence qui s'ouvre le montre ; rien de cette liste ne va dans un widget, sur la montre ni dans la recherche du système.
**L'annuaire du conseil et du syndic** (Espace CS › Annuaire CS & Syndic) : une fiche se relie au seul inscrit de ce prénom **et** de ce nom (au contrat 4.48.0, v4.82.0 ; #907, coprofirst#4368 ; le nom seul donnait parfois le compte d'un parent). Le lien s'affiche dès la saisie, avant l'enregistrement ; trouvé en chemin, il se retire à la frappe suivante ; enregistré, il reste jusqu'à « Délier ». Sans correspondance, la fiche le dit : « Aucun inscrit lié : il en faut un seul à ce prénom et ce NOM ». La règle est au plancher depuis v4.82.4 (#897).

**La note du conseil pour l'occupant** (coprofirst v4.18.0, contrat 3.27.0, coprofirst#3849, coprofirst#3850) : dans Mes lots & accès,
chaque badge et télécommande dit son lot, « Modifié le … » (la date de la dernière modification,
sans son auteur) et, sous lui, « Note du conseil syndical : » et la note que le conseil écrit pour
l'occupant ; un badge remis au locataire porte « Chez le locataire », sauf pour le locataire
lui-même. Le commentaire du conseil reste à lui seul : l'app ne le lit jamais ici. Une résidence
plus ancienne ne sert ni la note ni la date : l'écran s'en passe.
L'accueil et la démo ne s'offrent qu'à un appareil qui n'a encore ouvert aucune
résidence ; ensuite l'app rouvre la dernière : Face ID demandé d'emblée si la
session est gardée, sinon la connexion avec l'adresse et le courriel retenus. La
barre du bas suit l'ordre réglé par l'administration de la résidence
(`pages_order`) et ne montre à chaque compte que les pages que la résidence lui ouvre
(`acces_menu`, servi depuis le contrat 2.11.0, au plancher depuis v3.126.5, #355) ;
« Plus » y porte toujours le Profil et À propos ; les entrées non livrées annoncent
« Bientôt ». **Sur iPad** en plein
écran (#221), une barre latérale liste toutes les pages, puis Profil et À propos ; en
Split View étroit, la barre du bas revient — la page ouverte reste ouverte au passage.
En paysage, une liste et la fiche qu'elle ouvre s'y tiennent côte à côte (#222) : Mes
dossiers, le fil, Ma résidence (documents, carnet, règlement, syndic), les annonces, les
documents des contrats, les courriels et le reporting de l'Espace CS ; en portrait, deux
colonnes seulement, la barre et la page, dont la liste ouvre sa fiche par-dessus elle,
comme sur l'iPhone. Au clavier matériel (#223) : ⌘N « Nouveau dossier », ⌘R actualise
une liste à tirer, ⌘F ouvre la recherche de l'écran qui en a une (Mes dossiers,
Prestataires, badges de l'Espace CS, utilisateurs de l'administration, choix du dossier
d'un avis) ; ⌘ tenu les liste.
Dans le Profil, **Mes appareils › Mes TV** (#443, au plancher depuis #473) : tout compte, quel que
soit son profil, appaire son Apple TV avec le code qu'elle affiche et un nom, voit ses TV
(dernière lecture, date d'appairage) et en retire une, après confirmation. Se déconnecter
de l'iPhone ne la retire pas. L'onglet « Écrans du hall » de l'Espace CS (#295), retiré de
l'app par #443, a quitté le site avec la coupure des écrans de hall (#464).
**Sur l'iPhone pliable** ouvert (#119, livré par #275), l'app se lit comme un carnet : les
pages en intercalaires sur la tranche droite, sous l'heure (#852), le fil une journée par double page (la
fiche ouverte en face) ; **pincer** ouvre la semaine du lundi au dimanche (#277), chaque
carte au jour où le serveur la range — son échéance, sa publication sinon —, et
**écarter les doigts** sur un jour ramène sa page (un fondu au mouvement réduit, une action
pour VoiceOver) ; Ma résidence y a un **sommaire** à gauche — les rubriques de la Fiche, le
carnet d'entretien, le règlement — et la page choisie à droite (#278) ; la page et la
fiche ouvertes s'y retrouvent après un arrêt par iOS ; plié, la barre du bas.
**Notifications** : la cloche de chaque écran. Sur le téléphone, ne sonnent que l'alerte d'une actualité marquée
urgente par le conseil syndical ou l'administrateur (#283) et, chez eux seuls, celle d'un dossier urgent (#889) : l'offre « Être averti sur ce téléphone » (#17) s'ouvre dans la cloche, jamais au lancement,
et la bannière dit le titre, les pastilles et le début du texte (#809), que l'appareil lit sur
la résidence (contrat 4.17.0) : Apple ne reçoit qu'une phrase fixe. Relais allumé (#318).
**Sans réseau** (#101), une résidence dont la session est gardée sous Face ID se
rouvre sur sa dernière lecture — le fil, les dossiers et leur détail, le profil,
l'annuaire, les documents et photos déjà ouverts —, datée en haut de l'écran
(« Hors ligne — à jour au 10/11/2026 à 14:32 ») ; on consulte, on n'agit pas : les
gestes restent en place, grisés, et disent pourquoi. Le réseau revenu, la session
reprend et tout se relit. Cette lecture est chiffrée, hors des sauvegardes, effacée à
la déconnexion et au-delà de 7 jours ; rien de l'administration ni de l'Espace CS.
**Installation suspendue** par la référence (Registre R6, #262, contrat 2.5.0) : en lecture
seule, le bandeau du site le dit sous la barre de chaque page, à la connexion et au
retour ; un geste
refusé (403, ou 409 au sixième compte du mode limité) dit la phrase du serveur, mot pour
mot. Le **carnet d'entretien** marque « À venir » un contrat qui n'a pas commencé (#259). Sous la version minimale que sert la résidence (#890, coprofirst#4301), une invitation à mettre l'app à jour se ferme d'un toucher ; la version installée ne part nulle part.

**Mesure d'audience** (coprofirst#2726, #198, contrat 1.31.0) : chaque écran vu part à la
résidence sous le chemin de la page équivalente du site (`/tickets/12`, `/admin#telemetry`)
et le canal « App iPhone », par lots de 20 au plus, toutes les 30 s et au passage en
arrière-plan — comme le site, que le tableau de bord mêle alors à l'app. La mesure ne se
rattache au compte qu'**avec son accord** (coprofirst#4226, #858, contrat 4.32.0), demandé à
l'ouverture puis au Profil ; sans réponse, ou avec « Non, anonyme », les pages sont comptées sans le compte.
Rien ne part si le compte a refusé à l'ancien texte, ni vers une résidence qui ne dit pas servir au moins le
plancher de l'app (une installation antérieure au contrat 1.31.0 compterait l'app comme le
site ; une version illisible ne dit rien, #254), ni hors ligne ; aucun identifiant d'appareil,
seulement sa classe — iPhone, iPad, Mac, Vision Pro (coprofirst#2774, #229). La **TV d'un
compte** (le Fil, `/tableau-de-bord`) et l'**Apple Watch** (la cloche, `/notifications`)
comptent aussi leurs pages vues, à l'ouverture et au retour au premier plan, classes « Apple
TV » et « Apple Watch », avec le jeton de l'appareil — à partir du contrat 2.19.0 seulement
(coprofirst#3195 : en dessous, le serveur rangerait le lot en anonyme, sans le refus du
compte) ; la montre, de plus, si l'iPhone le lui permet à la liaison (aucun refus connu au
Profil ; le serveur applique le refus). L'onglet
Télémétrie montre la répartition servie : « Accès : site ou application », et l'accès de
chaque page quand la période en a plusieurs.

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
  la montée exigerait (champs devenus requis, fichiers qui changeraient).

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
