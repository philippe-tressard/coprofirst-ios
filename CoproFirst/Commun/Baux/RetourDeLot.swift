// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Rendre un lot loué, le retirer, et commenter un bail (coprofirst#4055, #820). Routes au-dessus du plancher,
/// derrière `VersionContrat.retourDeLot` (contrat 4.18.0) : le locataire rend, le bailleur retire à qui n'a pas de
/// bail, et chacun des trois lecteurs d'un bail (`LecteurDesBaux`) y laisse un mot, par SA route.
protocol ServiceRetourDeLot: Sendable {
    /// GET /bailleur/mes-lots-a-rendre : chaque lot qu'il loue, et s'il peut le rendre.
    func lotsARendre(_ installation: Installation) async throws -> [LotARendre]
    /// POST /bailleur/mes-lots-loues/{lot_id}/rendre
    func rendre(lot: Int, motif: MotifDuRetour, commentaire: String?, dans installation: Installation) async throws
    /// GET /bailleur/locataires-sans-bail : les comptes rattachés à ses lots, sans bail.
    func locatairesSansBail(_ installation: Installation) async throws -> [LocataireSansBail]
    /// POST /bailleur/lots/{lot_id}/locataires/{locataire_id}/retirer
    func retirer(_ locataire: LocataireSansBail, commentaire: String?, dans installation: Installation) async throws
    /// POST /bailleur/baux/{bail_id}/commentaires, …/arrivants/… (conseil) ou …/mes-locations/… (locataire).
    func commenter(bail: Int, _ commentaire: String, par lecteur: LecteurDesBaux, dans installation: Installation)
        async throws
    /// GET /bailleur/lots-rendus, …-du-conseil ou /bailleur/mes-lots-rendus.
    func lotsRendus(vusPar lecteur: LecteurDesBaux, dans installation: Installation) async throws -> [LotRendu]
}

/// Un lot que ce compte loue, et la réponse du serveur : peut-il le rendre, sinon pourquoi (`LotARendre`).
struct LotARendre: Hashable, Sendable {
    let lot: Int
    let peutRendre: Bool
    var refus: String?
}

/// Un compte rattaché à un lot du bailleur comme locataire, sans bail (`LocataireSansBail`).
struct LocataireSansBail: Hashable, Sendable {
    let lot: Int
    let lotNom: String
    let id: Int
    let nom: String
}

/// Ce qui s'est fait sur un lot loué SANS bail, rendu ou retiré (`LotSansBailOut`) : aucun bail ne le porte.
struct LotRendu: Hashable, Sendable {
    let cle: String
    let lot: String
    /// `nil` au locataire : c'est lui.
    var locataire: String?
    let historique: [GesteDuBail]
}

/// Pourquoi le locataire rend un lot (`MotifRetour`).
enum MotifDuRetour: String, CaseIterable, Sendable {
    case jamaisRemis = "jamais_remis"
    case rendu

    var libelle: String {
        switch self {
        case .jamaisRemis: Langue.texte("Ce lot ne m’a pas été remis")
        case .rendu: Langue.texte("Je le rends")
        }
    }
}

/// Un geste qui laisse un mot daté (`GesteCommente.svelte`) : ce que sa feuille demande, et ses mots.
enum GesteCommente: Hashable, Identifiable, Sendable {
    case rendre(lot: Int, nom: String)
    case retirer(LocataireSansBail)
    case commenter(bail: Int, lot: String?)

    var id: Self { self }

    /// Le commentaire est-il le geste lui-même ? Sinon, il est facultatif.
    var commentaireRequis: Bool {
        if case .commenter = self { true } else { false }
    }

    var motifs: [MotifDuRetour] {
        if case .rendre = self { MotifDuRetour.allCases } else { [] }
    }

    var titre: String {
        switch self {
        case .rendre: TextesRetourDeLot.rendre
        case .retirer: TextesRetourDeLot.retirer
        case .commenter: TextesRetourDeLot.commenter
        }
    }

    /// Ce que le geste fait, dit avant de l'envoyer ; pour un commentaire, le lot dont on parle.
    var question: String? {
        switch self {
        case .rendre(_, let nom): TextesRetourDeLot.rendre(nom)
        case .retirer(let locataire): TextesRetourDeLot.retirer(a: locataire.nom)
        case .commenter(_, let lot): lot
        }
    }

    /// Le verbe de la feuille : le titre dit déjà le geste.
    var libelle: String {
        switch self {
        case .rendre: Langue.texte("Rendre")
        case .retirer: TextesRetourDeLot.retirer
        case .commenter: Langue.texte("Ajouter")
        }
    }

    var reussite: String {
        switch self {
        case .rendre: Langue.texte("Lot rendu à votre propriétaire")
        case .retirer: Langue.texte("Lot retiré")
        case .commenter: Langue.texte("Commentaire ajouté")
        }
    }
}

/// Ce que la feuille d'un geste recueille.
struct SaisieDuGeste: Equatable, Sendable {
    let geste: GesteCommente
    var motif: MotifDuRetour?
    var commentaire = ""

    init(_ geste: GesteCommente) { self.geste = geste }

    /// Le commentaire tel qu'il part : `nil`, il n'y en a pas.
    var envoye: String? { commentaire.trimmingCharacters(in: .whitespacesAndNewlines).nulSiVide }

    /// Ce qui manque pour envoyer, avec la phrase du site.
    var manque: String? {
        if !geste.motifs.isEmpty, motif == nil { return TextesRetourDeLot.choisirUnMotif }
        if geste.commentaireRequis, envoye == nil { return TextesRetourDeLot.ecrireUnCommentaire }
        return nil
    }

    /// Le serveur compte des caractères Unicode, pas des graphèmes : un émoji composé en fait plusieurs.
    static func borne(_ texte: String) -> String {
        guard texte.unicodeScalars.count > LimitesDuCommentaire.caracteres else { return texte }
        var garde = ""
        var compte = 0
        for caractere in texte {
            compte += caractere.unicodeScalars.count
            if compte > LimitesDuCommentaire.caracteres { break }
            garde.append(caractere)
        }
        return garde
    }
}

/// Les mots du site (`LotsLocataire`, `LotsBailleur`, `GesteCommente`, `LotsRendus`).
enum TextesRetourDeLot {
    static var rendre: String { Langue.texte("Rendre ce lot") }
    static func rendre(_ lot: String) -> String {
        Langue.texte("""
            Rendre \(lot) à votre propriétaire ? Le lot et ses badges lui reviennent tout de suite, et il en est averti.
            """)
    }
    static var retirer: String { Langue.texte("Retirer") }
    static func retirer(a nom: String) -> String {
        Langue.texte("Retirer ce lot à \(nom) ? Ses badges vous reviennent tout de suite.")
    }
    /// Lu par VoiceOver : plusieurs « Retirer » se suivent dans la page.
    static func retirerA(_ nom: String) -> String { Langue.texte("Retirer \(nom)") }
    static var commenter: String { Langue.texte("Ajouter un commentaire") }
    static var motif: String { Langue.texte("Motif") }
    static var commentaire: String { Langue.texte("Commentaire") }
    static var commentaireFacultatif: String { Langue.texte("Commentaire (facultatif)") }
    static var aide: String {
        Langue.texte("""
            Daté et signé, il est lu par le locataire, le bailleur et le conseil syndical. Il ne se modifie pas.
            """)
    }
    static var choisirUnMotif: String { Langue.texte("Choisissez un motif") }
    static var ecrireUnCommentaire: String { Langue.texte("Écrivez un commentaire") }
    static var autresLotsLoues: String { Langue.texte("🏠 Autres lots loués") }
    static var aRendreIllisibles: String { Langue.texte("Impossible de lire les lots que vous pouvez rendre") }
    static var locatairesIllisibles: String { Langue.texte("Impossible de lire les locataires de vos lots") }
    static func sansBail(_ nom: String) -> String { Langue.texte("\(nom) (sans bail)") }
    static var rendus: String { Langue.texte("📁 Lots rendus ou retirés, sans bail") }
    static var rendusIllisibles: String { Langue.texte("Impossible de lire les lots rendus") }
}
