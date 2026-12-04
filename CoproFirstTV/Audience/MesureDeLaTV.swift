// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// La TV d'un compte compte ses pages vues (#456, serveur coprofirst#3195) : le Fil, sous le
/// chemin de son équivalent du site (`CheminDuSite.fil`), `appareil=apple_tv`, avec le jeton
/// de la TV en porteur. Le lot est rattaché au compte de la TV, et le refus posé au profil y
/// vaut — côté serveur : la TV ne lit pas `/auth/me` (sa portée le refuse).
///
/// JAMAIS l'écran de hall : sa portée (`ecran`) n'a pas de compte, le serveur refuse son lot
/// (403). La porte se lit sur la PORTÉE gardée, comme ce que la diffusion montre
/// (`HallTV.diffusion`), et sur une résidence qui dit son contrat (la mesure par jeton est au
/// plancher depuis v3.133.14, #473) : un contrat absent n'envoie rien, défaut FERMÉ.
extension MemoireEcran.Appairage: DestinataireAudience {
    var adresse: URL { residence.adresse }

    var mesurable: Bool { portee == .tv && residence.sert(.plancher) }
}

/// La mesure par le client de la TV : le lot commun (`EnvoiAudience`), le jeton en porteur sur
/// la session éphémère des lectures du compte. Un refus (401 d'un jeton retiré, 403) reste à
/// la mesure : il ne passe pas par `retirer()`, la TV ne se désappaire pas pour une page vue.
extension ServiceEcranAPI: ServiceAudience {
    func envoyer(_ pages: [String], appareil: AppareilAudience, a appairage: MemoireEcran.Appairage) async throws {
        let porteur = client(appairage.adresse, jeton: appairage.jeton)
        try await EnvoiAudience.poster(pages, appareil: appareil, par: porteur)
    }
}
