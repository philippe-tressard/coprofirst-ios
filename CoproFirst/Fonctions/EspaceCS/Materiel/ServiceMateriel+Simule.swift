// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

#if DEBUG
/// Ce que tient le faux serveur du matériel : les fiches (Archives comprises) et ce qui est
/// revenu, lus des fixtures au premier usage puis changés par les gestes de CE service.
struct MaterielSimule {
    var objets: [ObjetCommun]
    var historiques: [Int: [Detention]]
    /// Le numéro de la dernière sortie créée : la suivante prend le suivant, comme une clé primaire
    /// — et un test nomme ainsi l'exemplaire qu'il vient de sortir.
    var derniereSortie = 100
}

/// Le FAUX SERVEUR de « Matériel & clés » (#910), pour les aperçus, les tests et les captures :
/// aucune personne réelle, aucune requête. Il tient les règles de `services/materiel` — ce qu'il
/// reste, l'état, la tournée, les 409 d'un écran en retard — pour SERVIR ce que l'écran lit ;
/// l'écran, lui, ne recalcule rien.
extension ServiceSimule: ServiceMateriel {
    func objets(_ installation: Installation, archives: Bool) async throws -> [ObjetCommun] {
        try await Task.sleep(for: .milliseconds(300))
        return try modifierSimule(depuis: FixturesMateriel.lus) { $0.objets }
            .filter { $0.archivee == archives }.map { $0.servi(par: installation) }
    }

    func historique(de objet: Int, dans installation: Installation) async throws -> [Detention] {
        try await Task.sleep(for: .milliseconds(250))
        return try modifierSimule(depuis: FixturesMateriel.lus) { $0.historiques[objet] ?? [] }
    }

    func ajouter(_ saisie: SaisieObjet, dans installation: Installation) async throws -> ObjetCommun {
        try await Task.sleep(for: .milliseconds(350))
        let perimetre = saisie.perimetreEnvoye ?? []
        let lieu = try MaterielSimule.lieu(perimetre)
        let instant = maintenant
        return try modifierSimule(depuis: FixturesMateriel.lus) { magasin in
            let prefixe = saisie.nature == .cle ? "C" : "M"
            // `_prochain_repere` du serveur : le PLUS GRAND numéro de la série, Archives comprises, plus un
            // — jamais le nombre de fiches (#932).
            let numeros = magasin.objets.compactMap { fiche -> Int? in
                guard fiche.repere.hasPrefix(prefixe + "-") else { return nil }
                let numero = fiche.repere.dropFirst(prefixe.count + 1)
                return numero.allSatisfy(\.isWholeNumber) ? Int(numero) : nil
            }
            let suivant = (numeros.max() ?? 0) + 1
            let repere = saisie.reperePropre ?? "\(prefixe)-\(suivant < 10 ? "0" : "")\(suivant)"
            guard !magasin.objets.contains(where: { $0.repere == repere }) else {
                throw MaterielSimule.conflit("Ce repère est déjà pris : choisissez-en un autre.")
            }
            let cree = ObjetCommun(
                id: (magasin.objets.map(\.id).max() ?? 0) + 1, nature: saisie.nature.rawValue, repere: repere,
                libelle: saisie.libellePropre, quantite: saisie.quantite, disponibles: saisie.quantite,
                rangement: saisie.rangementPropre, rangementLieu: lieu, rangementPerimetre: perimetre,
                note: saisie.notePropre, creeLe: instant)
            magasin.objets.append(cree)
            return cree
        }.servi(par: installation)
    }

    func corriger(_ objet: Int, _ correction: CorrectionObjet, dans installation: Installation) async throws
        -> ObjetCommun {
        try await Task.sleep(for: .milliseconds(300))
        let lieu = try correction.rangementPerimetre.map(MaterielSimule.lieu)
        return try changer(objet) { fiche, _ in
            if let libelle = correction.libelle { fiche.libelle = libelle }
            if let rangement = correction.rangement { fiche.rangement = rangement }
            if let perimetre = correction.rangementPerimetre, let lieu {
                fiche.rangementPerimetre = perimetre
                fiche.rangementLieu = lieu
            }
            if let repere = correction.repere { fiche.repere = repere }
            if let quantite = correction.quantite { fiche.quantite = quantite }
            switch correction.note {
            case .texte(let note): fiche.note = note
            case .effacee: fiche.note = nil
            case nil: break
            }
        }.servi(par: installation)
    }

    func archiver(_ objet: Int, _ archivee: Bool, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        try changer(objet, memeArchive: true) { fiche, _ in
            guard !archivee || fiche.sorties.isEmpty else {
                throw MaterielSimule.conflit("Un exemplaire est encore en main : faites-le rendre d'abord.")
            }
            fiche.archivee = archivee
        }
    }

    func supprimer(_ objet: Int, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(250))
        try modifierSimule(depuis: FixturesMateriel.lus) { magasin in
            guard magasin.objets.first(where: { $0.id == objet })?.archivee == true else {
                throw MaterielSimule.conflit("Archivez d'abord cette fiche : la suppression se fait aux Archives.")
            }
            magasin.objets.removeAll { $0.id == objet }
        }
    }

    func etiquettes(_ choix: ChoixEtiquettes, dans installation: Installation) async throws -> URL {
        try await document(0, nom: "etiquettes.pdf", dans: installation)
    }

    /// Une fiche changée comme le serveur la change, puis RENDUE comme il la rend : ce qu'il
    /// reste, l'état et la tournée recalculés ici, au faux serveur, et nulle part dans l'écran.
    /// La tournée se juge à l'horloge du service (`maintenant`), jamais au jour du poste (#942).
    @discardableResult
    func changer(
        _ objet: Int, memeArchive: Bool = false, _ geste: (inout ObjetCommun, inout [Detention]) throws -> Void
    ) throws -> ObjetCommun {
        let instant = maintenant
        return try modifierSimule(depuis: FixturesMateriel.lus) { magasin in
            guard let i = magasin.objets.firstIndex(where: { $0.id == objet }) else {
                throw ErreurService.depuisLecture(404)
            }
            guard memeArchive || !magasin.objets[i].archivee else {
                throw MaterielSimule.conflit("Cette fiche est aux Archives : ressortez-la d'abord.")
            }
            var revenus = magasin.historiques[objet] ?? []
            try geste(&magasin.objets[i], &revenus)
            magasin.historiques[objet] = revenus
            magasin.objets[i].servir(au: instant)
            return magasin.objets[i]
        }
    }
}

extension MaterielSimule {
    /// Le 409 du serveur : l'écran est en retard, sa phrase le dit.
    static func conflit(_ phrase: String) -> ErreurService { .refus(.init(phrase: phrase)) }

    /// `perimetre_badge` du serveur : le périmètre par défaut, ou aucun, se TAIT ; tout autre se nomme — du nom
    /// que le faux serveur donne à un lieu (`FixturesApercus`).
    static func lieu(_ codes: [String]) throws -> String {
        codes.isEmpty || codes == [FixturesApercus.codeParDefaut] ? "" : try FixturesApercus.lieu(codes)
    }
}

extension ObjetCommun {
    /// La fiche telle qu'une installation la sert : avant le contrat 4.56.0, ni le lieu ni le périmètre de
    /// son rangement (#934) — le faux serveur d'un contrat plus ancien se tait comme lui.
    func servi(par installation: Installation) -> ObjetCommun {
        guard !installation.sert(.rangementParPerimetre) else { return self }
        var ancienne = self
        ancienne.rangementLieu = ""
        ancienne.rangementPerimetre = []
        return ancienne
    }
}

extension ObjetCommun {
    /// `lecture.py` du serveur : ce qu'il reste, l'état en un mot, la tournée au bout d'un an —
    /// un an avant `instant`, l'horloge du faux serveur.
    fileprivate mutating func servir(au instant: Date) {
        disponibles = max(0, quantite - perdus - sorties.count)
        etat =
            (perdus >= quantite ? EtatObjet.introuvable
            : enPanne ? .enPanne : disponibles > 0 ? .disponible : .sorti).rawValue
        aVerifier = disponibles > 0 && (vuLe ?? creeLe) < instant.addingTimeInterval(-365 * 24 * 3600)
    }
}
#endif
