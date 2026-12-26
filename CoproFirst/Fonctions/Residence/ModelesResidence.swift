// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La fiche de la résidence (GET /copropriete) — ce que l'onglet « Fiche » montre.
///
/// Les champs suivent `CoproprieteRead` : l'app n'y calcule rien que le serveur ne
/// serve. `assuranceReconduit` et `syndicEchu` sont SERVIS (le site les lit tels quels).
struct FicheResidence: Hashable, Sendable {
    var nom: String
    var adresse: String
    var photo: String?
    var immatriculation: String?
    var lotsPrincipaux: Int?
    var lotsTotal: Int?
    var parkingsCommuns: Int
    var assurance: String?
    var assuranceEcheance: Date?
    var assuranceReconduit: Bool
    var syndic: String?
    var syndicEcheance: Date?
    var syndicEchu: Bool
}

/// Un bâtiment et sa composition (GET /copropriete/batiments).
struct Batiment: Hashable, Sendable, Identifiable {
    let id: Int
    var numero: String
    var parkings: Int
    var caves: Int
    var appartements: Int
    var locauxCommerciaux: Int
}

/// Un document de la résidence (GET /documents?categorie=…) : plan, règlement, PV d'AG.
struct DocumentResidence: Hashable, Sendable, Identifiable {
    let id: Int
    var titre: String
    var description: String?
    var fichier: String
    var batimentId: Int?
    var annee: Int?
    /// La date que la rubrique montre : celle de l'acte (`date_document`) ou de l'AG
    /// (`date_ag`) — jamais celle du dépôt.
    var date: Date?
    /// Rattachements d'une annexe à sa fiche (`annexes_de`).
    var parent: Int?
    var regle: Int?
    var rapport: Int?
}

/// Une règle ou recommandation (GET /regles-residence, `RegleResidenceLue`).
struct RegleResidence: Codable, Hashable, Sendable, Identifiable {
    let id: Int
    var titre: String
    /// Du HTML de l'éditeur du site : il passe par `TexteDuSite`.
    var contenu: String?
}

/// Un diagnostic réglementaire et ses rapports (GET /diagnostics/types).
struct TypeDiagnostic: Hashable, Sendable, Identifiable {
    let id: Int
    var nom: String
    var texteLegislatif: String
    var frequence: String?
    var nonApplicable: Bool
    var rapports: [RapportDiagnostic]
}

struct RapportDiagnostic: Hashable, Sendable, Identifiable {
    let id: Int
    var titre: String
    var fichier: String
    var date: Date?
    /// Du HTML : il passe par `TexteDuSite`.
    var synthese: String?
}

/// Tout ce que la Fiche lit, en une vague — comme le site (`chargerFiche`).
struct ContenuFiche: Sendable {
    var fiche: FicheResidence
    var batiments: [Batiment]
    var regles: [RegleResidence]
    var plans: [DocumentResidence]
    var reglements: [DocumentResidence]
    var comptesRendus: [DocumentResidence]
    var diagnostics: [TypeDiagnostic]
    var annexes: [DocumentResidence]

    func annexes(deRegle id: Int) -> [DocumentResidence] { annexes.filter { $0.regle == id } }
    func annexes(deDocument id: Int) -> [DocumentResidence] { annexes.filter { $0.parent == id } }
    func annexes(deRapport id: Int) -> [DocumentResidence] { annexes.filter { $0.rapport == id } }

    /// « Bât. 2 » — la correspondance que le site fait (`batimentLabel`).
    func libelleBatiment(_ id: Int?) -> String {
        guard let id else { return TextesResidence.copropriete }
        return batiments.first { $0.id == id }.map { Langue.texte("Bât. \($0.numero)") } ?? Langue.texte("Bât. ?")
    }
}

/// Une entrée du carnet d'entretien (GET /carnet-entretien, `EntreeCarnetLue`).
struct EntreeCarnet: Codable, Hashable, Sendable, Identifiable {
    var date: String
    var libelle: String
    var origine: String
    var detail: String?
    var numero: String?
    var equipement: String?
    var lien: String?
    var alerte: String?
    /// Un extrait du texte de l'affaire, en HTML.
    var extrait: String?
    /// Un contrat qui n'a pas encore commencé (`a_venir`, contrat 2.2.0) : la règle est
    /// servie par le serveur (début après le jour de Paris), jamais recalculée par l'app.
    var aVenir = false

    var id: String { "\(origine)-\(lien ?? libelle)-\(date)" }

    /// Le jour de l'entrée (le serveur sert une date ISO, `AAAA-MM-JJ`).
    var jour: Date? { FormatsDuSite.lire(date) }
}

/// Le carnet et les libellés des équipements qui rangent ses entrées.
struct ContenuCarnet: Hashable, Sendable {
    var entrees: [EntreeCarnet]
    var libellesEquipements: [String: String]

    /// Les entrées rangées par équipement, dans l'ordre où le serveur les sert : un
    /// groupe prend la place de sa première entrée (la plus récente).
    var groupes: [(titre: String, entrees: [EntreeCarnet])] {
        var ordre: [String?] = []
        var parEquipement: [String?: [EntreeCarnet]] = [:]
        for entree in entrees {
            if parEquipement[entree.equipement] == nil { ordre.append(entree.equipement) }
            parEquipement[entree.equipement, default: []].append(entree)
        }
        return ordre.map { code in
            let titre = code.map { libellesEquipements[$0] ?? $0 } ?? TextesCarnet.sansEquipement
            return (titre, parEquipement[code] ?? [])
        }
    }

    var enAlerte: [EntreeCarnet] { entrees.filter { !($0.alerte ?? "").isEmpty } }
}

/// L'état de l'assistant du règlement (GET /reglement).
struct EtatReglement: Hashable, Sendable {
    var disponible: Bool
    var texteDisponible: Bool
    var lienReglement: String?
    /// Ce que le serveur dit sous le champ de la question, dans la langue du compte (coprofirst#4131,
    /// #830) ; `nil` : rien — l'app n'écrit pas cette phrase.
    var avertissementQuestion: String?
}

/// Une question posée à l'assistant, et sa réponse (QuestionReglementRead).
struct QuestionReglement: Hashable, Sendable, Identifiable {
    let id: Int
    var question: String
    var reponse: String
    /// La réponse sans ses « [R2] », servie (contrat 1.14.0) : l'aperçu de la carte la lit.
    var reponseSansRenvois: String
    var verdictLibelle: String
    /// Ce que la capsule du verdict signale (`verdict_ton`, #2505) — `succes`, `alerte`…
    var verdictTon: String
    var poseeLe: Date
    var texteEnVigueur: Bool
    var selonReglement: String?
    var selonAG: String?
    var synthese: String?
    var reserves: String?
    var provenance: String?
    var modele: String?
    var auteur: String?
    var dansLaFAQ: Bool
    var extraits: [ExtraitReglement]
    /// Les renvois que l'avis cite sans extrait derrière (contrat 1.14.0) : l'avis le dit.
    var renvoisSansExtrait: [String] = []

    var extraitsReglement: [ExtraitReglement] { extraits.filter { $0.source != "ag" } }
    var extraitsAG: [ExtraitReglement] { extraits.filter { $0.source == "ag" } }
    var verifies: Int { extraits.filter(\.verifie).count }
    /// Un avis à RENVOIS (contrat 1.14.0) se lit en synthèse, fondements et sections
    /// pliées ; un avis d'avant n'en a pas et se lit section après section (`CarteQuestionReglement`).
    var avecRenvois: Bool { extraits.contains { $0.renvoi != nil } }
    /// « Ce qui fonde l'avis » : le règlement d'abord, puis les AG, comme le site.
    var fondements: [ExtraitReglement] { extraitsReglement + extraitsAG }
    /// La classe de la capsule du verdict, pour le ton servi (table générée de `BadgeVerdict`).
    var badgeDuVerdict: String {
        TablesReglement.badgesDuVerdict[verdictTon] ?? TablesReglement.badgeDuVerdictInconnu
    }
}

struct ExtraitReglement: Hashable, Sendable {
    var citation: String
    var verifie: Bool
    var reference: String?
    var apport: String?
    var acte: String?
    /// Le chapitre, la section ou la résolution, déduit du texte par le serveur.
    var rubrique: String?
    var page: String?
    var source: String?
    /// Le renvoi que l'avis cite (`R1`, `AG2`) — absent d'un avis d'avant.
    var renvoi: String?

    /// L'acte, la rubrique et la page, joints comme le site les joint (`ExtraitsReglement`,
    /// `AvisReglement`), ou la référence donnée à défaut.
    var origine: String? {
        let morceaux = [acte, rubrique, page].compactMap { $0 }.filter { !$0.isEmpty }
        return morceaux.isEmpty ? reference : morceaux.joined(separator: Separateur.tiret)
    }
}
