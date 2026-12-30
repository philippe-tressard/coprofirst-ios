<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Confidentialité : la fiche, les étiquettes « App Privacy », le manifeste

Lot P4 de la spec push (#19). Trois textes disent ce que l'app fait des données, et ils
disent la même chose (`standards/14` §3 bis, déclaré = réel) :

| Texte | Où | Qui l'écrit |
|---|---|---|
| le manifeste embarqué | `CoproFirst/PrivacyInfo.xcprivacy` | ce dépôt |
| les manifestes propres : Apple TV (#218), Apple Watch (#226) | `CoproFirstTV/PrivacyInfo.xcprivacy` (*Product Interaction* seul, #456), `CoproFirstWatch/PrivacyInfo.xcprivacy` (*User ID* et *Product Interaction*, #456) — chacun jugé sur le code que SA cible compile, sans type que l'app ne déclare (une seule fiche) : `scripts/confidentialite_cibles.py` | ce dépôt |
| la fiche et les étiquettes | App Store Connect | **Philippe**, à partir de ce fichier (§9) |
| la politique de confidentialité | <https://coprofirst.fr/confidentialite.html#t-application> | le dépôt `coprofirst-site` |

**Ce fichier est lu par un contrôle** : `scripts/verifier-confidentialite.py`, rejoué par
`scripts/verifier-depot.sh` (pre-commit, CI). Les tableaux précédés d'une marque
`<!-- table:… -->` et les preuves (un chemin, le signe ›, un extrait, chacun entre accents
graves) sont comparés au code,
au manifeste, à `project.yml` et à `Package.resolved`, dans les deux sens. Un envoi neuf,
un module neuf, un droit neuf : le contrôle échoue tant que ce fichier **et** le manifeste
ne le disent pas. Ne pas reformater ces tableaux ; une preuve est un extrait exact du code.

Les règles d'Apple changent : types de données, raisons admises et questionnaire ont été
relus dans sa documentation le 11/11/2026. **Les relire avant chaque saisie.**

## 1. Le choix : déclarer ce qui part vers la résidence

L'app n'envoie rien à l'éditeur elle-même : elle parle à **l'installation que l'utilisateur a
choisie** (le site de sa résidence), qui garde ce qu'il y écrit. **Une exception, côté serveur**
(coprofirst v4.1.0, #813) : si la résidence active le service `remontee_bugs`, coupé par défaut,
elle transmet à l'éditeur un dossier « Bug » et les réponses de son auteur (§5). **Et un passage** :
le relais des notifications, allumé depuis le 25/12/2026 (#318), est tenu par l'éditeur ; il reçoit
de la résidence le jeton d'appareil et l'abonnement, jamais le contenu d'une alerte, et ne garde
rien (§4, §8). Apple définit la
« collecte » comme une donnée transmise hors de l'appareil et gardée par le développeur ou
ses partenaires. Une app cliente d'un serveur tenu par un tiers peut soutenir qu'elle ne
collecte rien.

**Ce dépôt déclare quand même** ces données, liées à la personne, pour la finalité
« fonctionnement de l'app » — et les écrans vus pour la mesure d'audience de la résidence
(§5) :

- l'éditeur tient lui-même des installations (la démonstration, sa propre résidence), et
  une offre hébergée est à l'étude : « rien n'est collecté » y serait faux ;
- une déclaration plus étroite que la réalité est un manquement ; plus large, non ;
- l'étiquette dit alors à l'utilisateur ce qui quitte son téléphone, ce qui est vrai
  quel que soit l'hébergeur.

⚠️ C'est une lecture prudente, pas un avis juridique. Si Philippe retient l'autre lecture
(« Data Not Collected »), le manifeste, le §5 et le §6 changent ensemble — le contrôle
l'impose.

## 2. Ce qui sort de l'appareil

Les seuls fichiers qui ouvrent une connexion (`URLSession`, `URLRequest`) :

<!-- table:portes -->
| Fichier | Vers qui | Ce qui part |
|---|---|---|
| `Paquets/ClientAPI/Sources/ClientAPI/ClientCoproFirst.swift` | l'installation choisie | le client généré : toutes les routes de l'API, sous `/api` |
| `CoproFirst/Session/ServiceAPI.swift` | l'installation choisie | une session HTTP par hôte, éphémère, cookies en mémoire ; depuis la 1.4, chaque requête dit la langue appliquée (`Accept-Language`, `Session/LangueDesReponses.swift`, #546), et la langue choisie au Profil part avec le compte (`patchAuthMe`, `OtherDataTypes`, déjà déclaré) |
| `CoproFirst/Session/ServiceAPI+Detail.swift` | l'installation choisie | les photos et pièces jointes de `/uploads/`, hors du contrat, par la même session (le logo et les documents passent par le client généré, #345) |
| `CoproFirst/Session/PreuveAASA.swift` | l'installation choisie | lecture de `/.well-known/apple-app-site-association`, sans cookie |
| `CoproFirst/Fonctions/Notifications/Push/Avertissement/BanniereDetaillee.swift` | la résidence dont vient l'alerte (#809) | l'extension de notification, à l'arrivée d'une alerte urgente : `GET /appareils/avertissement` par le client généré, le **jeton de lecture** de l'appareil en porteur — il n'ouvre que cette lecture ; session éphémère, sans cookie, 8 s au plus |
| `CoproFirstWatch/Liaison/ClientDeLaMontre.swift` | la résidence reliée à l'Apple Watch (#226) | `GET /notifications`, et ses pages vues (`POST /telemetry/collect`, #456) si l'iPhone le permet, par le client généré, le jeton de montre en porteur ; session éphémère, sans cookie |
| `CoproFirstTV/Entree/DecouverteAPI.swift` | l'installation saisie sur l'Apple TV | GET /config par le client généré, session éphémère, sans cookie ni compte |
| `CoproFirstTV/Appairage/ServiceEcranTV+API.swift`, `CoproFirstTV/Fil/FilDuCompte+API.swift` | l'installation de l'Apple TV | l'appairage (codes tirés par le serveur), puis, avec le jeton « tv » du compte (#443), la LECTURE de ses alertes, de son Fil et de sa Communauté (GET seul) et de leurs photos de `/uploads/` (par l'intercepteur du jeton, vers l'hôte de l'installation seul) — session éphémère, sans cookie ; rien n'est envoyé que le jeton, et, pour la TV d'un compte seule (portée « tv »), ses pages vues (`POST /telemetry/collect`, #456 : `CoproFirstTV/Audience/MesureDeLaTV.swift`) |
| `CoproFirst/Entree/Contenu/Vitrine.swift` | `coprofirst.fr` (l'éditeur) | lecture de `contenu.json` à l'ouverture de l'accueil, sans cookie ni identifiant |

Preuves : `CoproFirst/Session/ServiceAPI.swift` › `let configuration = URLSessionConfiguration.ephemeral` ;
`CoproFirst/Session/PreuveAASA.swift` › `configuration.httpCookieAcceptPolicy = .never` ;
`CoproFirstTV/Entree/DecouverteAPI.swift` › `URLSession(configuration: .ephemeral)` ;
`CoproFirstWatch/Liaison/ClientDeLaMontre.swift` › `session: URLSession(configuration: .ephemeral)` ;
`CoproFirstTV/Appairage/ServiceEcranTV+API.swift` › `session: URLSession(configuration: .ephemeral)` ;
`CoproFirst/Entree/Contenu/Vitrine.swift` › `case .fr: URL(string: "https://coprofirst.fr/contenu.json")` ;
`CoproFirst/Entree/Contenu/Vitrine.swift` › `case .en: URL(string: "https://coprofirst.fr/en/contenu.json")` (#592).

La lecture de `contenu.json` ne porte rien de l'utilisateur, mais c'est une requête : le
site de l'éditeur et son intermédiaire (Cloudflare) voient l'adresse IP, comme pour toute
visite. Les notifications, elles, ne partent pas de l'app : la résidence passe par le
relais de l'éditeur, puis par Apple (§4).

## 3. Ce qui reste sur l'appareil

| Quoi | Où | Preuve |
|---|---|---|
| le jeton de session, **si** Face ID est activé | Trousseau, biométrie, jamais synchronisé | `CoproFirst/Session/Trousseau.swift` › `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .biometryCurrentSet` |
| le courriel de la dernière connexion, par résidence | Trousseau, sans biométrie | `CoproFirst/Session/InstallationsConnues.swift` › `coffre.ranger(Data(email.utf8), Self.prefixeIdentifiant + installation.hote)` |
| le profil dans la résidence (statut, rôles, logement) | Trousseau, sans biométrie | `CoproFirst/Session/InstallationsConnues.swift` › `coffre.ranger(donnees, Self.prefixeProfil + installation.hote)` ; `CoproFirst/Session/CoffreDuCompte.swift` › `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` |
| l'identifiant du compte dans la résidence (`id` de `GET /auth/me`, #94), le temps d'une session : il dit quel compte d'« Utilisateurs » est celui du lecteur | avec le profil, au Trousseau ; effacé à la déconnexion | `CoproFirst/Donnees/ProfilResidence.swift` › `idCompte: moi.id` ; `CoproFirst/Session/Parcours.swift` › `connues.oublierLeCompte(installation)` |
| Apple TV : l'appairage (sa résidence, le jeton et sa portée — « tv », qui lit ce que le compte voit, sans rien écrire, #443 ; la seule depuis #464) ; oublié quand le serveur ne reconnaît plus le jeton (TV retirée du profil, échue), désappairé à la télécommande, ou, pour un écran de hall gardé d'avant la coupure, au lancement. Ce que la TV lit n'est gardé qu'en mémoire, jamais sur le disque | Trousseau, sans biométrie, jamais synchronisé | `CoproFirstTV/Appairage/MemoireEcran.swift` › `private static let cle = "ecran-de-hall"` ; `CoproFirstTV/EcranDeHall/HallTV.swift` › `memoire.oublier()` |
| l'identifiant de l'Apple Watch reliée, par résidence (#226) — jamais son jeton | réglages | `CoproFirst/Fonctions/Notifications/Montre/LiaisonsMontre.swift` › `"montre:\(installation.hote)"` |
| **sur l'Apple Watch** : la résidence reliée (adresse, nom) et son jeton de montre (#226) | Trousseau de la montre, sans invite, jamais synchronisé ; effacé quand l'iPhone ferme la résidence ou que le serveur refuse le jeton | `CoproFirstWatch/Liaison/CoffreLiaison.swift` › `CoffreTrousseau(service: "fr.coprofirst.app.montre.liaison")` ; `CoproFirstWatch/Liaison/LiaisonDeLaMontre.swift` › `if luAuCoffre { coffre.effacer() }` |
| **sur l'Apple Watch** : la dernière cloche lue en ligne (titres, corps, dates des alertes), pour la relire sans réseau (#226, lot 3) | `Application Support` de la montre, chiffré jusqu'au premier déverrouillage, **exclu des sauvegardes** ; effacée au-delà de 7 jours, et dès que la montre n'est plus reliée ou que le jeton est refusé | `CoproFirstWatch/HorsLigne/ClocheGardee.swift` › `valeurs.isExcludedFromBackup = true` ; `CoproFirstWatch/HorsLigne/ClocheGardee.swift` › `maintenant.timeIntervalSince(gardee.aJourAu) <= LectureGardee.dureeMax` ; `CoproFirstWatch/Liaison/LiaisonDeLaMontre.swift` › `garde.effacer()` |
| **sur l'Apple Watch** : le résumé du widget — le nombre de non lues et d'urgentes, ou « non reliée », sans aucun titre ni nom de résidence | le conteneur de l'App Group, sur la montre | `CoproFirstWatch/Widget/ResumeCloche.swift` › `case compte(nonLues: Int, urgentes: Int)` |
| les résidences ouvertes (adresse, nom) | réglages (`UserDefaults`) | `CoproFirst/Session/InstallationsConnues.swift` › `private static let cle = "installations-connues"` |
| Face ID déjà proposé, par résidence | réglages | `CoproFirst/Session/InstallationsConnues.swift` › `reglages.set(true, forKey: "faceid-propose." + installation.hote)` |
| l'abonnement push, par résidence | réglages | `CoproFirst/Fonctions/Notifications/Push/AbonnementsPush.swift` › `private static let cle = "push-abonnements"` |
| le jeton de lecture d'une alerte et l'adresse de sa résidence, par abonnement (#809) — jamais la session | Trousseau, sans biométrie, jamais synchronisé, dans le **groupe partagé** avec l'extension de notification, qui n'a que lui dans ses droits ; 60 jours au plus, remplacé à chaque ouverture, effacé à la déconnexion et quand le serveur refuse la session, avec les notifications encore affichées de cette résidence | `CoproFirst/Fonctions/Notifications/Push/Avertissement/FicheDAvertissement.swift` › `static let groupe = "GUX8KASNTG.fr.coprofirst.app.avertissement"` ; `CoproFirst/Session/LectureGardee/ServiceHorsLigne.swift` › `CoffreDAvertissement().oublier(hote: hote)` |
| la date du report de l'offre de notifications | réglages | `CoproFirst/Fonctions/Notifications/Push/NotificationsPush.swift` › `private static let cleReport = "push-offre-reportee"` |
| le thème choisi | réglages | `CoproFirst/Fonctions/Profil/ThemeChoisi.swift` › `@AppStorage(ThemeChoisi.cle)` |
| la dernière lecture de la vitrine, une par langue de l'interface (#592) | cache de l'app | `CoproFirst/Entree/Contenu/Vitrine.swift` › `dossier?.appendingPathComponent(nomDuCache(langue))` ; `CoproFirst/Entree/Contenu/Vitrine.swift` › `case .en: "contenu-vitrine-en.json"` |
| un document ou une pièce jointe ouverts, l'export des données de navigation | dossier temporaire, chiffré ; la liste : `CoproFirst/Commun/Session/Fichiers.swift` › `enum Copie: String, CaseIterable` | `CoproFirst/Commun/Session/Fichiers.swift` › `static let protection: Data.WritingOptions = [.atomic, .completeFileProtection]` |
| la dernière lecture de la résidence, **si** Face ID est activé (#101) : fil, affaires (liste et détail, messages, Historique), profil, annuaire, documents et photos déjà ouverts — rien de l'administration ni de l'Espace CS, aucun jeton ni cookie | `Application Support`, un dossier par résidence, chiffré (`.complete`), **exclu des sauvegardes** iCloud et Finder ; effacée au-delà de 7 jours sans lecture fraîche | `CoproFirst/Session/LectureGardee/LecturesGardees.swift` › `exclue.isExcludedFromBackup = true` ; `CoproFirst/Session/LectureGardee/HorsLigne.swift` › `static let joursMax = 7` ; `CoproFirst/Session/LectureGardee/GarderLesLectures.swift` › `static let operations: Set<String> = [` |

La déconnexion efface la session — le jeton, la dernière lecture gardée et les copies des
fichiers ouverts, à une seule porte : `CoproFirst/Session/LectureGardee/ServiceHorsLigne.swift` › `Trousseau.supprimer(pour: hote)` ;
`CoproFirst/Session/LectureGardee/ServiceHorsLigne.swift` › `lectures.effacer(hote)` ;
`CoproFirst/Session/LectureGardee/ServiceHorsLigne.swift` › `Fichiers.effacerLesCopies()`.
Une session que le serveur refuse — à la reprise comme en cours d'usage (#248) — efface de même ; l'une et l'autre retirent aussi du profil
gardé l'identifiant du compte (`CoproFirst/Session/InstallationsConnues.swift` › `profil.idCompte = nil`),
que le prochain `GET /auth/me` redit — il ne quitte pas l'appareil. La lecture gardée ne quitte jamais
l'appareil : elle ne change donc rien au §5 (rien de plus n'est « collecté »), mais elle se
dit ici et dans la politique de confidentialité du site (`coprofirst-site`, à mettre à jour).
« Oublier toutes les résidences » efface le courriel et le profil. Le compte supprimé (#875) efface de même
le courriel, le profil, la session, l'abonnement aux notifications et la liaison de la montre, sans une requête de plus :
`CoproFirst/Session/Parcours+CompteSupprime.swift` › `connues.oublierLaPersonne(installation)`. La raison et le
commentaire qu'on peut y joindre partent à la résidence avec `postAuthDemandeSuppression` (§5). La caméra lit le QR
code sur l'appareil (`CoproFirst/Entree/Decouverte/ScannerQRView.swift` › `DataScannerViewController(`),
aucune image n'est gardée ni envoyée ; Face ID est vérifié par iOS.

## 4. Les droits, les autorisations, les notifications

<!-- table:droits -->
| Droit (`project.yml`) | À quoi il sert | Ce qu'en dit la fiche |
|---|---|---|
| `aps-environment` | recevoir les notifications d'APNs | notifications, ci-dessous |
| `com.apple.developer.usernotifications.time-sensitive` | laisser un avis **urgent** traverser le mode Concentration | Apple apprend qu'un avis est urgent, rien de son contenu |
| `keychain-access-groups` | l'app laisse à son extension de notification le jeton de lecture d'une alerte, dans un groupe du Trousseau qu'elles sont seules à partager (#809) | aucune donnée ne quitte l'appareil par là ; l'extension n'a pas accès à la session |
| `com.apple.developer.associated-domains` | ouvrir l'app par un lien du site d'une résidence connue | aucune donnée : iOS lit le fichier d'association chez Apple |
| `com.apple.security.application-groups` | l'Apple Watch et son widget partagent le résumé de la cloche (`group.fr.coprofirst.app`, #226) | des nombres seulement, sur la montre ; rien ne quitte l'appareil |

<!-- table:autorisations -->
| Autorisation (`project.yml`) | Ce que l'app en fait |
|---|---|
| `NSCameraUsageDescription` | lire le QR code de la fiche d'arrivée ; l'image reste sur l'appareil |
| `NSFaceIDUsageDescription` | rouvrir la session gardée au Trousseau ; l'app ne reçoit que la réponse d'iOS |

**Ce que les notifications transmettent** (spec push de coprofirst §5 et §7, lue à la
version du plancher) :

- l'app envoie à la résidence, si l'utilisateur a accepté les notifications, le jeton
  d'appareil d'APNs, la plateforme (`apns`, une constante) et un **abonnement** aléatoire
  tiré par l'app — rien d'autre ; et seulement si le relais est allumé dans l'app et que la
  résidence ne fait sonner que l'alerte d'une actualité urgente ou d'un dossier urgent (#283, #889) :
  `CoproFirst/Fonctions/Notifications/Push/ServiceAppareils.swift` › `jeton: appareil.jeton.hexadecimal.enClair`,
  `CoproFirst/Fonctions/Notifications/Push/AbonnementsPush.swift` › `var generateur = SystemRandomNumberGenerator()`,
  `CoproFirst/Fonctions/Notifications/Push/NotificationsPush.swift` › `guard autorisation == .accordee else { return }`,
  `CoproFirst/Fonctions/Notifications/Push/RelaisPush.swift` › `static let courant = RelaisPush(allume: true, depuis: .plancher)` ;
- le jeton ne s'écrit ni dans un journal ni sur le disque :
  `CoproFirst/Fonctions/Notifications/Push/JetonAPNs.swift` › `let hexadecimal: JetonMasque`,
  `Paquets/ClientAPI/Sources/ClientAPI/JetonMasque.swift` › `public static let masque = "‹jeton masqué›"` ;
- à la déconnexion, l'appareil se retire :
  `CoproFirst/Fonctions/Notifications/Push/NotificationsPush.swift` › `retirerAppareil(abonnement, dans: installation)` ;
- ce qui part chez Apple est composé par le relais, pas par l'app ni par la résidence : le
  texte fixe « Vous avez une nouvelle notification. » et l'abonnement. Ni nom, ni résidence,
  ni objet, ni nombre ;
- le titre, les pastilles et le début du texte que montre la bannière (#809) ne passent donc
  pas par Apple : l'extension de l'app les lit sur la résidence, une fois la notification
  arrivée, et les remet à iOS sur l'appareil. Lecture impossible : la phrase fixe reste ;
  aperçus masqués dans les Réglages : la phrase fixe aussi
  (`CoproFirst/Fonctions/Notifications/Push/DelegueApp.swift` › `hiddenPreviewsBodyPlaceholder: TextesPush.sansApercu`) ;
- pour un avis urgent seulement, la charge porte le niveau *time-sensitive* :
  `project.yml` › `com.apple.developer.usernotifications.time-sensitive: true`.

**L'Apple Watch** (#226) a son propre manifeste ; ce qu'elle reçoit, garde, envoie et mesure
est dans son annexe, [`confidentialite-apple-watch.md`](confidentialite-apple-watch.md).

## 5. Le questionnaire « App Privacy » : les réponses

**« Collectez-vous des données depuis cette app ? » → Oui** (§1). Puis cocher ces onze
types, et eux seuls (le dixième, *Customer Support*, publié dans App Store Connect le 25/12/2026, #813 ; le onzième, *Photos or Videos*, **à saisir avant la version qui porte la photo de profil**, #893). Pour **chacun** : lié à l'identité de l'utilisateur : **Oui** ;
utilisé pour le suivi (*tracking*) : **Non** ; finalité **App Functionality** seule — sauf
*Product Interaction*, finalité **Analytics** seule.

<!-- table:donnees -->
| Type (manifeste) | Case d'App Store Connect | Ce que c'est | Preuve |
|---|---|---|---|
| `NSPrivacyCollectedDataTypeName` | Contact Info › Name | nom et prénom du profil ; à l'arrivée ou à l'achat déclaré, le nom de l'ancien copropriétaire et celui de l'interphone, facultatifs (#837) | `CoproFirst/Fonctions/Profil/ServiceAPI+Profil.swift` › `nom: saisie.nom.trimmingCharacters(in: .whitespaces)` |
| `NSPrivacyCollectedDataTypeEmailAddress` | Contact Info › Email Address | le courriel de connexion | `CoproFirst/Session/ServiceAPI.swift` › `body: .json(.init(email: email, password: motDePasse))` |
| `NSPrivacyCollectedDataTypePhoneNumber` | Contact Info › Phone Number | le téléphone du profil | `CoproFirst/Fonctions/Profil/ServiceAPI+Profil.swift` › `telephone: saisie.telephone.nulSiVide` |
| `NSPrivacyCollectedDataTypeEmailsOrTextMessages` | User Content › Emails or Text Messages | les messages d'une affaire | `CoproFirst/Session/ServiceAPI+Detail.swift` › `postTicketsTicketIdMessages(` |
| `NSPrivacyCollectedDataTypeCustomerSupport` | User Content › Customer Support | un dossier « Bug » et les réponses de son auteur, que la résidence transmet à l'éditeur si elle a activé `remontee_bugs` (#813) : titre, description, rôle, nom de la résidence, lien et date du dossier, gardés 12 mois dans un dépôt privé chez GitHub ; ni nom ni adresse de l'auteur, mais le lien mène à son dossier, donc « lié à l'identité » | `CoproFirst/Fonctions/Affaires/Donnees/ServiceAffaires+API.swift` › `postTickets(body: .json(corps))` |
| `NSPrivacyCollectedDataTypeOtherUserContent` | User Content › Other User Content | affaires, annonces, idées, avis, votes, questions, demandes de badge | `CoproFirst/Fonctions/Affaires/Donnees/ServiceAffaires+API.swift` › `postTickets(body: .json(corps))` |
| `NSPrivacyCollectedDataTypePhotosorVideos` | User Content › Photos or Videos | la photo de profil que la personne choisit dans le sélecteur du système (aucun accès à la photothèque), réduite et réécrite sans lieu, date ni appareil avant de partir ; vue des comptes de la résidence | `CoproFirst/Fonctions/Profil/ServiceAPI+Profil.swift` › `postUploadsAvatar(body: CorpsPhoto.avatar(jpeg: jpeg))` |
| `NSPrivacyCollectedDataTypeUserID` | Identifiers › User ID | le compte et sa session (cookies posés par la résidence), et le jeton de l'Apple Watch | `CoproFirst/Session/ServiceAPI.swift` › `poserCookie("refresh_token", valeur: jeton.enClair, installation)` |
| `NSPrivacyCollectedDataTypeDeviceID` | Identifiers › Device ID | le jeton d'appareil d'APNs et l'abonnement ; l'Apple Watch reliée au compte (sa plateforme, ses dates) | `CoproFirst/Fonctions/Notifications/Push/ServiceAppareils.swift` › `abonnement: appareil.abonnement` |
| `NSPrivacyCollectedDataTypeOtherDataTypes` | Other Data › Other Data Types | mot de passe à la connexion, société, fonction, statut et bâtiment demandés, réglages du compte, rôles donnés par un administrateur (avec son mot de passe pour Admin et Opérateur, #859), nom changé confirmé, arrivée ou achat déclaré (date, biens, #837) | `CoproFirst/Fonctions/Profil/ServiceAPI+Profil.swift` › `societe: societe, telephone` |
| `NSPrivacyCollectedDataTypeProductInteraction` | Usage Data › Product Interaction | les écrans vus, sous le chemin de la page équivalente du site (`/tickets/12`, `/admin#telemetry`), et le canal « App iPhone » : la mesure d'audience de la résidence (coprofirst#2726), liée au compte **avec son accord seulement** (question posée à l'ouverture et au Profil, coprofirst#4226, #858 ; sans réponse, comptée sans le compte), « Non, anonyme » (coprofirst#4287, contrat 4.38.0, #871) : envoyée, et comptée par la résidence sans le compte ; **pas** envoyée si le compte a refusé à l'ancien texte ; la classe de l'appareil (iPhone, iPad, Mac, Vision Pro — coprofirst#2774, #229), une catégorie qui ne fait pas un type de plus ; ni identifiant d'appareil ni modèle ; la TV d'un compte et l'Apple Watch (#456) comptent aussi leurs pages vues (le Fil, la cloche ; classes « Apple TV », « Apple Watch »), liées au compte de leur jeton, sur une installation qui dit son contrat (2.19.0, coprofirst#3195, au plancher depuis #473 ; un contrat absent n'envoie rien) | `CoproFirst/Session/Audience/EnvoiAudience.swift` › `postTelemetryCollect(body: .json(lot))` ; `CoproFirst/Session/Audience/MesureAudience+Residence.swift` › `return profil?.mesureCoupee == false` ; `CoproFirst/Donnees/ProfilResidence.swift` › `var mesureCoupee: Bool? { mesureMuette ?? refusMesure }` ; `CoproFirst/Session/Parcours+Mesure.swift` › `audience.oublier()` ; `CoproFirst/Session/Audience/MesureAudience+Residence.swift` › `var mesurableParLaMontre: Bool { sert(.plancher) && profil?.mesureCoupee != true }` ; `CoproFirstTV/Audience/MesureDeLaTV.swift` › `var mesurable: Bool { residence.sert(.plancher) }` |

**Pourquoi *Customer Support*** (règle d'Apple relue le 25/12/2026, « App privacy details ») : ce
type est « Data generated by the user during a customer support request », et *Other User
Content* n'est que le reste. La finalité *App Functionality* comprend l'assistance, et *Analytics* est
chez Apple l'étude du comportement des personnes, pas la correction d'un défaut : elle ne se coche pas
ici, à l'inverse de Google Play (coprofirst-android#704). La dispense
des demandes d'assistance facultatives ne joue pas : elle veut, entre autres, le nom du compte
affiché dans le formulaire d'envoi, que « Nouveau dossier » ne montre pas. Une lecture prudente,
comme au §1. Une correction (`patchTicketsTicketId`) en est aussi : le serveur relit le dossier au
moment de l'envoyer.

**Ce qui n'est PAS coché, et pourquoi :**

- *Usage Data › Other Usage Data*, *Diagnostics* : l'app n'envoie que les écrans vus
  (*Product Interaction*, ci-dessus) — ni durée, ni geste, ni erreur, aucun rapport de
  plantage ;
- *Search History* : le terme d'une recherche part à la résidence pour y répondre
  (`CoproFirst/Fonctions/Affaires/Donnees/ServiceAffaires+API.swift` › `getTicketsRecherche(query: .init(q: terme))`),
  qui ne le garde pas (lu dans coprofirst à la version du plancher, non contrôlé ici) ;
- *Location*, *Contacts*, *Health*, *Financial Info*, *Browsing History*, *Purchases*,
  *Sensitive Info* : l'app n'en lit ni n'en envoie. Elle ne joint aucune photo à un
  dossier (la photo de profil seule part) ; la caméra ne sert qu'au QR code ;
- *Tracking* : aucun. `NSPrivacyTracking` est faux, aucun domaine de traçage, aucun
  identifiant publicitaire, aucun SDK de mesure (§7).

Le mot de passe n'a pas de case chez Apple : il est rangé sous « Other Data Types ». Le
bâtiment demandé dans une demande de modification est un identifiant de la résidence,
pas une adresse saisie : il y est aussi. À revoir si Philippe juge que « Physical
Address » s'applique.

## 6. Chaque envoi, classé

Tous les appels d'écriture du client généré, et le type de donnée que chacun porte
(« — » : un geste sur un objet existant, sans donnée saisie).
Les trois aperçus d'une saisie (`postLecturesApercu`, `postPerimetresLibelle`,
`postNomsAffiche`, #129, #130, #135) envoient ce qui est en train d'être saisi pour que
la résidence le nomme ; elle ne le garde pas (« Rien n'est lu ni écrit en base », lu
dans coprofirst à la version du plancher, non contrôlé ici).

<!-- table:envois -->
| Envoi | Type de donnée |
|---|---|
| `postAuthLogin` | `EmailAddress` `UserID` `OtherDataTypes` |
| `postAuthRefresh` | `UserID` |
| `postAuthPasskeysConnexionDefi` | — |
| `postAuthPasskeysConnexion` | `UserID` `OtherDataTypes` |
| `postAuthAppSession` | `UserID` `OtherDataTypes` |
| `postAuthLogout` | — |
| `postAuthChangePassword` | `OtherDataTypes` |
| `postAuthMoyensDEntreeRevue` | `OtherDataTypes` |
| `postAuthMotDePasseOublie` | `EmailAddress` |
| `patchAuthMe` | `Name` `EmailAddress` `PhoneNumber` `OtherDataTypes` |
| `postAuthMeDemandeModification` | `OtherDataTypes` |
| `postAuthDemandeSuppression` | `OtherDataTypes` |
| `deleteAuthDemandeSuppression` | — |
| `patchAuthMeOptOutTelemetrie` | `OtherDataTypes` |
| `postAuthQuestionMesureFermer` | `OtherDataTypes` |
| `postAuthQuestionMesurePlusTard` | `OtherDataTypes` |
| `deleteAuthMeTelemetrie` | — |
| `postAppareils` | `DeviceID` |
| `postAppareilsAbonnementJetonLecture` | `DeviceID` |
| `postTelemetryCollect` | `ProductInteraction` |
| `deleteAppareilsAbonnement` | `DeviceID` |
| `postMontres` | `DeviceID` |
| `postMontresMontreIdRenouveler` | `DeviceID` |
| `deleteMontresMontreId` | `DeviceID` |
| `postTickets` | `OtherUserContent` `CustomerSupport` |
| `patchTicketsTicketId` | `OtherUserContent` `CustomerSupport` |
| `postTicketsTicketIdEvolutions` | `OtherUserContent` `CustomerSupport` |
| `patchTicketsTicketIdEvolutionsEvolId` | `OtherUserContent` |
| `deleteTicketsTicketIdEvolutionsEvolId` | — |
| `postTicketsTicketIdMessages` | `EmailsOrTextMessages` `CustomerSupport` |
| `patchTicketsTicketIdMessagesMsgId` | `EmailsOrTextMessages` |
| `deleteTicketsTicketIdMessagesMsgId` | — |
| `postTicketsTicketIdReclassement` | — |
| `postSignalements` | `OtherUserContent` |
| `postMasquages` | `OtherUserContent` |
| `deleteMasquagesAuteurId` | — |
| `postLecturesApercu` | `OtherUserContent` |
| `postPerimetresLibelle` | `OtherUserContent` |
| `postNomsAffiche` | `Name` |
| `postUploadsAvatar` | `PhotosorVideos` |
| `deleteUploadsAvatar` | — |
| `postReglementQuestions` | `OtherUserContent` |
| `postAnnonces` | `OtherUserContent` |
| `patchAnnoncesAnnonceIdStatut` | — |
| `deleteAnnoncesAnnonceId` | — |
| `postAnnoncesCibleIdReponses` | `OtherUserContent` |
| `deleteAnnoncesCibleIdReponsesRepId` | — |
| `postAnnoncesHall` | `OtherUserContent` |
| `patchAnnoncesHallAnnonceId` | — |
| `deleteAnnoncesHallAnnonceId` | — |
| `postAnnoncesHallAnnonceIdRenvoyerEmail` | — |
| `postTelevisions` | `OtherUserContent` |
| `deleteTelevisionsTelevisionId` | — |
| `postEcransAppairage` | — |
| `postEcransAppairageJeton` | — |
| `postIdees` | `OtherUserContent` |
| `postIdeesIdeeIdVoter` | `OtherUserContent` |
| `postIdeesCibleIdReponses` | `OtherUserContent` |
| `deleteIdeesCibleIdReponsesRepId` | — |
| `postSondagesSondageIdVoter` | `OtherUserContent` |
| `postSondagesSondageIdCommenter` | `OtherUserContent` |
| `deleteSondagesSondageIdCommentairesCommentaireId` | — |
| `postAvis` | `OtherUserContent` |
| `patchAvisAvisId` | `OtherUserContent` |
| `patchAvisAvisIdArchivage` | — |
| `postPrestatairesNotations` | `OtherUserContent` |
| `patchPrestatairesNotationsNId` | `OtherUserContent` |
| `deletePrestatairesNotationsNId` | — |
| `putAuthMonArrivee` | `Name` `OtherDataTypes` |
| `putAdminUtilisateursUtilisateurIdArrivee` | `Name` `OtherDataTypes` |
| `postAdminUtilisateursUtilisateurIdArriveeTraiter` | — |
| `postAdminUtilisateursUtilisateurIdSocieteConfirmer` | — |
| `postAdminUtilisateursUtilisateurIdLotsDuNomConfirmer` | — |
| `postAdminSecondsLocatairesMemeFoyer` | — |
| `postAdminSecondsLocatairesDepart` | `OtherDataTypes` |
| `postAccesCommandes` | `OtherUserContent` |
| `postAccesDeclarerBadge` | `OtherDataTypes` |
| `patchAccesVigiksVigikIdPerdu` | `OtherUserContent` |
| `patchAccesTelecommandesTcIdPerdu` | `OtherUserContent` |
| `putAccesTypeCleObjetIdPersonneExterieure` | `Name` `EmailAddress` `PhoneNumber` `OtherUserContent` |
| `deleteAccesTypeCleObjetIdPersonneExterieure` | — |
| `postBailleurBauxBailIdRecupererAcces` | — |
| `postBailleurBauxBailIdTransfererAcces` | — |
| `postBailleurBauxBailIdAnnulerSortie` | — |
| `postBailleurArrivants` | `Name` `EmailAddress` `PhoneNumber` `OtherUserContent` |
| `patchBailleurArrivantsBailId` | `Name` `EmailAddress` `PhoneNumber` `OtherUserContent` |
| `postBailleurArrivantsBailIdTerminer` | — |
| `postBailleurArrivantsBailIdAnnulerSortie` | — |
| `postBailleurArrivantsBailIdRemettreAcces` | — |
| `postBailleurArrivantsBailIdRendreAcces` | — |
| `postBailleurArrivantsBailIdBienvenue` | — |
| `postBailleurArrivantsBailIdCommentaires` | `OtherUserContent` |
| `postBailleurBauxBailIdCommentaires` | `OtherUserContent` |
| `postBailleurMesLocationsBailIdCommentaires` | `OtherUserContent` |
| `postBailleurMesLotsLouesLotIdRendre` | `OtherUserContent` |
| `postBailleurLotsLotIdLocatairesLocataireIdRetirer` | `OtherUserContent` |
| `postDelegations` | `OtherUserContent` |
| `postDelegationsDelegationIdAccepter` | — |
| `postDelegationsDelegationIdRevoquer` | — |
| `patchNotificationsNotifIdLue` | — |
| `postNotificationsToutMarquerLu` | — |
| `postNotificationsSupprimerLues` | — |
| `postNotificationsSupprimerSelection` | — |
| `deleteNotificationsNotifId` | — |
| `postAdminComptesUserIdTraiter` | `OtherUserContent` |
| `postAdminDemandesProfilDemandeIdTraiter` | `OtherUserContent` |
| `postAdminCommandesAccesCmdIdTraiter` | `OtherUserContent` |
| `postAdminUtilisateursUserIdAjouterRole` | `OtherDataTypes` |
| `postAdminUtilisateursUserIdRetirerRole` | `OtherDataTypes` |
| `patchAdminUtilisateursUserId` | `OtherDataTypes` |
| `postAdminUtilisateursUserIdAccueilArrivant` | `OtherDataTypes` |
| `postAdminUtilisateursUserIdAutoMatch` | — |
| `patchAdminUtilisateursUserIdBanCommunaute` | `OtherDataTypes` |
| `deleteAdminUtilisateursUserId` | — |
| `putAdminAnnuaireCs` | `Name` `OtherDataTypes` |
| `putAdminAnnuaireSyndic` | `Name` `EmailAddress` `PhoneNumber` `OtherDataTypes` |

## 7. Aucun SDK tiers : les modules et les paquets

Tout ce que le code de l'app importe. Un module absent de cette table fait échouer le
contrôle.

<!-- table:modules -->
| Module | Éditeur | Ce qu'il fait ici |
|---|---|---|
| `Foundation` | Apple (iOS) | types de base, réseau, réglages |
| `SwiftUI` | Apple (iOS) | l'interface |
| `UIKit` | Apple (iOS) | presse-papiers, ponts vers SwiftUI |
| `Observation` | Apple (iOS) | état observable |
| `CoreGraphics` | Apple (iOS) | géométrie |
| `Charts` | Apple (iOS) | graphiques, dessinés sur l'appareil |
| `Security` | Apple (iOS) | le Trousseau |
| `LocalAuthentication` | Apple (iOS) | Face ID, vérifié par iOS |
| `AuthenticationServices` | Apple (iOS) | la passkey présentée à la connexion (#725) : iOS la garde et la signe, l'app ne voit ni la clé ni le visage ; hors des domaines de l'app (#804), la page de connexion de la résidence dans le navigateur du système, en session éphémère : l'app n'en reçoit qu'un code de 60 secondes, par une adresse de `coprofirst.fr` qu'iOS lui livre sans la charger |
| `Network` | Apple (iOS) | savoir si l'appareil est en ligne |
| `CryptoKit` | Apple (iOS) | nommer le dossier d'une lecture gardée par l'empreinte de son hôte, sur l'appareil ; condenser le secret d'une demande de connexion (#804), gardé en mémoire |
| `UserNotifications` | Apple (iOS) | autorisation et réception des notifications |
| `WatchKit` | Apple (watchOS) | le rafraîchissement d'arrière-plan de l'app montre |
| `WidgetKit` | Apple (watchOS) | le widget de la montre (pile et cadran), et sa relecture |
| `WatchConnectivity` | Apple (iOS, watchOS) | la liaison iPhone ↔ Apple Watch : la résidence et son jeton de montre, d'un appareil de la personne à l'autre (#226) |
| `VisionKit` | Apple (iOS) | lecture du QR code, sur l'appareil |
| `CoreImage` | Apple (tvOS) | le QR code d'un élément du Fil à l'écran de hall, dessiné sur l'appareil — rien n'est envoyé (#429) |
| `QuickLook` | Apple (iOS) | aperçu d'un document téléchargé |
| `ImageIO` | Apple (iOS) | une photo décodée à la taille voulue, sur l'appareil : à l'affichage (#619), et la photo de profil réduite avant son envoi (#893) |
| `PhotosUI` | Apple (iOS) | le sélecteur de photos du système (#893) : l'app ne reçoit que l'image choisie, sans autorisation |
| `OSLog` | Apple (iOS) | le journal de l'appareil : le chemin du champ d'une réponse illisible, jamais une valeur — rien n'est envoyé (#726) |
| `SafariServices` | Apple (iOS) | ouvrir une page du site dans Safari intégré |
| `EventKit` | Apple (iOS) | l'évènement d'une affaire datée, préparé pour la feuille du système (#435) : aucune autorisation, l'app ne lit ni n'écrit aucun calendrier |
| `EventKitUI` | Apple (iOS) | la feuille « Nouvel évènement » d'iOS, affichée hors de l'app : la personne y choisit d'ajouter le rendez-vous (#435) |
| `ClientAPI` | ce dépôt | le client généré depuis le contrat |
| `OpenAPIRuntime` | Apple (paquet libre) | types du client généré |
| `OpenAPIURLSession` | Apple (paquet libre) | transport HTTP par `URLSession` |
| `HTTPTypes` | Apple (paquet libre) | requêtes et réponses HTTP |

Chaque paquet de `Paquets/ClientAPI/Package.resolved`, à la **révision** où ses sources
ont été relues. Aucun paquet embarqué n'appelle d'API à raison requise, ne porte de
symbole de traçage ni ne livre son propre manifeste. Une montée de version change la
révision : le contrôle échoue jusqu'à la relecture (au poste, après `swift build` dans
`Paquets/ClientAPI`, il relit les sources lui-même).

<!-- table:paquets -->
| Paquet | Révision examinée | Rôle | Sources examinées | Constat |
|---|---|---|---|---|
| `swift-openapi-runtime` | `b9ebb3f06f1dac717156a04f0919ad444cbcf8f5` | embarqué | `Sources/OpenAPIRuntime` | aucune API à raison requise |
| `swift-openapi-urlsession` | `c97e0f0187d95542b4a254f5bb4dc67f43bf73c9` | embarqué | `Sources/OpenAPIURLSession` | aucune API à raison requise |
| `swift-http-types` | `bff4b6903cdc99dda49649dd52f46c11cfd3ed50` | embarqué | `Sources/HTTPTypes` | aucune API à raison requise |
| `swift-collections` | `f96b909e1a9e469620bc5037c1e24e00153f376f` | embarqué | `Sources/DequeModule` `Sources/InternalCollectionsUtilities` `Sources/SpanPreview` | aucune ; seuls `DequeModule` et ses deux modules internes sont liés (transport) — lu dans les produits du build, 11/11/2026 |
| `swift-openapi-generator` | `fbf4512ebc69ccbca33aa3c5fa4393887e687b76` | outil | — | greffon de build ; le client qu'il génère est relu quand il est construit |
| `openapikit` | `5b72eb9a6b23b1fec439d9a0bf38f115400421f9` | outil | — | dépendance du générateur |
| `yams` | `a27b21e0c81c5bf42049b897a62aaf387e80f279` | outil | — | dépendance du générateur |
| `swift-argument-parser` | `6a52f3251125d74daf04fcbd5e6f08a75d074382` | outil | — | dépendance du générateur |
| `swift-algorithms` | `87e50f483c54e6efd60e885f7f5aa946cee68023` | outil | — | dépendance du générateur |
| `swift-numerics` | `0c0290ff6b24942dadb83a929ffaaa1481df04a2` | outil | — | dépendance du générateur |

**API à raison requise** : une seule catégorie, `NSPrivacyAccessedAPICategoryUserDefaults`,
raison `CA92.1` (des réglages lus et écrits par l'app seule, §3). Les quatre autres
catégories (horodatage de fichier, temps de démarrage, espace disque, claviers actifs) ne
sont appelées nulle part.

## 8. Ce qui n'est pas mesuré

Le contrôle le redit à chaque passage (INCONNU, jamais conforme) :

- quelles résidences ont activé `remontee_bugs` ;
- ce que chaque installation garde et journalise : c'est son code et sa politique ;
- ce que le relais garde (spec : rien, son journal ne porte aucun jeton) ;
- ce que la page de confidentialité du site affiche : son dépôt a son contrôle
  (`scripts/verifier-app-ios.py` de `coprofirst-site`) ;
- ce qui est saisi dans App Store Connect ;
- un champ neuf dans un envoi **déjà classé** : la table classe l'envoi, pas ses champs ;
- ce que les cadres d'Apple transmettent d'eux-mêmes.

Au poste, après une archive : Xcode › Organizer › clic droit sur l'archive › *Generate
Privacy Report* donne le rapport qu'Apple tirera du manifeste — à comparer au §5.

## 9. À saisir dans App Store Connect (Philippe)

Rien de ce qui suit n'envoie l'app en revue ; rien n'est soumis sans le « oui » de
Philippe (SKILL.md). Les libellés sont ceux de l'interface en anglais ; ils peuvent avoir
changé.

| Où | Quoi |
|---|---|
| App Store Connect › Apps › CoproFirst › *App Privacy* › *Privacy Policy* › *Edit* | *Privacy Policy URL* : `https://coprofirst.fr/confidentialite.html` — laisser *User Privacy Choices URL* vide |
| même page › *Get Started* | « Do you or your third-party partners collect data from this app? » → **Yes, we collect data from this app** |
| l'écran des types de données | cocher les dix cases de la colonne « Case d'App Store Connect » du §5, aucune autre |
| chaque type, l'un après l'autre | usage : **App Functionality** seule — **Analytics** seule pour *Product Interaction* ; *linked to the user's identity* : **Yes** ; *used for tracking* : **No** |
| même page › *Publish* | publier les réponses ; relire l'étiquette affichée : « Data Linked to You », aucune ligne « Data Used to Track You » |
| la version › *App Information* / fiche › *Description* | remplacer la description entière par le bloc « Description » ci-dessous |
| la version › *App Review Information* › *Notes* | coller le bloc « Texte à coller » de [`notes-revue.md`](notes-revue.md) |
| chaque page, langue **anglaise** (depuis la 1.4, #540) | la fiche en anglais, bloc par bloc : [`fiche-anglaise.md`](fiche-anglaise.md) |
| *Confidentialité de l'app* › *Politique de confidentialité* › *Politique de confidentialité Apple TV* | coller le bloc « Politique de confidentialité Apple TV » de [`confidentialite-apple-tv.md`](confidentialite-apple-tv.md) (exigé pour soumettre une page tvOS, constaté le 30/11/2026, #320) |

L'adresse de la politique est celle que l'app affiche déjà :
`CoproFirst/Entree/Contenu/Genere/ContenuEmbarque.swift` › `https://coprofirst.fr/confidentialite.html`.

**Description (*App Information* › *Description*), texte entier à coller :**

La description publiée ne vit pas dans App Store Connect seul : elle est versionnée ici, et
`scripts/verifier-confidentialite.py` refuse qu'elle nie un type de donnée du manifeste
(#238 — la 1.0 disait « aucune mesure d'audience », faux dès l'envoi des écrans vus,
#199). Une phrase changée dans App Store Connect se change d'abord ici. Celle de la 1.0
(relue le 16/11/2026) est dans l'historique de ce fichier, celle de la 1.1, en ligne, à
l'étiquette `v1.1.0`. Le texte ci-dessous est celui de la version suivante, corrigé le
23/11/2026 (#343), à coller à sa soumission (#205), pas avant : les dossiers montrent
leurs photos et leurs documents sans les joindre (« s'ajoutent depuis le site »,
`NouvelleAffaireView.swift`) ; depuis le 25/12/2026 (#318, #809), le relais des
notifications est allumé (`RelaisPush.courant`) : la dernière phrase dit ce qui s'affiche
hors de l'app, et ce qu'Apple reçoit. Le 25/12/2026 (#813), la promesse que rien n'est gardé
par l'éditeur devient l'exception des dossiers « Bug », dans les mots de la fiche Play
(coprofirst-android#704). La puce
« Dossiers » (« Affaires » jusqu'au plancher v3.155.0, #667) est celle de la fiche Play
(coprofirst-android#318), à l'identique : la fiche Play la reprend aussi.

**À accepter par Philippe** : la phrase sur les statistiques de visite a changé avec « Non, anonyme » (#871) ; rien n'est saisi dans App Store Connect.

<!-- description -->
```text
CoproFirst est l'application de votre résidence. Elle se connecte au site de votre copropriété, installé par elle ou hébergé pour elle, et montre à chacun ce qui le concerne, et rien de plus.

• Fil d'activité : ce qui se passe dans votre résidence, en un coup d'œil.
• Dossiers : signalez une panne et suivez-la jusqu'à sa résolution ; consultez ses photos et ses documents.
• Résidence : le carnet d'entretien, le règlement, les informations utiles.
• Accès : vos lots, badges et télécommandes.
• Communauté : annonces entre voisins, idées, sondages.
• Annuaire, prestataires, FAQ et notifications, si votre résidence les active.
• Conseil syndical : les outils de suivi et de validation réservés à ses membres.

En français ou en anglais : l'application suit la langue de votre appareil, et vous la changez dans votre profil. Ce que publient votre résidence et vos voisins reste dans la langue où ils l'ont écrit.

Pour entrer : saisissez l'adresse de votre résidence, scannez le QR code de votre fiche d'arrivée, ou essayez la démonstration. Face ID peut protéger votre session.

CoproFirst est un logiciel libre (AGPL-3.0), sans compte chez l'éditeur : vos données sont gardées par votre résidence.

Confidentialité. CoproFirst se connecte au site de votre résidence, dont vous saisissez l'adresse ou scannez le QR code. Ce que vous lisez et écrivez est gardé par votre résidence. Une exception, coupée par défaut : si votre résidence l'active, un dossier « Bug » et vos réponses sont aussi transmis à l'éditeur, sans votre nom, pour corriger le défaut. Aucune publicité, aucun traceur. Comme sur son site, votre résidence compte les pages consultées pour ses statistiques de fréquentation ; elles ne sont rattachées à votre compte qu'avec votre accord, et « Non, anonyme » les compte sans votre nom. Les notifications se lisent dans l'application, sous la cloche. Si vous l'acceptez, une actualité que votre résidence marque urgente s'affiche aussi sur l'écran de votre appareil, avec le début de son texte, que l'appareil lit auprès de votre résidence : Apple n'en reçoit qu'une phrase générale.
```
<!-- /description -->

**Apple TV (*App tvOS* › la version)** — sa page a ses propres textes (texte promotionnel,
description, politique de confidentialité) : [`confidentialite-apple-tv.md`](confidentialite-apple-tv.md).

**Note pour la revue (*App Review Information*)** : le texte entier, en anglais, est
[`notes-revue.md`](notes-revue.md) — un seul texte, relu contre le code de la version soumise.
