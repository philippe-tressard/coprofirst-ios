// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import OpenAPIRuntime

/// La montre compte ses pages vues (#456, serveur coprofirst#3195) : la cloche, sous le chemin
/// de son équivalent du site (`CheminDuSite.notifications`), `appareil=apple_watch`, avec le
/// jeton de la montre en porteur — comme la montre Wear OS (coprofirst-android#434). Le détail
/// d'une alerte n'est pas noté : aucune page du site ne lui correspond.
///
/// La montre ne sait ni la version servie ni le refus du compte : l'iPhone les lui dit à la
/// liaison (`LiaisonGardee.mesure`, `Installation.mesurableParLaMontre`), et c'est sa porte.
extension LiaisonGardee: DestinataireAudience {
    var mesurable: Bool { mesure }
}

/// La mesure par le client de la montre (`ClientDeLaMontre`) : le lot commun (`EnvoiAudience`).
/// Un refus (401 d'un jeton retiré, 403) reste à la mesure : il ne passe pas par `JetonRefuse`,
/// la liaison ne s'efface pas pour une page vue.
struct ServiceAudienceDeLaMontre: ServiceAudience {
    /// Le transport d'un test ; `nil` : la session éphémère.
    var transport: (any ClientTransport)?

    func envoyer(_ pages: [String], appareil: AppareilAudience, a liaison: LiaisonGardee) async throws {
        let client = ClientDeLaMontre.client(liaison, transport: transport)
        try await EnvoiAudience.poster(pages, appareil: appareil, par: client)
    }
}

extension MesureAudience where Destinataire == LiaisonGardee {
    /// La mesure de la montre : `apple_watch` — la cible le dit, il n'y a rien à lire au poignet.
    static func deLaMontre(service: (any ServiceAudience<LiaisonGardee>)?) -> MesureAudience<LiaisonGardee> {
        MesureAudience(service: service, appareil: .appleWatch)
    }
}
