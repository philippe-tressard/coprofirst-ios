// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce qu'on demande à chaque profil (`questionsDe` du site). Emménager et acheter sont deux questions : un
/// bailleur achète sans emménager. Syndic, mandataire et aidant : aucune.
struct QuestionsDArrivee: Equatable, Sendable {
    let emmenage: Bool
    let achat: Bool
    /// La date est celle d'un bail, et le conseil prépare un bail, jamais une vente.
    let locataire: Bool

    init(statut: String) {
        locataire = statut == StatutDuCompte.locataire
        let resident = statut == StatutDuCompte.coproprietaireResident
        emmenage = locataire || resident
        achat = resident || statut == StatutDuCompte.coproprietaireBailleur
    }

    var aucune: Bool { !emmenage && !achat }

    var libelleDate: String { achat ? TextesArrivee.dateAchat : TextesArrivee.debutBail }
}

/// Ce que tient la feuille des questions : `nil`, la question reste sans réponse. Rien n'est coché d'avance.
struct SaisieArrivee: Equatable, Sendable {
    struct Bien: Equatable, Sendable {
        var coche = false
        /// Un ou plusieurs numéros, séparés par une virgule.
        var numero = ""

        /// La borne du contrat vaut pour UN numéro : le champ en tient autant qu'une déclaration a de biens, leurs
        /// « , » compris — bornée à un seul, la liste relue perdait ses derniers.
        static let caracteres = LimitesArrivee.biens * (LimitesArrivee.numero + 2)
    }

    var emmenage: Bool?
    var achat: Bool?
    var dateConnue = false
    var date = Date.now
    var ancien = ""
    var aPlusieurs: Bool?
    var interphone = ""
    var enSociete: Bool?
    var societe = ""
    var biens: [NatureDuBien: Bien] = [:]

    init() {}

    /// La saisie reprise de ce qui a déjà été répondu.
    init(_ lue: ArriveeDeclaree) {
        emmenage = lue.emmenage
        achat = lue.achat
        if let jour = FormatsDuSite.lire(lue.date) { (dateConnue, date) = (true, jour) }
        ancien = lue.ancien ?? ""
        aPlusieurs = lue.aPlusieurs
        interphone = lue.interphone ?? ""
        societe = lue.societe ?? ""
        enSociete = societe.isEmpty ? nil : true
        for nature in NatureDuBien.allCases {
            let declares = lue.biens.filter { $0.nature == nature.rawValue }
            guard !declares.isEmpty else { continue }
            biens[nature] = Bien(coche: true, numero: declares.compactMap(\.numero).joined(separator: ", "))
        }
    }

    /// La date et les biens se demandent à qui achète, et au locataire qui emménage.
    func concerneUnBien(_ questions: QuestionsDArrivee) -> Bool {
        questions.achat ? achat == true : questions.emmenage && emmenage == true
    }

    /// Ce qui part : les réponses aux questions posées, et rien de ce qu'une autre réponse a masqué.
    /// `avecSociete` : faux au profil, où la société se modifie avec les informations personnelles.
    func envoyee(_ questions: QuestionsDArrivee, avecSociete: Bool) -> Envoyee {
        let achete = questions.achat && achat == true
        let emmenageDit = questions.emmenage && emmenage == true
        let bien = concerneUnBien(questions)
        return Envoyee(
            emmenage: questions.emmenage ? emmenage : nil, achat: questions.achat ? achat : nil,
            date: bien && dateConnue ? FormatsDuSite.jourISO(date) : nil, ancien: achete ? ancien.nulSiVide : nil,
            aPlusieurs: achete ? aPlusieurs : nil, interphone: emmenageDit ? interphone.nulSiVide : nil,
            biens: bien ? biensSaisis : [],
            societe: questions.achat && avecSociete ? enSociete.map { $0 ? societe.nulSiVide ?? "" : "" } : nil)
    }

    /// Plusieurs numéros dans un champ, séparés par une virgule : autant de biens.
    private var biensSaisis: [BienEnvoye] {
        let tous = NatureDuBien.allCases.flatMap { nature -> [BienEnvoye] in
            guard let bien = biens[nature], bien.coche else { return [] }
            let numeros = bien.numero.split(separator: ",").compactMap { String($0).nulSiVide }
            guard !numeros.isEmpty else { return [.init(nature: nature, numero: nil)] }
            return numeros.map { .init(nature: nature, numero: $0.borne(a: LimitesArrivee.numero)) }
        }
        return Array(tous.prefix(LimitesArrivee.biens))
    }

    struct BienEnvoye: Equatable, Sendable {
        let nature: NatureDuBien
        let numero: String?
    }

    struct Envoyee: Equatable, Sendable {
        var emmenage: Bool?
        var achat: Bool?
        var date: String?
        var ancien: String?
        var aPlusieurs: Bool?
        var interphone: String?
        var biens: [BienEnvoye] = []
        /// `nil` : inchangée, elle ne part pas ; `""` : effacée.
        var societe: String?
    }
}

/// Une réponse relue.
struct LigneDArrivee: Hashable, Sendable, Identifiable {
    let libelle: String
    let valeur: String
    var id: String { libelle }
}

extension ArriveeDeclaree {
    /// Les réponses, une ligne chacune (`lignesDeLArrivee` du site). `pourLeConseil` : il lit aussi « non
    /// précisé », et la société.
    func lignes(_ questions: QuestionsDArrivee, pourLeConseil: Bool) -> [LigneDArrivee] {
        let achete = achat == true
        let bien = achete || (questions.locataire && emmenage == true)
        let aRegler = !traitee
        /// Une question posée : sans réponse, la personne ne lit rien, le conseil lit « non précisé ».
        func ligne(_ posee: Bool, _ libelle: String, _ valeur: String?) -> LigneDArrivee? {
            guard posee, let dite = valeur?.nulSiVide ?? (pourLeConseil ? TextesArrivee.nonPrecise : nil) else {
                return nil
            }
            return LigneDArrivee(libelle: libelle, valeur: dite)
        }
        return [
            ligne(questions.emmenage, TextesArrivee.emmenagementRecent, emmenage.map(TextesFiches.ouiNon)),
            ligne(questions.achat, TextesArrivee.achatRecent, achat.map(TextesFiches.ouiNon)),
            ligne(bien && aRegler, questions.libelleDate, date.map { FormatsDuSite.date($0) }),
            ligne(achete && aRegler && !ancienInutile, TextesArrivee.ancien, ancien),
            ligne(achete && aRegler, TextesArrivee.achatAPlusieurs, aPlusieurs.map(TextesFiches.ouiNon)),
            ligne(bien && aRegler, TextesArrivee.biens, biens.map(\.nom).joined(separator: ", ")),
            ligne(questions.achat && pourLeConseil, TextesArrivee.societeProprietaire, societe),
            ligne(emmenage == true && interphone != nil, TextesArrivee.nomInterphone, interphone),
        ].compactMap(\.self)
    }

    /// Ce qui attend le conseil : les biens, puis la déclaration entière quand elle n'en nomme pas.
    var biensARegler: [BienDeclare] { renseignee && !traitee ? biens.filter { !$0.traite } : [] }
    var aReglerSansBien: Bool {
        renseignee && !traitee && biensARegler.isEmpty && (achat == true || emmenage == true)
    }
}

extension BienDeclare {
    /// « Cave 12 ».
    var nom: String {
        let nature = NatureDuBien(rawValue: nature).map(TextesArrivee.nature) ?? ReplisServis.type
        return [nature, numero].compactMap { $0?.nulSiVide }.joined(separator: " ")
    }
}

/// La case « Nouvel Arrivant » d'une validation (`ValidationCompte.svelte`) : « J'emménage » la coche quand la
/// réponse arrive ou change, « non » la décoche. Le conseil n'attend pas la lecture : la première réponse lue ne
/// défait pas ce qu'il a déjà choisi (#837).
struct CaseNouvelArrivant {
    private var retenue = false
    private var choisie = false

    /// L'écrire, c'est le geste du conseil.
    var cochee: Bool {
        get { retenue }
        set { (retenue, choisie) = (newValue, true) }
    }

    /// `avant` : `nil` à la première lecture.
    mutating func suivre(_ lue: ArriveeDeclaree?, apres avant: ArriveeDeclaree?) {
        guard let lue, lue.emmenage != avant?.emmenage, avant != nil || !choisie else { return }
        retenue = lue.emmenage == true
    }
}
