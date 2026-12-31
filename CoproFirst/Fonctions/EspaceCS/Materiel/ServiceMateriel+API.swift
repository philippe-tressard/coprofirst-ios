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
            switch try await appeler({ try await client.getMaterielArchives() }) {
            case .ok(let ok): return try ok.body.json.map(ObjetCommun.init)
            case .unprocessableContent: throw ErreurService.inattendue(422)
            case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
            }
        }
        switch try await appeler({ try await client.getMateriel() }) {
        case .ok(let ok): return try ok.body.json.map(ObjetCommun.init)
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
        let sortie = try await appeler { try await client(installation.adresse).postMateriel(body: .json(corps)) }
        switch sortie {
        case .created(let cree): return ObjetCommun(try cree.body.json)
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
        // Une note vidée : le type généré tairait un `nil`, et le serveur la garderait.
        let nuls: [String: String?] = correction.note == .effacee ? ["note": nil] : [:]
        return try await modifier(objet, corps, nuls: nuls, dans: installation)
    }

    private func modifier(
        _ objet: Int, _ corps: Components.Schemas.ObjetModifie, nuls: [String: String?] = [:],
        dans installation: Installation
    ) async throws -> ObjetCommun {
        let sortie = try await CorpsEnvoye.completer(avec: nuls) {
            try await appeler {
                try await client(installation.adresse).patchMaterielObjetId(
                    path: .init(objetId: objet), body: .json(corps))
            }
        }
        switch sortie {
        case .ok(let ok): return ObjetCommun(try ok.body.json)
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
