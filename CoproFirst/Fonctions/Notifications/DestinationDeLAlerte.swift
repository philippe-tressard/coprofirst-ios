// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

extension Destination {
    /// L'écran de l'app qu'ouvre une alerte de la cloche (#809) : son `lien` servi, un chemin du
    /// site (`utils/liens.py` : `/tickets/34`, `/sondages/12`, `/espace-cs/reporting`…), lu par la
    /// lecture commune (`LienUniversel`). `nil` quand l'app n'a pas l'écran, ou sans lien.
    ///
    /// Une page du menu s'ouvre même si son élément n'a pas d'adresse dans l'app : `/sondages/12`
    /// mène aux Sondages, `/idees#idee-4` à la Boîte à idées. Ce qui n'est à aucune page (`/consignes`)
    /// ne s'ouvre pas dans Safari intégré : il ne partage pas la session de l'app, on y lirait la connexion.
    static func deLAlerte(_ alerte: NotificationRecue, dans installation: Installation) -> Destination? {
        duLien(alerte.lien, dans: installation)
    }

    /// Le même lien, que porte aussi une bannière touchée (`AlerteTouchee`).
    static func duLien(_ lien: String?, dans installation: Installation) -> Destination? {
        guard let lien, !lien.isEmpty,
            let url = URL(string: lien, relativeTo: installation.adresse)?.absoluteURL,
            // `//ailleurs.example` ou une adresse entière : jamais un autre hôte que la résidence.
            let lue = LienUniversel.destination(url), lue.adresse == installation.adresse
        else { return nil }
        switch lue.ecran {
        case .affaire, .page(_, .some, _, _): return lue
        // `/sondages` est la route de la Communauté entière : l'alerte, elle, parle des Sondages.
        case .page(_, nil, _, _): return Destination(adresse: lue.adresse, ecran: page(url) ?? lue.ecran)
        case .navigateur: return page(url).map { Destination(adresse: lue.adresse, ecran: $0) }
        case .accueil, .element, .notifications, .connexion: return nil
        }
    }

    /// `/espace-cs/reporting`, `/prestataires/contrats`, `/sondages/12` : la page du premier
    /// segment, puis son onglet et son sous-onglet (`/mon-lot/location/archives`, #872) s'ils sont
    /// de ceux du site (`OngletsDuSite`). Les rubriques de la
    /// Communauté ont leur route à la racine (`/idees`, `/annonces`) ; le Profil n'est pas une page du menu.
    private static func page(_ url: URL) -> Ecran? {
        let segments = url.path().split(separator: "/").map(String.init)
        guard let premier = segments.first else { return nil }
        if "/" + premier == CheminDuSite.profil { return .page(EntreeFixe.profil.rawValue) }
        if let rubrique = OngletCommunaute(rawValue: premier) {
            return .page(OngletCommunaute.page, onglet: rubrique.rawValue)
        }
        guard let id = LienUniversel.idDeLaPage(route: "/" + premier) else { return nil }
        let demande = segments.dropFirst().first
        let onglet = OngletsDuSite.parPage[id]?.first { $0.id == demande }
        let sous = segments.dropFirst(2).first.flatMap { demande in onglet?.sous.first { $0 == demande } }
        return .page(id, onglet: onglet?.id, sous: sous)
    }
}
