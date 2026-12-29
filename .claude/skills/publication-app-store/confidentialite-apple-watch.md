<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Confidentialité : l'Apple Watch

Annexe de [`confidentialite.md`](confidentialite.md), lue avec elle par
`scripts/verifier-confidentialite.py` comme un seul texte (#611) : mêmes règles — les preuves
(un chemin, le signe ›, un extrait, entre accents graves) sont comparées au code, et une
description du magasin ne nie aucun type de donnée du manifeste.

**L'Apple Watch** (#226) — elle a son propre manifeste, `CoproFirstWatch/PrivacyInfo.xcprivacy`
(*User ID* et *Product Interaction*, aucune API à raison requise), tenu au code par
`scripts/confidentialite_cibles.py` ; la fiche reste celle de l'app :

- à l'ouverture d'une résidence, si une montre jumelée porte l'app, l'iPhone demande à la
  résidence un **jeton de montre** (coprofirst#2771 : il ne lit que la cloche, 30 jours,
  révocable) et le passe à la montre par WatchConnectivity — d'un appareil de la personne à
  l'autre, par Apple, sans serveur de l'éditeur :
  `CoproFirst/Fonctions/Notifications/Montre/ServiceMontres.swift` › `postMontres(body: .json(.init(plateforme: .watchos)))`,
  `CoproFirst/Fonctions/Notifications/Montre/CanalMontre.swift` › `session.transferUserInfo(message.donnees)` ;
- l'iPhone ne garde que l'identifiant de la montre ; le jeton ne s'écrit dans aucune trace :
  `CoproFirst/Fonctions/Notifications/Montre/ServiceMontres.swift` › `let jeton: JetonMasque` ;
- la montre n'envoie rien d'autre que ce jeton, à la seule adresse de sa résidence, pour lire
  la cloche ; elle ne marque rien comme lu ;
- la montre compte ses pages vues (la cloche, `/notifications`, classe « Apple Watch », #456)
  SEULEMENT si l'iPhone le lui permet à la liaison : la résidence dit son contrat (le
  plancher, 3.0.0 depuis #464 ; la collecte par jeton existe depuis 2.19.0), où le serveur
  rattache le lot au compte et y applique le refus (coprofirst#3195), et l'iPhone ne connaît
  aucun refus du compte — défaut fermé, une liaison d'avant ne le permet pas :
  `CoproFirst/Session/Audience/MesureAudience+Residence.swift` › `sert(.plancher) && profil?.mesureCoupee != true`,
  `CoproFirstWatch/Audience/MesureDeLaMontre.swift` › `var mesurable: Bool { mesure }` ;
- à la déconnexion, la montre se retire du serveur et s'efface ; une liaison pas encore remise
  est annulée :
  `CoproFirst/Fonctions/Notifications/Montre/LiaisonsMontre.swift` › `try? await service.retirerMontre(id, dans: installation)`,
  `CoproFirst/Fonctions/Notifications/Montre/CanalMontre.swift` › `for transfert in session.outstandingUserInfoTransfers { transfert.cancel() }`.
