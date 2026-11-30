// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// À qui part la mesure d'audience (#456) : une installation, et la porte de CETTE cible —
/// l'iPhone, la résidence ouverte par sa session (`Installation`) ; la TV d'un compte et la
/// montre, leur appairage, avec le jeton de l'appareil.
protocol DestinataireAudience: Sendable {
    /// L'installation qui reçoit le lot ; deux destinataires de même adresse sont le même.
    var adresse: URL { get }
    /// Le destinataire accepte-t-il la mesure de ce compte, par ce canal ? Défaut FERMÉ : ce
    /// qu'on ne sait pas vaut `false`.
    var mesurable: Bool { get }
}

/// Ce que la mesure d'audience demande à une installation (coprofirst#2726) : poster un
/// lot de pages vues, POST /telemetry/collect, en déclarant le canal de l'app et la classe de
/// l'appareil (#229), par le moyen d'authentification du destinataire (#456) : la session de
/// l'iPhone (`ServiceAPI`), le jeton de la TV ou de la montre. Le lot, lui, s'écrit une fois
/// (`EnvoiAudience`).
protocol ServiceAudience<Destinataire>: Sendable {
    associatedtype Destinataire: DestinataireAudience
    /// Un lot de pages vues — au plus `LimitesAudience.evenementsParLot`, chacune de
    /// `LimitesAudience.page` caractères au plus : au-delà, le serveur refuse le lot entier.
    func envoyer(_ pages: [String], appareil: AppareilAudience, a destinataire: Destinataire) async throws
}
