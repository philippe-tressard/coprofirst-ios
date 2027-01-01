// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Une demande de badge ou de télécommande, de son motif à son suivi (coprofirst#4370, #908) — ce que lit et
/// envoie « Mes lots & accès ». Les routes du conseil
/// (`/acces/demandes`, `/acces/stock`) ont leur service, dans l'Espace CS.
protocol ServiceDemandesDeBadge: Sendable {
    /// GET /acces/commandes/conditions?lot_id= : ce que la demande coûtera, et à qui.
    func conditionsDeDemande(lot: Int, dans installation: Installation) async throws -> ConditionsDemande
    /// GET /acces/mes-commandes : mes demandes, les plus récentes d'abord (l'ordre servi).
    func mesDemandes(_ installation: Installation) async throws -> [DemandeSuivie]
    /// POST /acces/mes-commandes/{id}/liste-verifiee : « Ma liste est à jour ».
    func listeVerifiee(_ demande: Int, dans installation: Installation) async throws
}

/// Pourquoi on demande un badge (`raison` du contrat, « Motif » à l'écran) : les codes du contrat, dans son ordre
/// — le type GÉNÉRÉ, jamais une liste écrite ici. Un code de plus au contrat exige ici son libellé.
typealias RaisonDemande = Components.Schemas.CommandeAccesCreate.RaisonPayload

extension RaisonDemande {
    var libelle: String {
        switch self {
        case .perte: TextesDemandesDeBadge.perte
        case .vol: TextesDemandesDeBadge.vol
        case .supplementaire: TextesDemandesDeBadge.supplementaire
        }
    }

    /// Le libellé d'une raison servie ; une raison que l'app ne connaît pas se dit comme une raison absente
    /// (`raisonLabel` du site).
    static func libelle(servie code: String) -> String {
        RaisonDemande(rawValue: code)?.libelle ?? TextesDemandesDeBadge.nonPrecise
    }
}

/// Ce qu'une demande coûtera, et à qui (`ConditionsCommande`).
struct ConditionsDemande: Hashable, Sendable {
    /// Le prix réglé d'un type d'accès, en centimes ; un type sans prix n'y est pas.
    var prixCentimes: [String: Int]
    var factureAuBailleur: Bool

    init(prixCentimes: [String: Int], factureAuBailleur: Bool) {
        self.prixCentimes = prixCentimes
        self.factureAuBailleur = factureAuBailleur
    }

    init(_ lues: Components.Schemas.ConditionsCommande) {
        prixCentimes = Dictionary(
            lues.prix.compactMap { prix in prix.prixCentimes.map { (prix._type, $0) } },
            uniquingKeysWith: { premier, _ in premier })
        factureAuBailleur = lues.factureAuBailleur
    }

    /// Ce que le syndic facturera, avant l'envoi (`phraseFacturation` du site). Sans prix réglé, rien à annoncer
    /// au propriétaire ; au locataire, si : son bailleur paiera.
    func annonce(type: TypeAcces, quantite: Int) -> AnnonceDeFacturation? {
        let montant = prixCentimes[type.rawValue].map { FormatsDuSite.montant(centimes: $0 * quantite) }
        typealias Textes = TextesDemandesDeBadge
        if factureAuBailleur {
            return AnnonceDeFacturation(
                titre: montant.map(Textes.bailleurFacture) ?? Textes.bailleurFactureSansPrix,
                suite: Textes.bailleurPrevenu)
        }
        return montant.map { AnnonceDeFacturation(titre: Textes.vousFacture($0), suite: nil) }
    }
}

struct AnnonceDeFacturation: Hashable, Sendable {
    let titre: String
    let suite: String?
}

/// Les conditions servies POUR un lot : l'aperçu ne les montre que pour le lot encore choisi.
struct ConditionsDuLot: Hashable, Sendable {
    let lot: Int
    let conditions: ConditionsDemande
}

/// Une de mes demandes (`CommandeSuivie`).
struct DemandeSuivie: Hashable, Sendable, Identifiable {
    let id: Int
    var type: String
    var typeLibelle: String
    var quantite: Int
    var lot: String
    /// Le commentaire du demandeur (`motif` du contrat), lu par lui et par le conseil.
    var commentaire: String?
    var creeLe: Date
    /// `raison` : `perte`, `vol`, `supplementaire`.
    var raison: String?
    /// Le CODE du suivi (`recue`, `en_preparation`, `remise`, `terminee`, `refusee`).
    var suivi: String
    /// Servi dans la langue du lecteur : affiché tel quel.
    var suiviLibelle: String
    var codes: [String] = []
    /// La phrase de la remise, composée par le serveur.
    var remise: String?
    var motifRefus: String?
    /// Le conseil l'a enregistrée au nom du compte.
    var saisieParLeConseil = false
    /// Le conseil a envoyé la liste des badges à relire, et elle ne l'est pas encore.
    var aVerifier = false

    /// « 2 × Badge Vigik » (`objetDemande` du site).
    var objet: String { quantite > 1 ? TextesFiches.quantite(quantite, typeLibelle) : typeLibelle }
}

extension DemandeSuivie {
    init(_ lue: Components.Schemas.CommandeSuivie) {
        self.init(
            id: lue.id, type: lue._type, typeLibelle: lue.typeLibelle, quantite: lue.quantite, lot: lue.lot,
            commentaire: lue.motif?.nulSiVide, creeLe: lue.creeLe, raison: lue.raison?.brute.nulSiVide,
            suivi: lue.suivi.brute, suiviLibelle: lue.suiviLibelle, codes: lue.codes,
            remise: lue.remise?.nulSiVide, motifRefus: lue.motifRefus?.nulSiVide,
            saisieParLeConseil: lue.saisieParConseil ?? false, aVerifier: lue.aVerifier ?? false)
    }
}
