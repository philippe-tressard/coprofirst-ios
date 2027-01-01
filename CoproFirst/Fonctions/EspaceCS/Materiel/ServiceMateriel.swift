// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// « Matériel & clés » de l'Espace CS (#910, coprofirst#4362) — `routers/materiel.py`, conseil
/// syndical et administration seulement (contrat 4.47.0, au plancher depuis v4.82.4, #897).
///
/// Chaque geste rend l'objet tel qu'il est devenu, sauf l'archivage et la suppression. Un 409
/// dit que l'écran est en retard : sa phrase se montre, et la liste se relit (`EtatMateriel`).
///
/// 🔒 Rien de cette liste ne sort de l'écran : ni lecture gardée hors ligne, ni partage, ni
/// recherche du système, ni widget, ni montre.
protocol ServiceMateriel: ServicePerimetres {
    /// GET /materiel, ou GET /materiel/archives.
    func objets(_ installation: Installation, archives: Bool) async throws -> [ObjetCommun]
    /// GET /materiel/{objet_id}/historique : qui l'a eu, et rendu ou perdu.
    func historique(de objet: Int, dans installation: Installation) async throws -> [Detention]
    /// POST /materiel : un nom et un rangement suffisent ; le repère vide prend le suivant de la série.
    func ajouter(_ saisie: SaisieObjet, dans installation: Installation) async throws -> ObjetCommun
    /// PATCH /materiel/{objet_id} : ce qui n'est pas envoyé ne change pas.
    func corriger(_ objet: Int, _ correction: CorrectionObjet, dans installation: Installation) async throws
        -> ObjetCommun
    /// PATCH /materiel/{objet_id}/archivage.
    func archiver(_ objet: Int, _ archivee: Bool, dans installation: Installation) async throws
    /// DELETE /materiel/{objet_id} : aux Archives seulement, et pour l'administration seule.
    func supprimer(_ objet: Int, dans installation: Installation) async throws
    /// Les gestes d'un appui, chacun sa route (`GesteObjet`).
    func agir(_ geste: GesteObjet, dans installation: Installation) async throws -> ObjetCommun
    /// GET /materiel/etiquettes.pdf : les étiquettes à découper, écrites dans un fichier protégé.
    func etiquettes(_ choix: ChoixEtiquettes, dans installation: Installation) async throws -> URL
}

extension ContexteOnglet {
    var serviceMateriel: (any ServiceMateriel)? { service as? any ServiceMateriel }
}

/// Un geste sur une clé, un matériel ou un stock (`materiel-gestes.ts`).
enum GesteObjet: Equatable, Sendable {
    /// « Je prends » : un exemplaire de sa place, ou des mains de qui l'avait (`de`).
    case prendre(objet: Int, de: Int?)
    case rendre(sortie: Int)
    case confier(objet: Int, RemiseObjet)
    /// Le jour attendu d'un exemplaire sorti ; `permanent` : garde sans rappel.
    case retour(sortie: Int, RetourAttendu)
    /// La tournée : je l'ai sous les yeux.
    case vu(objet: Int)
    /// L'exemplaire que quelqu'un avait (`sortie`) ; sans lui, un qui n'est plus à sa place.
    case perdre(objet: Int, sortie: Int?)
    case retrouver(objet: Int)
    case panne(objet: Int, Bool)
    /// « J'en prends » : un de moins au stock, sans retour attendu (#927).
    case consommer(objet: Int)
    /// `nombre` : ce qu'on AJOUTE au stock, jamais le nouveau total.
    case reapprovisionner(objet: Int, nombre: Int)
}

/// Quand on s'attend à le revoir : un jour civil `AAAA-MM-JJ`, ou jamais (garde permanente).
enum RetourAttendu: Equatable, Sendable {
    case le(String), permanent

    /// Le jour civil qui part, `nil` pour une garde permanente.
    var jour: String? {
        if case .le(let jour) = self { return jour }
        return nil
    }
}

/// « Confier à… » : un compte, une entreprise du carnet OU une personne sans compte — une seule.
struct RemiseObjet: Equatable, Sendable {
    enum Destinataire: Equatable, Sendable {
        case compte(Int), prestataire(Int), exterieur(SaisiePersonneExterieure)
    }
    var a: Destinataire
    /// De main en main : l'exemplaire que quelqu'un d'autre avait.
    var sortie: Int?
    var retour: RetourAttendu
}

/// Les étiquettes d'une fiche, d'une nature, ou toutes.
enum ChoixEtiquettes: Equatable, Sendable {
    case objet(Int), nature(NatureObjet), toutes
}

/// La saisie d'une fiche (`SaisieObjet` du site), à la création comme à la correction.
struct SaisieObjet: Equatable, Sendable {
    var nature = NatureObjet.cle
    var libelle = ""
    var rangement = ""
    /// Le périmètre du rangement (`rangement_perimetre`, #934) ; sans code : non précisé.
    var perimetre = ChoixDePerimetres()
    /// Vide à la création : le prochain de la série, posé par le serveur.
    var repere = ""
    var quantite = 1
    /// Le champ de nombre d'un stock, vidé : rien ne part tant qu'un nombre n'y est pas (#927).
    private var quantiteVide = false
    var note = ""
    /// Faux pour la fiche d'un type que l'app ne connaît pas (#927) : la feuille ne la présente
    /// pas comme une clé, et ne règle ni ne juge sa quantité — ses bornes sont celles du serveur.
    private(set) var typeConnu = true

    /// Le type à présenter : `nil` quand l'app ne le connaît pas.
    var natureConnue: NatureObjet? { typeConnu ? nature : nil }

    /// La quantité telle qu'on l'ÉCRIT (un stock) : `nil` quand le champ ne porte pas un nombre.
    var quantiteEcrite: Int? {
        get { quantiteVide ? nil : quantite }
        set {
            quantiteVide = newValue == nil
            if let newValue { quantite = newValue }
        }
    }

    /// Une fiche neuve reprend le type et le rangement de la précédente, son périmètre compris : on vide un
    /// tiroir.
    init(nature: NatureObjet = .cle, rangement: String = "", perimetre: ChoixDePerimetres = .init()) {
        self.nature = nature
        self.rangement = rangement
        self.perimetre = perimetre
    }

    /// La fiche à corriger. La nature ne se corrige pas ; une nature que l'app ne connaît pas
    /// reste ce que le serveur a (`correction` ne l'envoie jamais), et se dit par `typeConnu`.
    init(_ objet: ObjetCommun) {
        let connue = NatureObjet(rawValue: objet.nature)
        nature = connue ?? .cle
        typeConnu = connue != nil
        libelle = objet.libelle
        rangement = objet.rangement
        perimetre.codes = Set(objet.rangementPerimetre)
        repere = objet.repere
        quantite = objet.quantite
        note = objet.note ?? ""
    }

    private static func propre(_ texte: String) -> String { texte.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Un nom et un rangement suffisent (`objetIncomplet`) ; à la correction, le repère aussi
    /// se garde : l'étiquette est déjà imprimée. Ce qui dépasse une borne du contrat
    /// (`LimitesMateriel`, générées), ou la quantité que son type admet (`NatureObjet.quantites`), ne part
    /// pas : le serveur le refuserait. La quantité d'un type inconnu n'est pas jugée.
    func incomplete(correction: Bool) -> Bool {
        libellePropre.isEmpty || rangementPropre.isEmpty || (correction && reperePropre == nil) || horsBornes
    }

    private var horsBornes: Bool {
        (typeConnu && (quantiteVide || !nature.quantites.contains(quantite)))
            || libellePropre.count > LimitesMateriel.libelleMax
            || rangementPropre.count > LimitesMateriel.rangementMax
            || (reperePropre?.count ?? 0) > LimitesMateriel.repereMax
            || (notePropre?.count ?? 0) > LimitesMateriel.noteMax
    }

    var libellePropre: String { Self.propre(libelle) }
    var rangementPropre: String { Self.propre(rangement) }
    /// Les codes tels que le sélecteur les tient, comme le site les envoie ; `nil` sans code : rien ne part.
    var perimetreEnvoye: [String]? { perimetre.codes.isEmpty ? nil : perimetre.codes.sorted() }
    var reperePropre: String? { Self.propre(repere).isEmpty ? nil : Self.propre(repere) }
    var notePropre: String? { Self.propre(note).isEmpty ? nil : Self.propre(note) }

    /// Ce que la personne a CHANGÉ de `objet`, et rien d'autre : ce que la feuille ne montre pas
    /// (ce que la clé ouvre, ses photos) ne part jamais, le site l'a peut-être posé.
    func correction(de objet: ObjetCommun) -> CorrectionObjet {
        var correction = CorrectionObjet()
        if libellePropre != objet.libelle { correction.libelle = libellePropre }
        if rangementPropre != objet.rangement { correction.rangement = rangementPropre }
        if perimetre.codes != Set(objet.rangementPerimetre) {
            correction.rangementPerimetre = perimetre.codes.sorted()
        }
        if let repere = reperePropre, repere != objet.repere { correction.repere = repere }
        if quantite != objet.quantite { correction.quantite = quantite }
        if notePropre != objet.note { correction.note = notePropre.map(CorrectionObjet.Note.texte) ?? .effacee }
        return correction
    }
}

/// Ce qu'on corrige d'une fiche : chaque champ absent ne change pas (`ObjetModifie`).
struct CorrectionObjet: Equatable, Sendable {
    /// Une note vidée part en `null` explicite : absente, le serveur la garderait.
    enum Note: Equatable, Sendable {
        case texte(String), effacee
    }
    var libelle: String?
    var rangement: String?
    /// La liste ENTIÈRE ; vide, elle efface le périmètre du rangement (#934).
    var rangementPerimetre: [String]?
    var repere: String?
    var quantite: Int?
    var note: Note?

    var vide: Bool { self == CorrectionObjet() }
}
