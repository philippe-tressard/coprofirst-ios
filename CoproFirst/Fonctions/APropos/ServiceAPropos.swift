// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La clé d'un texte légal de la résidence, au serveur.
enum CleLegale: String, Sendable {
    case mentions = "mentions_legales"
    case confidentialite = "politique_confidentialite"
}

/// Un texte légal tel que le serveur le sert (`PageLegale.svelte`, coprofirst#3303) : en HTML,
/// rempli de l'identité de la copropriété, dans la langue de l'interface si sa traduction est
/// publiée, sinon en français. L'avis qui le dit et le libellé du lien vers la version qui fait
/// foi sont SERVIS : l'app ne les écrit pas.
struct TexteLegal: Hashable, Sendable {
    var html: String
    /// La langue du texte (`fr`, `en`), pas celle de l'interface.
    var langue: String
    var avis: String?
    var lienQuiFaitFoi: String?
    var faitFoi = Langue.fr.rawValue

    /// L'ancienne lecture (GET /config/legal) : le français, sans avis. Vide : rien à montrer.
    init?(francais html: String?) {
        guard let html = html?.nulSiVide else { return nil }
        self.html = html
        langue = Langue.fr.rawValue
    }

    /// La réponse par langue (GET /config/legal/{cle}).
    init?(_ servi: Components.Schemas.TexteLegalServi) {
        guard let html = servi.html.nulSiVide else { return nil }
        self.html = html
        langue = servi.langue
        avis = servi.avis?.nulSiVide
        lienQuiFaitFoi = servi.lienVersionQuiFaitFoi?.nulSiVide
        faitFoi = servi.faitFoi ?? Langue.fr.rawValue
    }
}

/// Ce que l'écran « À propos » lit de la résidence ouverte : la mention de son pied de page
/// (`CLES_PIED` de GET /config) et ses deux textes légaux, déjà remplis par le serveur avec
/// l'identité de la copropriété.
struct AProposResidence: Hashable, Sendable {
    /// L'année de création que l'administration a réglée (« © 2025–2026 »), si elle l'a fait.
    var anneeDebut: Int?
    /// Le texte libre du pied de page, s'il y en a un.
    var texte: String?
    var mentionsLegales: TexteLegal?
    var confidentialite: TexteLegal?

    /// `mentionAnnee` du site : « © 2026 », ou « © 2025–2026 » quand la création est antérieure.
    static func mentionAnnee(debut: Int?, courante: Int) -> String {
        if let debut, debut < courante { return "© \(debut)–\(courante)" }
        return "© \(courante)"
    }

    /// Les réponses publiques, lues telles que le serveur les sert.
    init(config: [String: String], mentions: TexteLegal?, confidentialite: TexteLegal?) {
        anneeDebut = config[TextesDuPied.cleAnneeDebut].flatMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        texte = config[TextesDuPied.cleTexte].flatMap { $0.trimmingCharacters(in: .whitespaces).nulSiVide }
        mentionsLegales = mentions
        self.confidentialite = confidentialite
    }
}

/// GET /config et GET /config/legal/{cle} : des routes publiques, lues ensemble.
protocol ServiceAPropos: Sendable {
    func aPropos(_ installation: Installation, langue: String) async throws -> AProposResidence
    /// Un texte légal dans cette langue ; `nil` : la résidence ne l'a pas publié.
    func texteLegal(_ cle: CleLegale, langue: String, dans installation: Installation) async throws -> TexteLegal?
}

extension Parcours {
    /// Les deux réalisations s'y conforment (`AProposTests` le vérifie).
    var serviceAPropos: any ServiceAPropos {
        // swiftlint:disable:next force_cast
        service as! any ServiceAPropos
    }
}

extension ServiceAPI: ServiceAPropos {
    func aPropos(_ installation: Installation, langue: String) async throws -> AProposResidence {
        async let config = configPublique(installation)
        async let mentions = texteLegal(.mentions, langue: langue, dans: installation)
        async let confidentialite = texteLegal(.confidentialite, langue: langue, dans: installation)
        return try await AProposResidence(config: config, mentions: mentions, confidentialite: confidentialite)
    }

    /// Une installation qui ne sert pas la page par langue (404) donne le texte français de
    /// l'ancienne route, sans avis. Hors ligne, aucune des deux n'est gardée sur l'appareil :
    /// il n'y a rien à quoi se replier.
    func texteLegal(_ cle: CleLegale, langue: String, dans installation: Installation) async throws -> TexteLegal? {
        let sortie = try await appeler {
            try await client(installation.adresse)
                .getConfigLegalCle(path: .init(cle: cle.rawValue), query: .init(langue: langue))
        }
        switch sortie {
        case .ok(let ok): return try TexteLegal(ok.body.json)
        case .unprocessableContent: throw ErreurService.depuisLecture(422)
        case .undocumented(404, _): return try await ancienTexte(cle, dans: installation)
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func ancienTexte(_ cle: CleLegale, dans installation: Installation) async throws -> TexteLegal? {
        let sortie = try await appeler { try await client(installation.adresse).getConfigLegal() }
        switch sortie {
        case .ok(let ok): return try TexteLegal(francais: ok.body.json.additionalProperties[cle.rawValue])
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }

    private func configPublique(_ installation: Installation) async throws -> [String: String] {
        let sortie = try await appeler { try await client(installation.adresse).getConfig() }
        switch sortie {
        case .ok(let ok): return try ok.body.json.additionalProperties
        case .undocumented(let statut, _): throw ErreurService.depuisLecture(statut)
        }
    }
}

#if DEBUG
extension ServiceSimule: ServiceAPropos {
    func aPropos(_ installation: Installation, langue: String) async throws -> AProposResidence {
        try await Task.sleep(for: .milliseconds(250))
        return try await AProposResidence(
            config: [TextesDuPied.cleAnneeDebut: "2025"],
            mentions: texteLegal(.mentions, langue: langue, dans: installation),
            confidentialite: texteLegal(.confidentialite, langue: langue, dans: installation))
    }

    func texteLegal(_ cle: CleLegale, langue: String, dans installation: Installation) async throws -> TexteLegal? {
        try FixturesAPropos.texteLu(cle, langue: langue)
    }
}
#endif
