<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Confidentialité : chaque envoi, classé

Annexe de [`confidentialite.md`](confidentialite.md) (§6), lue avec elle par
`scripts/verifier-confidentialite.py` comme un seul texte : chaque appel d'écriture du client
généré y a sa ligne, avec le type de donnée qu'il porte (« — » : un geste sur un objet existant,
sans donnée saisie). Sortie de la fiche le 30/12/2026 (#910), qui touchait 500 lignes.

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
| `postAccesMesCommandesCommandeIdListeVerifiee` | — |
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
| `postAccesAdminTypeCle` | `Name` `EmailAddress` `PhoneNumber` `OtherUserContent` |
| `patchAccesAdminTypeCleObjetId` | `Name` `EmailAddress` `PhoneNumber` `OtherUserContent` |
| `deleteAccesAdminTypeCleObjetId` | — |
| `postMateriel` | `OtherUserContent` |
| `patchMaterielObjetId` | `OtherUserContent` |
| `patchMaterielObjetIdArchivage` | — |
| `deleteMaterielObjetId` | — |
| `postMaterielObjetIdPrendre` | — |
| `postMaterielPretsDetentionIdRendre` | — |
| `postMaterielObjetIdConfier` | `Name` `EmailAddress` `PhoneNumber` `OtherUserContent` |
| `patchMaterielPretsDetentionId` | — |
| `postMaterielObjetIdVu` | — |
| `postMaterielObjetIdPerdre` | — |
| `postMaterielObjetIdRetrouver` | — |
| `postMaterielObjetIdConsommer` | — |
| `postMaterielObjetIdReapprovisionner` | — |
