<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Notes de revue pour Apple (App Store Connect › App Review Information)

Texte à coller par Philippe dans App Store Connect, à chaque soumission, **après
relecture** : chaque ligne se vérifie contre le code de la version soumise. Il est en
anglais parce que l'équipe de revue d'Apple lit l'anglais ; le reste du dossier est en
français. Depuis la 1.4 (#540), l'app a son anglais : les libellés cités sont ceux du
catalogue (`Localizable.xcstrings`), que `scripts/fiche_magasin.py` y retrouve un par un.

Ce fichier ne contient **aucun mot de passe** : celui de la démo est publié sur
<https://coprofirst.fr/demo.html> (`ContenuVitrine.pageIdentifiantsDemo`, `/en/demo.html` dans l'interface anglaise, #592), et Philippe le
recopie dans les champs « Sign-In Information » d'App Store Connect, pas ici.

## Ce que chaque ligne affirme, et où le vérifier

| Affirmation | Preuve dans le dépôt |
|---|---|
| La démo se joint depuis l'accueil, sans compte personnel | `Entree/Demo/DemoView.swift` : un personnage ouvre la connexion pré-remplie sur `demo.coprofirst.fr` |
| La caméra ne lit que le QR code de la fiche d'arrivée | `NSCameraUsageDescription` de `project.yml`, `Entree/Decouverte/ScannerQRView.swift` |
| La passkey (nouvelle en 1.5) ne s'offre que si la résidence la sert : dans l'app sur un domaine de ses droits (#725), par la page de connexion du site dans le navigateur du système ailleurs (#804) ; jamais sur la démo. La voie du navigateur n'est **pas essayée sur un iPhone** et ne s'annonce pas dans les nouveautés ; elle se dit ici (règle 2.3.1(a) d'Apple ; Philippe, 26/12/2026) | `VoiePasskey.swift` › `PasskeysDeLApp.voie` |
| Face ID ne sert qu'à rouvrir la session | `NSFaceIDUsageDescription`, `Session/Biometrie.swift` |
| Une notification poussée n'arrive que pour une actualité marquée urgente, l'autorisation demandée après un geste (relais allumé le 25/12/2026, #318) ; le relais de l'éditeur ne voit que le jeton d'appareil et un identifiant opaque, Apple une phrase fixe et cet identifiant ; l'appareil lit le reste sur la résidence (#809) | `Fonctions/Notifications/Push/RelaisPush.swift` › `static let courant = RelaisPush(allume: true, depuis: .plancher)` ; `OffrePush.swift` ; `Avertissement/BanniereDetaillee.swift`, par l'extension `CoproFirstAvertissement` |
| Le niveau *time-sensitive* ne sert qu'aux actualités urgentes : la résidence le pose, l'app n'en ajoute jamais | `project.yml` (droits) ; `BanniereDetailleeTests` ; `confidentialite.md` §4 |
| Contenu d'utilisateurs : signalement au conseil syndical — un dossier, une suite, une annonce, une idée, une réponse, un commentaire | `Commun/Composants/SignalementAuConseil.swift` ; affaire et suites (#286) : `BandeauAffaire.swift`, `GestesHistorique.swift` |
| Réponse de l'assistant (IA) : signalable depuis l'avis | `Fonctions/Residence/QuestionReglementView.swift` (#286, décision du 17/11/2026 « 2a ») |
| Blocage d'un auteur : « Masquer ce que publie… », pour soi seul, défait dans le Profil | `Commun/Composants/MasquageAuteur.swift`, `Fonctions/Profil/PersonnesMasquees.swift` (#286, décision du 17/11/2026, qui remplace l'arbitrage du 12/11 de #167) ; au plancher depuis v3.121.2 (#313) : toute résidence qui s'ouvre les sert |
| Suppression du compte : immédiate depuis le Profil (#875, contrat 4.39.0) ; sur une résidence plus ancienne, une demande traitée par son administration | `Fonctions/Profil/SuppressionCompte/` (#166) ; route `/auth/demande-suppression` du contrat 1.27.0 ; la démo accepte le geste sans jamais effacer son compte — **lu dans le code serveur v3.89.0 et v4.67.0, pas rejoué sur la démo : à jouer avant de soumettre** |
| Ni suivi, ni publicité, ni achat intégré | `PrivacyInfo.xcprivacy` (`NSPrivacyTracking` faux), `scripts/verifier-confidentialite.py` |
| Les écrans vus, comptés par la résidence, refusables au Profil (depuis la 1.1) | #199 ; `ProfilView.swift` (« Refuser la collecte de statistiques de navigation ») ; `ProductInteraction` du manifeste |
| Sur iPad, Profil et À propos sont dans la barre latérale, pas sous « Plus » | `BarreLateraleUITests` (#221) |
| L'app est en français et en anglais (depuis la 1.4) : la langue de l'appareil par défaut, changée dans Profil › Langue, appliquée aussitôt | `Commun/Texte/Langue.swift`, `Fonctions/Profil/SectionLangue.swift` (#540, #546) ; `CFBundleLocalizations` de `project.yml` |
| Code source ouvert, lien dans l'app | Plus › À propos › « Code source de l'app » (AGPL §13) |
| Apple Watch (depuis la 1.2) : la cloche de la dernière résidence ouverte, en lecture seule ; un jeton de montre (cloche seule, 30 jours, révocable) remis par l'iPhone, retiré à la déconnexion | `CoproFirst/Fonctions/Notifications/Montre/` (`LiaisonMontre.active`, allumée le 26/11/2026) ; `CoproFirstWatch/` ; route `/montres` (coprofirst#2771) |
| Apple TV (première publication tvOS, #320, #443) : la TV d'un compte, appairée par un code de huit lettres (dix minutes) saisi depuis le Profil de l'iPhone (« Mes TV » › « Appairer une TV »), par tout profil ; lecture seule des alertes, du Fil et de la Communauté du compte ; ses pages vues comptées par la résidence, à partir du contrat 2.19.0, le refus du compte appliqué par le serveur (#456) | `CoproFirstTV/` ; `CoproFirstTV/Audience/MesureDeLaTV.swift` ; `CoproFirst/Fonctions/Profil/Televisions/TextesTelevisions.swift` — la démo sert le contrat du plancher (2.19.0 depuis #473), qui porte la TV du compte : une démo qui ne dirait pas son contrat n'offrirait aucun appairage, et la revue ne pourrait pas appairer la TV |

## Texte à coller : iPhone, iPad et Apple Watch

Chaque plateforme a sa page dans App Store Connect, et son champ « Remarques » plafonne
à **4000 octets** (refus constaté le 29/11/2026 : le texte commun en comptait 5038).
D'où deux textes, chacun sous le plafond : `scripts/fiche_magasin.py` le mesure.

```text
CoproFirst is the companion app of CoproFirst, an open-source platform that a
co-owned building (French "copropriété") installs on its own server. There is no
central directory: the app opens by the residence's address, the QR code of the
arrival sheet, or the built-in demo.

LANGUAGE
The app is in French and English. It follows the device's language unless the account
chose one: if a demo persona shows French, Plus > Profil > Langue > English (More >
Profile > Language) switches it at once. Labels below are the English ones. Residents'
posts stay as written (French in the demo).

HOW TO REVIEW
1. On the welcome screen, tap the demo entry and pick any persona.
2. The sign-in screen opens on the demo residence (demo.coprofirst.fr) with the
   persona's e-mail pre-filled. Enter the password given in the Sign-In Information
   section (also published at https://coprofirst.fr/demo.html).
3. The demo holds fictitious data only.

ACCOUNTS
"Sign in with a passkey" (new) shows if the residence offers it: in the app or, outside
the app's domains, on its sign-in page in the system browser. Not in the demo.
Accounts are opened by each residence's administrators, who check that the person
lives there; the app only links to the residence's web sign-up form.
Account deletion: More > Profile (on iPad: Profile in the sidebar) > "Delete my
account" (below "Your rights (GDPR)"). The user reads what will be erased, confirms
with their password and may give a reason; the request goes to the residence's
administrators, who process it within the delay shown on screen (30 days at most).
It can be withdrawn until then. Demo accounts accept the request but are never
erased: the whole flow can be tried.

USER-GENERATED CONTENT
Residents can post cases, community ads, comments and replies, visible only to their
own residence (a closed community of verified residents). Any
content can be reported to the co-owners' council (French "conseil
syndical") from the content itself, with a mandatory reason; the council moderates
it. This covers cases and their follow-ups, ads, ideas, replies and comments.
Blocking: on an ad, a reply or a follow-up, "Hide what … posts" hides everything
that resident posts, for the user only; the other resident is not notified and
nothing is deleted. The list, with "Stop hiding", is in More > Profile > "Hidden
people".

AI-GENERATED CONTENT
Residence > Rules lets a resident ask a question about the co-ownership rules; the
answer is written by an AI model, labelled as an indicative opinion, with the model
named. Below it, "Report an issue with the assistant's answer" (mandatory reason) goes
to the council.

PERMISSIONS
- Camera: only to scan the arrival sheet's QR code.
- Face ID: only to reopen the session without retyping the password.
- Notifications: asked only after a tap under the bell; sent only for news flagged
  urgent (time-sensitive). The developer's relay gets the device token and a random
  ID; Apple, a fixed sentence. The device reads the notice from the residence.

PRIVACY
No tracking, no advertising, no third-party analytics, no in-app purchase. Data is
sent only to the residence the user chose. If the residence opted in, its server
passes "Bug" cases and the author's replies to the developer, without their name
(declared as Customer Support). Like its website,
the residence counts the screens viewed (declared as Product Interaction, Analytics);
the user can opt out in Profile > "Your rights (GDPR)" > "Refuse the collection of
browsing statistics".

APPLE WATCH
Read-only: it shows the notices (the bell) of the last residence opened on the
paired iPhone. To try it, sign in to the demo on the
iPhone: it gives the watch a token that only reads the notices (30 days, revocable);
the watch lists them, unread first. Signing out on the iPhone revokes it.

SOURCE CODE
Free software (AGPL-3.0 with an additional permission for App Store
distribution). Its source is linked from More > About (on iPad: About in the sidebar).
```

## Texte à coller : Apple TV

La page tvOS (#320, #443). Le réviseur appaire la TV avec n'importe quel personnage de
la démo : celle-ci sert le contrat du plancher (3.0.0 depuis #464), qui porte la TV du compte.

```text
CoproFirst is the companion app of CoproFirst, an open-source platform that a
co-owned building (French "copropriété") installs on its own server. There is no
central directory of residences: the Apple TV app opens a residence by its address,
or the built-in demo. The app is in French and English and follows the device's
language; the labels below are the English ones.

WHAT THE APPLE TV APP DOES
It is the TV of a resident's account: once paired from the iPhone app, it shows,
read-only, what that account sees in the residence — its unread notifications, the
residence feed and the community (poll, idea, small ad). Nothing can be posted or
changed from the TV, and no account can be created on it.

HOW TO REVIEW
1. On the Apple TV, choose "Try the demo" (or type a residence's address, then
   "Continue"): the TV shows an eight-letter pairing code, valid ten minutes.
2. On an iPhone, open CoproFirst and sign in to the demo with any persona (the
   password is in the Sign-In Information section, and published at
   https://coprofirst.fr/demo.html), then More > Profile > "My TVs" > "Pair a TV";
   type the code and a name (e.g. "Living room").
3. The TV then shows the account's notices, feed and community as tiles. Swipe on
   the remote to move the focus; a click opens a tile in full, text then photos. Swipe
   up for the bar: Home, Alerts, Feed, Community, Settings. "Remove" in "My TVs" unpairs
   it; on the TV, Settings > "Unpair". Signing out on the iPhone does not unpair the TV.
The demo residence contains fictitious data only.

USER-GENERATED CONTENT
The TV shows what residents of the same residence post (a closed community of verified
residents). From the iPhone app or the website, any of it can be reported to the
residence's co-owners' council (French "conseil syndical"), which moderates it, and
any author can be hidden ("Hide what … posts"). Each tile carries a QR code that opens the
item there.

PRIVACY
No tracking, no advertising, no third-party analytics, no in-app purchase, no push
notification. The TV keeps only the residence's address and its pairing token, in the
Keychain; it talks only to the residence the user chose and sends nothing to the
developer. Like the iPhone app, it lets the residence count the screens viewed for its
own visit statistics (declared as Usage Data > Product Interaction, Analytics), linked to
the paired account; the residence's server applies the account's opt-out, set on the
iPhone in Profile > "Your rights (GDPR)" > "Refuse the collection of browsing
statistics".

SOURCE CODE
The app is free software (AGPL-3.0 with an additional permission for App Store
distribution). The TV's "About" (on the pairing screen, or in Settings) shows the source code address, its licence and the third-party
components.
```
