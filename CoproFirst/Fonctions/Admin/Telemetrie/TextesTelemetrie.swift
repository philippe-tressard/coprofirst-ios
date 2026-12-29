// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les mots de « Télémétrie », repris du site (`OngletTelemetrie.svelte`,
/// `FrequentationTelemetrie.svelte`, `TopPages.svelte`, `CanauxAcces.svelte`).
enum TextesTelemetrie {
    static var chargement: String { Langue.texte("Chargement des statistiques…") }
    static var erreur: String { Langue.texte("Impossible d’afficher les statistiques") }
    static var vide: String { Langue.texte("Aucune donnée de télémétrie") }
    static var videMessage: String { Langue.texte("Les données apparaîtront après les premières visites.") }
    static var sansGestionnaire: String { Langue.texte("Sans le gestionnaire du site") }
    static var aucunGestionnaire: String {
        Langue.texte("""
            Aucun gestionnaire du site n’est désigné (Copropriété › Fonctionnement) : le filtre « sans le \
            gestionnaire du site » n’a donc rien à écarter.
            """)
    }
    /// `avecAcces` : la résidence sert la répartition par accès (contrat 1.31.0), que le
    /// filtre écarte aussi. Deux phrases entières, avec ou sans la répartition ; la date de
    /// la bascule, une phrase de plus.
    static func filtreApplique(jusquAu: String?, avecAcces: Bool = false) -> String {
        let base =
            avecAcces
            ? Langue.texte("""
                Les vues du gestionnaire du site sont écartées des indicateurs, du graphe, de la répartition par \
                accès, des pages, des utilisateurs, de « Qui vient » et des arrivées par notification. Les erreurs, \
                les gestes et les durées d’affichage, sans compte, ne changent pas.
                """)
            : Langue.texte("""
                Les vues du gestionnaire du site sont écartées des indicateurs, du graphe, des pages, des \
                utilisateurs, de « Qui vient » et des arrivées par notification. Les erreurs, les gestes et les \
                durées d’affichage, sans compte, ne changent pas.
                """)
        guard let jusquAu else { return base }
        let date = FormatsDuSite.date(jusquAu)
        return base + " "
            + Langue.texte(
                "Jusqu’au \(date), les agrégats ne distinguaient pas le gestionnaire : ses vues y restent comptées.")
    }
    static var pagesVues: String { Langue.texte("Pages les plus vues") }
    static var acces: String { Langue.texte("Accès : site ou application") }
    static var unSeulAcces: String {
        Langue.texte("L’application ne compte ses pages vues que depuis la version qui les envoie.")
    }
    static var utilisateursParAcces: String {
        Langue.texte("""
            Un utilisateur qui passe par le site et par l’application compte dans les deux lignes : les \
            utilisateurs ne s’additionnent pas.
            """)
    }

    /// « 37 vues · 25 % » : la part servie, jamais recalculée.
    static func vuesEtPart(_ canal: PartCanal) -> String {
        let (vues, part) = (FormatsDuSite.nombre(canal.vues), FormatsDuSite.nombre(canal.part))
        return Langue.texte("\(vues) vues\(Separateur.point)\(part) %")
    }

    /// Les comptes venus par ce canal ; « — » quand le serveur ne les connaît pas.
    static func utilisateurs(_ canal: PartCanal) -> String {
        canal.visiteurs.map { utilisateurs($0) } ?? "—"
    }

    /// Le pied du bloc : un seul canal, ou des utilisateurs qui ne s'additionnent pas.
    static func piedAcces(_ canaux: [PartCanal]) -> String? {
        if canaux.count == 1, let seul = canaux.first {
            return Langue.texte("Toutes les vues de la période viennent de : \(seul.libelle).") + " " + unSeulAcces
        }
        return canaux.contains { $0.visiteurs != nil } ? utilisateursParAcces : nil
    }

    /// L'accès d'une page du palmarès : « Site web 12 · App iPhone 3 ».
    static func accesDe(_ page: TableauTelemetrie.PageVue) -> String {
        page.canaux.map { "\($0.libelle)\u{00A0}\(FormatsDuSite.nombre($0.vues))" }.joined(separator: Separateur.point)
    }
    static var utilisateursActifs: String { Langue.texte("Utilisateurs actifs") }
    static var periode: String { Langue.texte("Période") }
    static var vuesAxe: String { Langue.texte("Vues") }
    static var surLeSite: String {
        Langue.texte("""
            Les erreurs vues par les résidents, « Qui vient », le retour des comptes, les gestes aboutis, les \
            arrivées par notification et les durées d’affichage se consultent sur le site.
            """)
    }

    static func vue(_ portee: PorteeTelemetrie) -> String {
        switch portee {
        case .jour: Langue.texte("Jour")
        case .mois: Langue.texte("Mois (30 j)")
        case .annee: Langue.texte("Année (12 mois)")
        case .total: Langue.texte("Total (10 ans)")
        }
    }

    static func vuesEtUniques(_ total: Int, _ uniques: Int) -> String {
        let (total, uniques) = (FormatsDuSite.nombre(total), FormatsDuSite.nombre(uniques))
        return Langue.texte("\(total) vues\(Separateur.point)\(uniques) uniques")
    }

    /// En Année et en Total, les utilisateurs d'une page additionnent ceux de chaque jour (coprofirst#4263,
    /// #869) : ce sont des cumuls, pas des personnes — le mot et la phrase du site.
    static func cumule(_ portee: PorteeTelemetrie) -> Bool { portee == .annee || portee == .total }

    static func vuesEtCumules(_ total: Int, _ cumules: Int) -> String {
        let (total, cumules) = (FormatsDuSite.nombre(total), FormatsDuSite.nombre(cumules))
        return Langue.texte("\(total) vues\(Separateur.point)Utilisateurs cumulés : \(cumules)")
    }

    static var explicationDesCumules: String {
        Langue.texte(
            """
            Une personne compte une fois par jour où elle a ouvert la page, et ces jours s’additionnent : venue dix \
            jours, elle compte pour dix.
            """)
    }

    static func vuesEtPages(_ total: Int, _ pages: Int) -> String {
        let (total, pages) = (FormatsDuSite.nombre(total), FormatsDuSite.nombre(pages))
        return Langue.texte("\(total) vues\(Separateur.point)\(pages) pages")
    }

    static func derniereConnexion(_ date: String) -> String { Langue.texte("Dernière connexion : \(date)") }

    /// L'étiquette d'un bâton sous le graphe : l'heure servie (« 18h »), le numéro du
    /// jour (« MM-JJ » → « 4 »), le mois court (« AAAA-MM » → « nov. »), l'année.
    static func etiquette(_ label: String, _ portee: PorteeTelemetrie) -> String {
        let morceaux = label.split(separator: "-").compactMap { Int($0) }
        switch portee {
        case .mois where morceaux.count == 2: return String(morceaux[1])
        case .annee where morceaux.count == 2: return FormatsDuSite.moisCourt(morceaux[1])
        default: return label
        }
    }

    /// Le même bâton, en entier, pour VoiceOver : « 4 nov. », « novembre 2026 ».
    static func libelle(_ label: String, _ portee: PorteeTelemetrie) -> String {
        let morceaux = label.split(separator: "-").compactMap { Int($0) }
        switch portee {
        case .mois where morceaux.count == 2: return "\(morceaux[1]) \(FormatsDuSite.moisCourt(morceaux[0]))"
        case .annee: return FormatsDuSite.moisAnnee(label)
        default: return label
        }
    }

    static func valeur(_ baton: TableauTelemetrie.Baton) -> String {
        let vues = FormatsDuSite.nombre(baton.total)
        guard let uniques = baton.uniques.map({ FormatsDuSite.nombre($0) }) else { return Langue.texte("\(vues) vues") }
        return Langue.texte("\(vues) vues, \(uniques) uniques")
    }

    /// Les nombres clés que la vue sert, dans l'ordre du site, chacun avec son libellé.
    static func indicateurs(
        _ kpi: TableauTelemetrie.Indicateurs, _ portee: PorteeTelemetrie
    ) -> [(valeur: String, libelle: String)] {
        var liste: [(String, String)] = [(FormatsDuSite.nombre(kpi.vues ?? 0), vuesDe(portee))]
        if let utilisateurs = kpi.utilisateurs {
            liste.append(
                (
                    FormatsDuSite.nombre(utilisateurs),
                    portee == .jour
                        ? Langue.texte("Utilisateurs actifs aujourd'hui") : Langue.texte("Utilisateurs uniques (pic)")
                ))
        }
        liste.append((FormatsDuSite.nombre(kpi.pages ?? 0), Langue.texte("Pages distinctes visitées")))
        if let heure = kpi.heurePointe { liste.append((heure, Langue.texte("Heure de pointe"))) }
        let moyennes: [(Double?, String)] = [
            (kpi.moyVuesUtilisateur, Langue.texte("Moy. vues / utilisateur")),
            (kpi.moyVuesJour, Langue.texte("Moy. vues / jour")),
            (kpi.moyUtilisateursJour, Langue.texte("Moy. utilisateurs / jour")),
            (kpi.moisActifs.map(Double.init), Langue.texte("Mois avec activité")),
            (kpi.moyVuesMois, Langue.texte("Moy. vues / mois")),
            (kpi.anneesActives.map(Double.init), Langue.texte("Années avec activité")),
            (kpi.moyVuesAn, Langue.texte("Moy. vues / an")),
        ]
        liste += moyennes.compactMap { valeur, libelle in valeur.map { (FormatsDuSite.nombre($0), libelle) } }
        if let record = kpi.recordJour {
            let jour = FormatsDuSite.date(record.jour)
            liste.append((utilisateurs(record.uniques), Langue.texte("Record jour\(Separateur.tiret)\(jour)")))
        }
        if let record = kpi.recordMois {
            let mois = FormatsDuSite.moisAnnee(record.mois)
            liste.append((utilisateurs(record.uniques), Langue.texte("Record mois\(Separateur.tiret)\(mois)")))
        }
        return liste.map { (valeur: $0.0, libelle: $0.1) }
    }

    private static func utilisateurs(_ nombre: Int) -> String {
        let nombre = FormatsDuSite.nombre(nombre)
        return Langue.texte("\(nombre) utilisateurs")
    }

    private static func vuesDe(_ portee: PorteeTelemetrie) -> String {
        switch portee {
        case .jour: Langue.texte("Pages vues aujourd'hui")
        case .mois: Langue.texte("Pages vues (30 j)")
        case .annee: Langue.texte("Pages vues (12 mois)")
        case .total: Langue.texte("Pages vues (total)")
        }
    }
}
