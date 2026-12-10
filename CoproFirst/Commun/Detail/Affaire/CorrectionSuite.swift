// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Un geste sur UNE entrée de l'Historique (#91, #93). L'ORDRE est celui du site
/// (`RubriqueHistorique.svelte`) : ✏️, 🚩, 🙈 puis 🗑️, l'irréversible en dernier.
enum GesteSuite: String, CaseIterable, Identifiable, Sendable, GesteDeMenu {
    case modifier, signaler, masquer, supprimer

    var id: String { rawValue }

    /// Le mot du geste, hors de toute entrée ; « Masquer ce que publie… », le mot du site
    /// quand l'auteur n'est pas nommé (`TextesMasquage.ouSeTrouve`).
    var libelle: String {
        switch self {
        // Le titre de la boîte qui corrige une Suite (`SUITE.libelleModifier` du site).
        case .modifier: Langue.texte("Modifier la suite")
        case .signaler: Langue.texte("Signaler cette suite au conseil syndical")
        case .masquer: TextesMasquage.geste("…")
        case .supprimer: TextesSuite.supprimer
        }
    }

    /// Le mot du geste sur CETTE entrée : « Masquer ce que publie… » nomme son auteur.
    func libelle(pour suite: SuiteAffaire) -> String {
        guard self == .masquer, let auteur = suite.auteur, !auteur.isEmpty else { return libelle }
        return TextesMasquage.geste(auteur)
    }

    var symbole: String {
        switch self {
        case .modifier: "pencil"
        case .signaler: "flag"
        case .masquer: TextesMasquage.symbole
        case .supprimer: "trash"
        }
    }

    var destructif: Bool { self == .supprimer }

    /// Les gestes offerts sur cette entrée : ceux que le serveur a servis AVEC elle
    /// (`DroitsServisSuite`), et aucun autre — sans droit servi, l'Historique se lit sans
    /// geste, comme avant. Signaler et masquer (#286) suivent la règle du site
    /// (`peutSignaler` de `RubriqueHistorique.svelte`) : une entrée qui porte un texte,
    /// écrite par un autre — `moi` connu, sinon rien —, et l'installation qui le sert
    /// (`moderation`) ; masquer exige en plus un auteur nommé.
    static func offerts(pour suite: SuiteAffaire, moi: Int? = nil, moderation: Bool = false) -> [GesteSuite] {
        let signalable = moderation && !(suite.contenu ?? "").isEmpty && moi != nil
            && suite.auteurId != nil && suite.auteurId != moi
        return allCases.filter { geste in
            switch geste {
            case .modifier: suite.droits.modifier
            case .signaler: signalable
            case .masquer: signalable && AuteurAMasquer(id: suite.auteurId, nom: suite.auteur, moi: moi) != nil
            case .supprimer: suite.droits.supprimer
            }
        }
    }
}

/// Les mots des gestes d'une entrée, ceux du site (`RubriqueHistorique.svelte`,
/// `affaires-en-liste.ts`), écrits une fois.
enum TextesSuite {
    /// Le bouton « ⋯ » d'une entrée, pour VoiceOver.
    static var gestes: String { Langue.texte("Actions sur cette entrée") }
    static var supprimer: String { Langue.texte("Supprimer cette entrée") }
    static var confirmer: String { Langue.texte("Supprimer") }
    static var corrigee: String { Langue.texte("Entrée corrigée") }
    /// L'avis d'une Suite qui change l'état (`affaires-en-liste.ts` du site).
    static var statutMisAJour: String { Langue.texte("Statut mis à jour") }
    static var supprimee: String { Langue.texte("Entrée supprimée") }
    /// Le titre de la feuille : le mot du geste — « Modifier la suite » se tronquait
    /// entre « Annuler » et « Enregistrer », comme « Ajouter une suite » (`SUITE.court`).
    static var titreCorrection: String { Langue.texte("Modifier") }
    static var etatDonne: String { Langue.texte("L'entrée porte ce changement d'état, à sa date.") }
    static var etatDAvant: String { Langue.texte("L'état d'avant l'entrée : elle reste un commentaire.") }
    /// Quand l'affaire n'a pas suivi la correction (#187) : laisser l'affaire dans son état.
    static var laisser: String { Langue.texte("Laisser ainsi") }
    static var compris: String { Langue.texte("OK") }

    /// Appliquer à l'affaire l'état que le serveur propose (`etat_propose`, #187).
    static func appliquer(_ etat: String) -> String { Langue.texte("Appliquer « \(etat) » à l’affaire") }

    /// La question posée avant d'effacer : ce qui disparaît, et ce qui ne change pas.
    static func question(_ suite: SuiteAffaire) -> String {
        Langue.texte(
            "L’entrée du \(FormatsDuSite.date(suite.date)) disparaît du fil. L’état de l’affaire ne change pas.")
    }
}

/// Ce que « Modifier la suite » envoie (PATCH /tickets/{id}/evolutions/{evol_id}) : les
/// SEULS champs que la saisie a changés. Un champ resté `nil` n'est pas envoyé, donc pas
/// réécrit — ni les pièces jointes ni le lieu de l'entrée, que la feuille ne montre pas.
struct CorrectionSuite: Hashable, Sendable {
    /// Le texte corrigé, écrit comme l'éditeur du site ; vide : l'entrée n'en a plus.
    var contenuHTML: String?
    /// Le Suivi corrigé ; `nil` : l'entrée garde le sien.
    var suivi: Suivi?

    /// Ce que l'entrée devient : un changement d'état (`etat`, et l'état qu'elle donne),
    /// ou un commentaire — revenir à l'état d'avant l'entrée la ramène à un commentaire
    /// (`typeDeLEntree` du site, arbitré le 01/10/2026).
    struct Suivi: Hashable, Sendable {
        let type: String
        let statut: String?
    }

    /// Rien n'a changé : « Enregistrer » reste éteint.
    var vide: Bool { self == CorrectionSuite() }
}

extension SuiteAffaire {
    /// Le texte de l'entrée en texte simple, si le réenregistrer ne perd rien
    /// (`TexteDuSite.saisi(html:)`) — sinon `nil` : il se montre sans se modifier.
    var contenuSaisi: String? { TexteDuSite.saisi(html: contenu ?? "") }
}

extension SaisieSuite {
    /// La saisie de « Modifier la suite » : l'entrée telle que le serveur la sert. Le
    /// Suivi part de l'état qu'elle a donné ; l'état « courant » est celui d'AVANT elle,
    /// que le serveur calcule (`ancien_statut` d'une transition, sinon `statut_avant` :
    /// `SuiteAffaire.ancienStatut`) — à défaut, celui de l'affaire.
    init(corrigeant suite: SuiteAffaire, de affaire: DetailAffaire) {
        let avant = suite.ancienStatut ?? affaire.statut
        statutActuel = avant
        statut = suite.nouveauStatut ?? avant
        contenu = suite.contenuSaisi ?? ""
    }

    /// Le Suivi d'une entrée se corrige quand la liste des états sait le montrer : celui
    /// d'avant et celui qu'elle donne y sont. Sinon l'entrée garde le sien, et son texte
    /// seul se corrige — rien ne se réenregistre que la feuille n'a pas montré.
    func suiviCorrigeable(parmi etats: [String]) -> Bool {
        etats.contains(statutActuel) && etats.contains(statut)
    }

    /// Ce qui a changé depuis `suite` — et rien d'autre. Le texte ne part que si la feuille
    /// le montrait à modifier ; le Suivi, que si l'entrée n'en dit plus la même chose.
    func correction(depuis suite: SuiteAffaire, de affaire: DetailAffaire) -> CorrectionSuite {
        let origine = SaisieSuite(corrigeant: suite, de: affaire)
        var correction = CorrectionSuite()
        if suite.contenuSaisi != nil, texte != origine.texte {
            correction.contenuHTML = texte.isEmpty ? "" : TexteDuSite.html(saisi: texte)
        }
        let suivi = suiviDeLEntree
        if suivi != origine.suiviDeLEntree { correction.suivi = suivi }
        return correction
    }

    /// Ce que l'entrée dit de l'état : une transition vers l'état choisi, ou rien.
    private var suiviDeLEntree: CorrectionSuite.Suivi {
        changeEtat ? .init(type: "etat", statut: statut) : .init(type: "commentaire", statut: nil)
    }

    /// Prête à partir : ce qu'une Suite exige (un état donné, ou un texte — celui que la
    /// feuille montre sans le modifier compte), et un changement.
    func prete(depuis suite: SuiteAffaire, de affaire: DetailAffaire) -> Bool {
        (changeEtat || !texte.isEmpty || suite.contenuSaisi == nil) && !correction(depuis: suite, de: affaire).vide
    }
}
