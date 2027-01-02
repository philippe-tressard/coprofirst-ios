// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// Les gestes d'un appui (#910), chacun par SA route générée. « Je prends » sans rien dire part
/// en `{}` : le serveur choisit l'exemplaire et le jour ; ce qui est devenu vrai se lit dans
/// l'objet qu'il rend. Toutes ces routes répondent de la même forme (`SortieDUnGeste`) : l'objet
/// se lit, et un refus dit sa phrase, à un seul endroit.
extension ServiceAPI {
    func agir(_ geste: GesteObjet, dans installation: Installation) async throws -> ObjetCommun {
        ObjetCommun(try await envoyer(geste, a: installation))
    }

    /// L'objet que rend la route du geste, tel que le client généré le lit ; un refus dit sa phrase.
    private func envoyer(
        _ geste: GesteObjet, a installation: Installation
    ) async throws -> Components.Schemas.ObjetRead {
        let client = client(installation.adresse)
        let lue: LectureDUnGeste
        switch geste {
        case .prendre(let objet, let de):
            lue = try await appeler {
                try await client.postMaterielObjetIdPrendre(
                    path: .init(objetId: objet), body: .json(.init(detentionId: de)))
            }.lue
        case .rendre(let sortie):
            lue = try await appeler {
                try await client.postMaterielPretsDetentionIdRendre(path: .init(detentionId: sortie))
            }.lue
        case .confier(let objet, let remise):
            lue = try await appeler {
                try await client.postMaterielObjetIdConfier(
                    path: .init(objetId: objet), body: .json(Self.corps(remise)))
            }.lue
        case .retour(let sortie, let retour):
            // `null` : garde permanente. Le type généré tairait ce `nil`, que le contrat exige.
            lue = try await CorpsEnvoye.completer(avec: retour.jour == nil ? ["retour_prevu": nil as String?] : [:]) {
                try await appeler {
                    try await client.patchMaterielPretsDetentionId(
                        path: .init(detentionId: sortie), body: .json(.init(retourPrevu: retour.jour)))
                }
            }.lue
        case .vu(let objet):
            lue = try await appeler { try await client.postMaterielObjetIdVu(path: .init(objetId: objet)) }.lue
        case .perdre(let objet, let sortie):
            lue = try await appeler {
                try await client.postMaterielObjetIdPerdre(
                    path: .init(objetId: objet), body: .json(.init(detentionId: sortie)))
            }.lue
        case .retrouver(let objet):
            lue = try await appeler {
                try await client.postMaterielObjetIdRetrouver(path: .init(objetId: objet))
            }.lue
        case .panne(let objet, let enPanne):
            lue = try await appeler {
                try await client.patchMaterielObjetId(
                    path: .init(objetId: objet), body: .json(.init(enPanne: enPanne)))
            }.lue
        case .consommer(let objet):
            lue = try await appeler { try await client.postMaterielObjetIdConsommer(path: .init(objetId: objet)) }.lue
        case .reapprovisionner(let objet, let nombre):
            lue = try await appeler {
                try await client.postMaterielObjetIdReapprovisionner(
                    path: .init(objetId: objet), body: .json(.init(nombre: nombre)))
            }.lue
        }
        return try await lue.objet { statut, reponse in await Self.refus(statut, reponse) }
    }

    private static func corps(_ remise: RemiseObjet) -> Components.Schemas.Remise {
        var corps = Components.Schemas.Remise(detentionId: remise.sortie)
        switch remise.retour {
        case .le(let jour): corps.retourPrevu = jour
        case .permanent: corps.sansRetour = true
        }
        switch remise.a {
        case .compte(let id): corps.utilisateurId = id
        case .prestataire(let id): corps.prestataireId = id
        case .exterieur(let saisie):
            let personne = saisie.envoyee
            corps.personneExterieure = .init(
                courriel: personne.courriel, fonction: personne.fonction, nom: personne.nom,
                telephone: personne.telephone)
        }
        return corps
    }
}

/// Ce que rend une route de geste, ramené à une forme : l'objet, le 422 du contrat, ou un refus.
enum LectureDUnGeste {
    case objet(() throws -> Components.Schemas.ObjetRead)
    case validation
    case refus(Int, UndocumentedPayload)

    /// L'objet devenu, ou l'erreur à lever : `refus` dit la phrase du serveur (`ServiceAPI.refus`).
    func objet(
        refus: (Int, UndocumentedPayload) async -> ErreurService
    ) async throws -> Components.Schemas.ObjetRead {
        switch self {
        case .objet(let lu): return try lu()
        case .validation: throw ErreurService.inattendue(422)
        case .refus(let statut, let reponse): throw await refus(statut, reponse)
        }
    }
}

protocol SortieDUnGeste {
    var lue: LectureDUnGeste { get }
}

extension Operations.PostMaterielObjetIdPrendre.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PostMaterielPretsDetentionIdRendre.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PostMaterielObjetIdConfier.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PatchMaterielPretsDetentionId.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PostMaterielObjetIdVu.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PostMaterielObjetIdPerdre.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PostMaterielObjetIdRetrouver.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PatchMaterielObjetId.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PostMaterielObjetIdConsommer.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
extension Operations.PostMaterielObjetIdReapprovisionner.Output: SortieDUnGeste {
    var lue: LectureDUnGeste {
        switch self {
        case .ok(let ok): .objet { try ok.body.json }
        case .unprocessableContent: .validation
        case .undocumented(let statut, let reponse): .refus(statut, reponse)
        }
    }
}
