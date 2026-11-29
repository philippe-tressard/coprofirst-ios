// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de Profil › Mes TV, repris du site (`MesTelevisions.svelte`, v3.131.0) : la vue
/// et les tests les lisent ici.
enum TextesTelevisions {
    static let section = "Mes appareils"
    static let titre = "Mes TV"
    static let symbole = "appletv"
    static let aide = """
        Votre Apple TV affiche vos alertes, le Fil et la Communauté, tels que vous les voyez dans \
        CoproFirst. Elle ne peut rien modifier, et reste en service tant qu'elle s'allume au moins \
        une fois par mois.
        """

    static let appairer = "Appairer une TV"
    static let aideCode = """
        Sur votre Apple TV, ouvrez l'application CoproFirst : elle affiche un code de huit lettres, \
        valable dix minutes. Saisissez-le ici.
        """
    static let code = "Code affiché par la TV"
    static let codeExemple = "BCDF-GHJK"
    static let nom = "Nom de la TV"
    static let nomExemple = "Salon"
    static let miseEnGarde = """
        Toute personne devant l'écran verra ce que vous voyez. N'appairez que la TV que vous avez \
        sous les yeux : un code transmis par quelqu'un d'autre lui ouvrirait votre compte en lecture.
        """

    static let vide = "Aucune TV appairée pour le moment."
    static let aucuneLecture = "Aucune lecture pour le moment"

    static let retirer = "Retirer"
    static let retirerTitre = "Retirer cette TV"
    static let retiree = "TV retirée"

    static func appairee(_ nom: String) -> String {
        "« \(nom) » est appairée : la TV reçoit son accès dans quelques secondes."
    }

    static func retirerMessage(_ tv: TelevisionDuCompte) -> String {
        """
        « \(tv.nom) » cessera aussitôt d'afficher vos alertes, le Fil et la Communauté. \
        Pour la remettre en service, il faudra l'appairer de nouveau.
        """
    }

    static func retirerLibelle(_ tv: TelevisionDuCompte) -> String { "Retirer la TV \(tv.nom)" }

    /// « Dernière lecture : 29 nov. 2026, 08:42 · appairée le 02/11/2026 ».
    static func lecture(_ tv: TelevisionDuCompte) -> String {
        let lu = tv.vuLe.map { "Dernière lecture : \(FormatsDuSite.dateHeure($0))" } ?? aucuneLecture
        return lu + Separateur.point + "appairée le \(FormatsDuSite.dateCourte(tv.creeLe))"
    }

    /// Le temps qu'une TV met à venir chercher son accès : elle interroge toutes les 5 s
    /// (`RELECTURE_APRES_APPAIRAGE_MS` du site). La liste se relit une fois après.
    static let relectureApresAppairage: Duration = .seconds(8)
}
