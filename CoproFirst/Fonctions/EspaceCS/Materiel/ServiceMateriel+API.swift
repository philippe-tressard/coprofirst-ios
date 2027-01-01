// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// « Matériel & clés » par le client GÉNÉRÉ (#910) : routes greffées au-dessus du plancher
/// (`AU_DESSUS_DU_PLANCHER`, porte `materielEtCles`). Un refus d'un geste — le 409 d'un écran
/// en retard, le 403 d'une suppression — se dit avec la phrase du serveur.
extension ServiceAPI: ServiceMateriel {
    func objets(_ installation: Installation, archives: Bool) async throws -> [ObjetCommun] {
        let client = client(installation.adresse)
        if archives {
            let (sortie, corps) = try await appeler {
                try await CorpsServi.garder { try await client.getMaterielArchives() }
            }
            switch sortie {
            case .ok(let ok): return try Self.fiches(ok.body.json, corps)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
        let (sortie, corps) = try await appeler { try await CorpsServi.garder { try await client.getMateriel() } }
        switch sortie {
        case .ok(let ok): return try Self.fiches(ok.body.json, corps)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func historique(de objet: Int, dans installation: Installation) async throws -> [Detention] {
        let sortie = try await appeler {
            try await client(installation.adresse).getMaterielObjetIdHistorique(path: .init(objetId: objet))
        }
        switch sortie {
        case .ok(let ok): return try ok.body.json.map(Detention.init)
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    func ajouter(_ saisie: SaisieObjet, dans installation: Installation) async throws -> ObjetCommun {
        let corps = Components.Schemas.ObjetCree(
            libelle: saisie.libellePropre, nature: saisie.nature.creee, note: saisie.notePropre,
            quantite: saisie.quantite, rangement: saisie.rangementPropre, repere: saisie.reperePropre)
        let ajouts = AjoutsDeFiche(rangementPerimetre: Self.perimetre(saisie.perimetreEnvoye, a: installation))
        let (sortie, servi) = try await CorpsEnvoye.completer(avec: ajouts) {
            try await appeler {
                try await CorpsServi.garder { try await client(installation.adresse).postMateriel(body: .json(corps)) }
            }
        }
        switch sortie {
        case .created(let cree): return ObjetCommun(try cree.body.json, servi: RangementsServis(corps: servi))
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func corriger(_ objet: Int, _ correction: CorrectionObjet, dans installation: Installation) async throws
        -> ObjetCommun {
        var corps = Components.Schemas.ObjetModifie(
            libelle: correction.libelle, quantite: correction.quantite, rangement: correction.rangement,
            repere: correction.repere)
        if case .texte(let note) = correction.note { corps.note = note }
        let ajouts = AjoutsDeFiche(
            noteEffacee: correction.note == .effacee,
            rangementPerimetre: Self.perimetre(correction.rangementPerimetre, a: installation))
        return try await modifier(objet, corps, ajouts: ajouts, dans: installation)
    }

    private func modifier(
        _ objet: Int, _ corps: Components.Schemas.ObjetModifie, ajouts: AjoutsDeFiche,
        dans installation: Installation
    ) async throws -> ObjetCommun {
        let (sortie, servi) = try await CorpsEnvoye.completer(avec: ajouts) {
            try await appeler {
                try await CorpsServi.garder {
                    try await client(installation.adresse).patchMaterielObjetId(
                        path: .init(objetId: objet), body: .json(corps))
                }
            }
        }
        switch sortie {
        case .ok(let ok): return ObjetCommun(try ok.body.json, servi: RangementsServis(corps: servi))
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func archiver(_ objet: Int, _ archivee: Bool, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).patchMaterielObjetIdArchivage(
                path: .init(objetId: objet), body: .json(.init(archivee: archivee)))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func supprimer(_ objet: Int, dans installation: Installation) async throws {
        let sortie = try await appeler {
            try await client(installation.adresse).deleteMaterielObjetId(path: .init(objetId: objet))
        }
        switch sortie {
        case .noContent: return
        case .unprocessableContent: throw ErreurService.inattendue(422)
        case .undocumented(let statut, let reponse): throw await Self.refus(statut, reponse)
        }
    }

    func etiquettes(_ choix: ChoixEtiquettes, dans installation: Installation) async throws -> URL {
        let client = client(installation.adresse)
        var requete = Operations.GetMaterielEtiquettesPdf.Input.Query()
        switch choix {
        case .objet(let id): requete.objetId = id
        case .nature(let nature): requete.nature = nature.etiquetee
        case .toutes: break
        }
        return try await Self.fichierServi(nom: "etiquettes.pdf", defaut: "etiquettes.pdf") {
            let sortie = try await client.getMaterielEtiquettesPdf(query: requete)
            // Le 409 d'une adresse publique non réglée porte sa phrase : elle se montre.
            if case .undocumented(let statut, let reponse) = sortie { throw await Self.refus(statut, reponse) }
        }
    }
}

extension ServiceAPI {
    /// Les fiches d'une liste, chacune avec ce que le corps servi dit de son rangement.
    fileprivate static func fiches(_ lues: [Components.Schemas.ObjetRead], _ corps: Data?) -> [ObjetCommun] {
        let servi = RangementsServis(corps: corps)
        return lues.map { ObjetCommun($0, servi: servi) }
    }

    /// Le périmètre du rangement ne part qu'à une installation qui le lit (`.rangementParPerimetre`).
    fileprivate static func perimetre(_ codes: [String]?, a installation: Installation) -> [String]? {
        installation.sert(.rangementParPerimetre) ? codes : nil
    }
}

/// Ce que le type généré d'une fiche envoyée ne sait pas dire, ajouté à son corps en UN objet (`CorpsEnvoye`) :
/// la note EFFACÉE — un `null` explicite, que le type généré tairait et que le serveur garderait —, et le
/// périmètre du rangement, que le contrat du client n'a pas (4.56.0, #934). Rien de donné : `{}`.
struct AjoutsDeFiche: Encodable, Sendable {
    var noteEffacee = false
    var rangementPerimetre: [String]?

    private enum Cles: String, CodingKey {
        case note, rangementPerimetre
    }

    func encode(to encodeur: any Encoder) throws {
        var champs = encodeur.container(keyedBy: Cles.self)
        if noteEffacee { try champs.encodeNil(forKey: .note) }
        try champs.encodeIfPresent(rangementPerimetre, forKey: .rangementPerimetre)
    }
}

/// Le type tel qu'il s'ENVOIE, par un `switch` sans défaut : un type que l'app apprend est une ligne
/// de plus ici, que le compilateur demande — jamais un repli sur « matériel ».
extension NatureObjet {
    fileprivate var creee: Components.Schemas.ObjetCree.NaturePayload {
        switch self {
        case .cle: .cle
        case .materiel: .materiel
        }
    }

    fileprivate var etiquetee: Operations.GetMaterielEtiquettesPdf.Input.Query.NaturePayload {
        switch self {
        case .cle: .cle
        case .materiel: .materiel
        }
    }
}
