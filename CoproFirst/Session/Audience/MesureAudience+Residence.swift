// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La porte de l'iPhone : la résidence ouverte, par la session du compte (coprofirst#2726).
///
/// Rien ne se note — défaut FERMÉ :
/// - si le compte a coupé la mesure, ou si son choix n'est pas encore connu
///   (`ProfilResidence.mesureCoupee`, servi par GET /auth/me) : on ne collecte pas ce que le
///   serveur jetterait. Un compte qui n'a pas répondu à la question (#858), ou qui a dit
///   « Non, anonyme » (#871), envoie ses pages : le serveur les compte sans le compte ;
/// - si l'installation ne dit pas servir au moins le plancher (`version_contrat` absent,
///   illisible ou ancien) : une installation antérieure au contrat 1.31.0 ignorerait le
///   canal et compterait les vues de l'app comme celles du site. Le plancher le sert ;
///   la porte reste pourtant, comparée au plancher et non plus à 1.31.0 (#254), parce
///   qu'une version ILLISIBLE n'arrête pas la découverte (`exigerLePlancher`) : c'est
///   une porte de confidentialité, et elle reste fermée sur ce qu'on ne sait pas ;
/// - hors ligne, en consultation (#101) : `Parcours` ne donne aucune résidence, rien ne
///   partirait.
extension Installation: DestinataireAudience {
    var mesurable: Bool {
        guard sert(.plancher) else { return false }
        return profil?.mesureCoupee == false
    }
}

extension ServiceCoproFirst {
    var serviceAudience: (any ServiceAudience<Installation>)? { self as? any ServiceAudience<Installation> }
}

extension Installation {
    /// Ce que l'iPhone dit à la montre à la liaison (`MessageLiaison`, #456) : la résidence dit son
    /// contrat (la mesure par jeton d'appareil est au plancher depuis v3.133.14, #473), et aucun
    /// refus CONNU du compte — la montre ne sait ni l'un ni l'autre. Un refus pas encore lu (la
    /// liaison part à l'ouverture, avant `GET /auth/me`) ne ferme pas : le serveur l'applique,
    /// comme pour la TV. Un refus posé, lui, ferme dès l'iPhone.
    var mesurableParLaMontre: Bool { sert(.plancher) && profil?.mesureCoupee != true }
}
