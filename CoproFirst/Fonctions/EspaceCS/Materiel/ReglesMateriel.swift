// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Ce que la liste isole (`SUIVIS_OBJET` du site) : ce qui est dehors, ce qui tarde, la tournée,
/// ce qui cloche, ce qui manque — toujours sur ce que le serveur SERT, jamais sur une date comparée ici.
enum SuiviObjet: String, CaseIterable, Identifiable, Sendable {
    case enMain = "en_main", enRetard = "en_retard", aVerifier = "a_verifier", aRegler = "a_regler", epuise
    var id: String { rawValue }

    func retient(_ objet: ObjetCommun) -> Bool {
        switch self {
        case .enMain: !objet.sorties.isEmpty
        case .enRetard: objet.sorties.contains(where: \.enRetard)
        case .aVerifier: objet.aVerifier
        case .aRegler: objet.enPanne || objet.perdus > 0
        case .epuise: objet.etat == EtatObjet.epuise.rawValue
        }
    }
}

/// Les filtres de la liste (`filtrerObjets` du site). La recherche lit aussi qui l'a :
/// « qu'a donc pris Untel ? ».
struct FiltreObjets: Equatable, Sendable {
    var nature: NatureObjet?
    var suivi: SuiviObjet?
    var recherche = ""

    var actif: Bool { nature != nil || suivi != nil || !recherche.trimmingCharacters(in: .whitespaces).isEmpty }

    func retenus(_ objets: [ObjetCommun]) -> [ObjetCommun] {
        objets.filter { objet in
            (nature == nil || objet.nature == nature?.rawValue)
                && (suivi?.retient(objet) ?? true)
                && Recherche.contientTousLesMots(
                    [objet.repere, objet.libelle, objet.rangement, objet.rangementLieu, objet.ouvreLibelle, objet.note]
                        + objet.sorties.map(\.nom), recherche)
        }
    }
}

/// Le geste d'un appui de la carte REPLIÉE (`ApercuObjet.svelte`).
enum GesteDuMoment: Equatable, Sendable {
    case rendre(Detention), prendre
    /// « J'en prends », dans un stock : rien ne se rendra (#927).
    case consommer
}

/// Les gestes sur ce qui est à sa place (`CorpsObjet.svelte`), dans l'ordre du site.
enum GesteDePlace: String, Equatable, Sendable {
    case prendre, confier, consommer, reapprovisionner, vu, introuvable, retrouve, panne, repare

    /// Un bouton de la rangée ; les autres se rangent sous « ⋯ ».
    var enBouton: Bool { [.prendre, .confier, .consommer, .reapprovisionner].contains(self) }
}

/// Les gestes sur un exemplaire sorti (`LigneDetention.svelte`), dans l'ordre du site.
enum GesteDeDetention: String, Equatable, Sendable {
    case rendre, prendre, confier, autreDate, perdu
}

extension ObjetCommun {
    /// Où il se range, en entier (`ouSeRange` du site) : « Bât. 2 › Caves — Local eau » ; le lieu exact seul
    /// quand le périmètre du rangement n'est pas précisé, ou pas servi (#934).
    var ouSeRange: String { rangementLieu.isEmpty ? rangement : rangementLieu + Separateur.tiret + rangement }

    /// Ce qui se PRÊTE : une clé, un matériel. La règle nomme ce qui se prête plutôt que ce qui ne
    /// se prête pas : un stock se consomme (`estStock`), et un type qu'un serveur plus récent ajoute
    /// n'est ni pris, ni confié, ni dit introuvable — le serveur le refuserait (#927).
    /// Un `switch` sans défaut : un type que l'app apprend (un `case` de plus) ne se prête pas tant
    /// que cette ligne ne l'a pas dit — le compilateur la demande.
    var sePrete: Bool {
        switch NatureObjet(rawValue: nature) {
        case .cle, .materiel: true
        case .consommable, nil: false
        }
    }

    /// L'exemplaire que le lecteur a en main (`lemien`).
    var mien: Detention? { sorties.first(where: \.moi) }

    /// Repliée : rendre le mien, sinon prendre s'il en reste un qui marche — pour de bon dans un stock.
    /// Rien aux Archives.
    var gesteDuMoment: GesteDuMoment? {
        guard !archivee else { return nil }
        if let mien { return .rendre(mien) }
        guard disponibles > 0, !enPanne else { return nil }
        return sePrete ? .prendre : estStock ? .consommer : nil
    }

    /// « Vu » sur la carte repliée : la tournée, quand le serveur la demande.
    var vuDuMoment: Bool { !archivee && aVerifier }

    /// L'exemplaire dont « Rendu » est le geste attendu de la carte ouverte : le mien, sinon le
    /// premier sorti quand plus rien n'est à sa place — une seule action primaire par carte.
    var sortiePrincipale: Detention? { mien ?? (disponibles > 0 ? nil : sorties.first) }

    /// Ce qui s'offre sur ce qui est à sa place. Une clé ne tombe pas en panne : c'est la
    /// serrure, et c'est un dossier. Ce qui ne se prête pas garde « Vu », et ce qui LÈVE un état
    /// déjà posé (retrouvé, réparé) : le serveur juge. Un stock se consomme tant qu'il en reste, et se
    /// réapprovisionne toujours (#927).
    var gestesDeLaPlace: [GesteDePlace] {
        guard !archivee else { return [] }
        var gestes: [GesteDePlace] = []
        if estStock {
            gestes = disponibles > 0 ? [.consommer, .reapprovisionner, .vu] : [.reapprovisionner]
        } else if disponibles > 0 {
            gestes = sePrete ? [.prendre, .confier, .vu, .introuvable] : [.vu]
        }
        if perdus > 0 { gestes.append(.retrouve) }
        if enPanne { gestes.append(.repare) } else if nature == NatureObjet.materiel.rawValue { gestes.append(.panne) }
        return gestes
    }

    /// Ce qui s'offre sur un exemplaire sorti : « Je le prends » des mains d'un autre seulement.
    /// De ce qui ne se prête pas, seul « Rendu » reste : il LÈVE la sortie, et le serveur juge —
    /// rien ne le reprête, ne le date ni ne le dit perdu.
    func gestes(de sortie: Detention) -> [GesteDeDetention] {
        guard sePrete else { return [.rendre] }
        return sortie.moi ? [.rendre, .confier, .autreDate, .perdu] : [.rendre, .prendre, .confier, .autreDate, .perdu]
    }
}

/// Le jour proposé pour un retour : sous sept jours (`RETOUR_PAR_DEFAUT_JOURS` du serveur, que
/// « Je prends » applique seul — ici, ce que la feuille PROPOSE, et que la personne change).
enum RetourPropose {
    static let jours = 7

    static func jour(depuis maintenant: Date = .now) -> Date {
        maintenant.addingTimeInterval(TimeInterval(jours) * 24 * 3600)
    }

    /// Le jour qu'ouvre « Autre date » : celui de la sortie s'il n'est pas passé, sinon le proposé.
    static func jour(pour sortie: Detention, depuis maintenant: Date = .now) -> Date {
        guard !sortie.enRetard, let prevu = FormatsDuSite.lire(sortie.retourPrevu) else {
            return jour(depuis: maintenant)
        }
        return prevu
    }
}

/// Pourquoi la liste ne montre rien (`OngletMateriel.svelte`) : quatre cas, quatre phrases.
enum VideMateriel: Equatable, Sendable {
    case aucun, toutArchive, rien, rienHorsArchives

    static func pour(_ filtre: FiltreObjets, actifs: [ObjetCommun], archives: [ObjetCommun]) -> VideMateriel? {
        guard filtre.retenus(actifs).isEmpty else { return nil }
        if actifs.isEmpty && archives.isEmpty { return .aucun }
        if !filtre.actif { return .toutArchive }
        return filtre.retenus(archives).isEmpty ? .rien : .rienHorsArchives
    }
}

/// Une pastille de la carte : son libellé, sa teinte (la classe `badge-*` du site), et ce qui
/// la nomme aux tests.
struct PastilleObjet: Equatable, Sendable {
    let libelle: String
    let badge: String
    let nom: String
}

extension ObjetCommun {
    /// Les pastilles de la carte (`CarteObjet.svelte`), chacune lue d'un champ SERVI : l'état
    /// (avec ce qu'il reste quand il y a plusieurs exemplaires, ou dans un stock), le retard, la tournée,
    /// ce qu'une clé ouvre.
    var pastilles: [PastilleObjet] {
        let plusieurs = !estStock && quantite > 1
        let aSaPlace = etat == EtatObjet.disponible.rawValue
        let lu = TextesMateriel.etat(etat)
        let libelle =
            switch (aSaPlace, estStock, plusieurs) {
            case (true, true, _): TextesStock.enStock(quantite)
            case (true, _, true): TextesMateriel.reste(disponibles, sur: quantite)
            default: lu.libelle
            }
        var pastilles = [PastilleObjet(libelle: libelle, badge: lu.badge, nom: "etat")]
        if plusieurs && disponibles > 0 && !aSaPlace {
            pastilles.append(
                .init(libelle: TextesMateriel.reste(disponibles, sur: quantite), badge: "badge-gray", nom: "reste"))
        }
        if sorties.contains(where: \.enRetard) {
            pastilles.append(.init(libelle: TextesMateriel.enRetard, badge: "badge-red", nom: "retard"))
        }
        if aVerifier && !archivee {
            pastilles.append(.init(libelle: TextesMateriel.aVerifier, badge: "badge-yellow", nom: "tournee"))
        }
        if !ouvreLibelle.isEmpty { pastilles.append(.init(libelle: ouvreLibelle, badge: "badge-gray", nom: "ouvre")) }
        return pastilles
    }
}
