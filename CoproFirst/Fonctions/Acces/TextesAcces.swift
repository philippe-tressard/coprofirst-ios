// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les textes de « Mes lots & accès », écrits une fois — ceux du site
/// (`routes/(app)/mon-lot/`, `components/OngletAcces.svelte`, `LotsLocataire`,
/// `LotsBailleur`, `CaracteristiquesLot`, `OngletGestionLocative`, `InventaireBail`).
/// Résolus dans la langue appliquée à chaque lecture (#540).
enum TextesAcces {
    // Mes lots
    static var aucunLot: String { Langue.texte("Aucun lot associé") }
    static var aucunLotDetail: String { Langue.texte("Votre compte n'est pas encore lié à un lot.") }
    static var aucunLotAide: String {
        Langue.texte("""
            Si votre compte vient d'être validé, la liaison se fait automatiquement. \
            Si aucun lot n'apparaît, contactez le gestionnaire du site ou faites une nouvelle demande.
            """)
    }
    static var erreurLots: String { Langue.texte("Impossible d’afficher vos lots") }
    static var lotAffiche: String { Langue.texte("Lot affiché") }
    static var lotLoue: String { Langue.texte("🏠 Lot loué") }
    static var lotsLoues: String { Langue.texte("🏠 Lots loués") }
    static var lotsEnPropriete: String { Langue.texte("🏢 Lots en propriété") }
    static var lotsPossedes: String { Langue.texte("🏢 Lots possédés") }
    static var locataires: String { Langue.texte("👥 Locataires") }
    static var lotsVacants: String { Langue.texte("🔓 Lots vacants") }
    static var lotsVacantsAide: String {
        Langue.texte("""
            Ces lots n'ont pas de bail actif. Créez un bail depuis la fiche du lot ou l'onglet \
            Gestion locative.
            """)
    }
    static var occupe: String { Langue.texte("Occupé") }
    static var vacant: String { Langue.texte("Vacant") }
    static var aucunBailActif: String { Langue.texte("Aucun bail actif") }
    static var aucunBailActifAide: String {
        Langue.texte("Votre propriétaire doit vous rattacher depuis la section Gestion locative de son espace.")
    }
    static var questionsLocationSurLeSite: String {
        Langue.texte("Les questions sur votre location se répondent sur le site de la résidence.")
    }
    // Ses baux, par propriétaire (`LotsLocataire`, contrat 4.5.0, #767)
    static var votreProprietaire: String { Langue.texte("Votre propriétaire") }
    static var proprietaireSansCompte: String { Langue.texte("Propriétaire sans compte") }
    static var bailIllisible: String { Langue.texte("Impossible de charger votre bail") }
    static var bauxIllisibles: String { Langue.texte("Erreur de chargement des baux") }
    static var aucunBadgeConfie: String {
        Langue.texte("Aucun Vigik ni télécommande ne vous a été confié pour ce lot.")
    }
    static var charges: String { Langue.texte("Mes charges selon le règlement") }
    /// L'app ne porte pas ce tableau : il est calculé dans le front du site
    /// (`charges-lots.ts`), et le coprofirst#2507 demande à l'API de le servir.
    static var chargesSurLeSite: String {
        Langue.texte("""
            Le tableau de vos charges, clé par clé, se consulte sur le site de la résidence : \
            l'app ne recalcule pas ce que le règlement répartit.
            """)
    }

    // Badges et télécommandes
    static var nouvelAcces: String { Langue.texte("Nouvel accès") }
    static var declarerUnAcces: String { Langue.texte("Déclarer un accès") }
    static var badgesVigik: String { Langue.texte("Badges d'accès (Vigik)") }
    static var telecommandes: String { Langue.texte("Télécommandes de parking") }
    static var aucunBadge: String { Langue.texte("Aucun badge enregistré.") }
    static var aucuneTelecommande: String { Langue.texte("Aucune télécommande enregistrée.") }
    static var signalerPerdu: String { Langue.texte("Signaler perdu") }
    /// Sur un badge remis, à qui n'est pas ce locataire (`MesAcces.svelte`, coprofirst#3849).
    static var chezLeLocataire: String { Langue.texte("Chez le locataire") }
    static var ficheIndisponible: String { Langue.texte("Votre fiche n’est pas disponible ici.") }
    /// Le libellé de la note que le conseil écrit pour l'occupant (`note_occupant`).
    static var noteDuConseil: String { Langue.texte("Note du conseil syndical :") }
    /// « Modifié le 17/12/2026 » : la dernière modification, sans son auteur.
    static func modifieLe(_ date: String) -> String { Langue.texte("Modifié le \(date)") }
    static var signalerPerduQuestion: String { Langue.texte("Signaler cet accès comme perdu ?") }
    static var signalementEnregistre: String { Langue.texte("Signalement enregistré") }
    static var accesConfies: String { Langue.texte("🏠 Accès confiés par votre bailleur") }
    static var accesConfiesIntro: String {
        Langue.texte("Ces accès vous ont été confiés par votre propriétaire pour la durée de votre bail.")
    }
    static var aucunAccesConfie: String {
        Langue.texte("Aucun accès ne vous a encore été confié par votre propriétaire.")
    }
    static var vueParLocataire: String { Langue.texte("👥 Vue par locataire") }
    static var vueParLocataireIntro: String {
        Langue.texte("Résumé des accès (Vigik / télécommandes) confiés à vos locataires.")
    }
    static var aucunBailActifPoint: String { Langue.texte("Aucun bail actif.") }
    static var aucunAccesConfieBadge: String { Langue.texte("Aucun accès confié") }
    static var toutRecuperer: String { Langue.texte("↩ Tout récupérer") }
    static var toutRecupererQuestion: String { Langue.texte("Récupérer tous les accès confiés à ce locataire ?") }
    static var accesRecuperes: String { Langue.texte("Accès récupérés") }
    static var aucunARecuperer: String { Langue.texte("Aucun accès à récupérer pour ce bail") }
    /// L'avis suit la réponse : « Accès récupérés » ne se dit pas quand rien n'est revenu (coprofirst#3962).
    static func recuperes(_ n: Int, reussite: String = accesRecuperes) -> PhraseAvis {
        n > 0 ? PhraseAvis(texte: reussite) : PhraseAvis(texte: aucunARecuperer, ton: .warning)
    }
    /// Une clé par nombre : l'anglais a son pluriel, le français reste le même.
    static func accesConfiesCompte(_ n: Int) -> String {
        n > 1 ? Langue.texte("\(String(n)) accès confiés") : Langue.texte("\(String(n)) accès confié")
    }

    // Formulaires
    static var nouvelleDemande: String { Langue.texte("Nouvelle demande d'accès") }
    static var typeDAcces: String { Langue.texte("Type d'accès") }
    static var lotConcerne: String { Langue.texte("Lot concerné") }
    static var selectionner: String { Langue.texte("— Sélectionner —") }
    static var quantite: String { Langue.texte("Quantité") }
    static var motif: String { Langue.texte("Motif") }
    static var motifIndication: String { Langue.texte("Raison de la demande…") }
    static var choisirUnLot: String { Langue.texte("Sélectionnez un lot") }
    static var demandeEnvoyee: String { Langue.texte("Demande envoyée au conseil syndical") }
    static var declarerExistant: String { Langue.texte("Déclarer un accès existant") }
    static var codeReference: String { Langue.texte("Code / référence") }
    static var codeIndication: String { Langue.texte("Ex : 1234567890") }
    static var codeAide: String {
        Langue.texte("Si ce code figure dans nos imports, l'entrée sera automatiquement liée à votre compte.")
    }
    static var saisirUnCode: String { Langue.texte("Saisissez un code") }
    static var accesEnregistre: String { Langue.texte("Accès enregistré") }
    static var accesEnregistreImport: String { Langue.texte("Accès enregistré (import mis à jour)") }
    static var annuler: String { Langue.texte("Annuler") }
    static func lot(_ numero: String) -> String { Langue.texte("Lot \(numero)") }

    // Gestion locative
    static func bauxActifs(_ n: Int) -> String { Langue.texte("Baux actifs (\(String(n)))") }
    static func archives(_ n: Int) -> String { Langue.texte("📁 Archives (\(String(n)))") }
    static var aucunBailTermine: String { Langue.texte("Aucun bail terminé.") }
    static var entree: String { Langue.texte("Entrée :") }
    /// La date d'entrée que personne ne connaît (`entreeDuBail` du site, #756).
    static var nonRenseignee: String { Langue.texte("non renseignée") }
    static var sortiePrevue: String { Langue.texte("Sortie prévue :") }
    static var sortieReelle: String { Langue.texte("Sortie réelle :") }
    static var sortieEnregistree: String { Langue.texte("Sortie enregistrée :") }
    static func jourInclus(_ jour: String) -> String { Langue.texte("\(jour) inclus") }
    static var annulerSortie: String { Langue.texte("Annuler la sortie") }
    static var sortieAnnulee: String { Langue.texte("Sortie annulée") }
    static func inventaire(_ n: Int) -> String {
        n == 1 ? Langue.texte("Inventaire (1 objet)") : Langue.texte("Inventaire (\(String(n)) objets)")
    }
    static var aucunObjet: String { Langue.texte("Aucun objet enregistré.") }
    static var gestesLocationSurLeSite: String {
        Langue.texte("""
            Créer ou terminer un bail, corriger un locataire, tenir l'inventaire : \
            ces gestes se font sur le site de la résidence.
            """)
    }
}
