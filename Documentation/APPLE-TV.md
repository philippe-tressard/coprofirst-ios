<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# L'Apple TV : la TV du compte

Une page du [README](../README.md), « L'Apple TV : la TV du compte ».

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
