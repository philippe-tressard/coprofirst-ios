// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Le contenu inventé que l'interface montre HORS de toute simulation : l'illustration
/// d'« En savoir plus » et la forme des squelettes pendant un chargement. Compilé dans
/// tous les builds — rien n'y vient d'une personne ni d'une adresse réelle. Le service
/// simulé (`ServiceSimule`, Debug seul, #84) le sert aussi : une seule source.
enum Apercu {
    /// Le fil inventé : trois jours, toutes les natures, une urgence.
    static let fil = filInvente(.appareil)

    /// Le « maintenant » et le calendrier d'où se datent le fil inventé et ses échéances :
    /// l'heure de l'appareil et le calendrier du fil (Paris, #522), sauf pour un test qui fixe
    /// l'heure et le fuseau (#316). Une seule horloge : la publication et l'échéance ne peuvent
    /// pas se dater de deux façons.
    struct Horloge {
        let maintenant: Date
        let calendrier: Calendar

        static var appareil: Horloge { Horloge(maintenant: .now, calendrier: Chronologie.calendrier) }

        /// `jours` jours après aujourd'hui (avant, s'il est négatif), à `heure` heures.
        func le(_ jours: Int, a heure: Int) -> Date {
            let aujourdhui = calendrier.startOfDay(for: maintenant)
            let jour = calendrier.date(byAdding: .day, value: jours, to: aujourdhui) ?? aujourdhui
            return calendrier.date(byAdding: .hour, value: heure, to: jour) ?? jour
        }
    }

    /// L'aperçu d'« En savoir plus » (#592) : les trois premières cartes du fil inventé, dans la
    /// langue de l'interface, comme la vitrine qu'il illustre (`TextesApercu`).
    static func filDeLaVitrine(_ langue: Langue = Langue.courante, horloge: Horloge = .appareil) -> [ElementDuFil] {
        premieres(horloge, TextesApercu.de(langue))
    }

    /// Les trois premières cartes, dans les textes `t` : une seule écriture pour le fil inventé
    /// (en français) et l'aperçu de la vitrine (dans sa langue).
    private static func premieres(_ horloge: Horloge, _ t: TextesApercu) -> [ElementDuFil] {
        func le(_ jours: Int, _ heure: Int) -> Date { horloge.le(-jours, a: heure) }
        return [
            element(
                "41", "ticket_ouvert", le(0, 9), t.fuite, t.fuiteDetail, badges: ["urgent"],
                meConcerne: true, registre: .urgent,
                cible: .affaire(id: 41), meta: piecesDe41(t.parking)),
            element(
                "12", "publication", le(0, 8), t.coupure, t.coupureDetail, registre: .epingle, cible: .affaire(id: 12),
                meta: metaAffaire(
                    horloge, dans: 2, etat: "a_venir", libelle: t.dans2Jours, natures: ["actualite", "calendrier"])),
            element(
                "44", "ticket_mis_a_jour", le(0, 7), t.ramonage, t.ramonageDetail, cible: .affaire(id: 44),
                meta: metaAffaire(
                    horloge, dans: 0, etat: "jour_j", libelle: t.jourJ, lecture: t.lectureCopros, lieu: t.batimentB,
                    suites: 1)),
        ]
    }

    /// La reprise du dossier 38, en stand-by (#879) : toujours à venir, comme le serveur la sert — le même
    /// jour au Fil, dans la liste et sur la fiche.
    static func repriseServie(_ horloge: Horloge = .appareil) -> String {
        FormatsDuSite.jourISO(horloge.le(18, a: 12))
    }

    /// Le fil inventé, daté par cette horloge.
    static func filInvente(_ horloge: Horloge) -> [ElementDuFil] {
        func le(_ jours: Int, _ heure: Int) -> Date { horloge.le(-jours, a: heure) }
        return premieres(horloge, .francais) + [
            element(
                "3", "sondage_ouvert", le(1, 18), "Quel jour pour la fête des voisins ?",
                "Trois dates proposées, réponses jusqu'à vendredi.", cible: .sondage(id: 3)),
            element(
                "7", "document", le(1, 11), "Procès-verbal de l'assemblée générale",
                "Ajouté dans Documents › Assemblées.", cible: .document(id: 7, nom: "proces-verbal-ag.pdf")),
            element(
                "2", "point_conseil", le(2, 17), "Point avec le syndic",
                "Ordre du jour : ascenseur, ravalement, contrat d'entretien.", registre: .epingle,
                cible: .resume(lien: nil),
                meta: #"{"fichiers_urls": ["/uploads/evenements/ordre-du-jour.pdf"]}"#),
            element(
                "38", "ticket_mis_a_jour", le(2, 10), "Ravalement de la façade côté rue",
                "Le devis retenu sera présenté au conseil syndical.", meConcerne: true, cible: .affaire(id: 38),
                meta: metaAffaire(
                    horloge, dans: 8, jusquA: 10, etat: "a_venir", libelle: "J-8", suites: 12,
                    standBy: repriseServie(horloge))),
            element(
                "45", "ticket_mis_a_jour", le(3, 16), "Contrôle annuel de l'ascenseur",
                "Le rapport du contrôleur est attendu.", cible: .affaire(id: 45),
                meta: metaAffaire(horloge, dans: -3, etat: "passee", libelle: "Passé", suites: 0)),
            element(
                "31", "ticket_resolu", le(4, 15), "Portail du garage remis en service",
                "La carte électronique a été remplacée.", cible: .affaire(id: 31),
                meta: metaAffaire(horloge, dans: -4, etat: "close", libelle: nil)),
        ]
    }

    // Le constructeur des éléments inventés : un paramètre par champ du fil.
    // swiftlint:disable:next function_parameter_count
    private static func element(
        _ id: String, _ type: String, _ date: Date, _ titre: String, _ detail: String?,
        badges: [String] = [], meConcerne: Bool = false, registre: RegistreDuFil = .fil, cible: CibleDuFil,
        meta: String? = nil
    ) -> ElementDuFil {
        var element = ElementDuFil(
            id: "\(type):\(id)", type: type, date: date, titre: titre, detail: detail, badges: badges,
            meConcerne: meConcerne, cible: cible, echeance: meta.flatMap(EcheanceDuFil.init(metaJSON:)))
        element.registre = registre
        element.poser(meta.flatMap(MetaDuFil.init(json:)))
        return element
    }

    /// Le fil inventé d'une période (`GET /flux?du=&au=`, #277), rangé comme le serveur le
    /// range (coprofirst#2834) : une carte à son échéance si elle en a une, à sa publication
    /// sinon ; par jour, puis par heure. Seule la PÉRIODE simulée compose ce rangement —
    /// aucun écran ne le recalcule.
    static func filDeLaPeriode(_ periode: ClosedRange<Date>, dans fil: [ElementDuFil] = fil) -> [ElementDuFil] {
        let du = FormatsDuSite.jourISO(periode.lowerBound)
        let au = FormatsDuSite.jourISO(periode.upperBound)
        return fil.compactMap { element -> (ElementDuFil, Date)? in
            let instant = element.echeance.flatMap { FormatsDuSite.lire($0.debut) } ?? element.date
            var range = element
            range.jourServi = FormatsDuSite.jourISO(instant)
            guard let jour = range.jourServi, du <= jour, jour <= au else { return nil }
            return (range, instant)
        }
        .sorted { $0.1 < $1.1 }
        .map(\.0)
    }

    /// `meta` de l'affaire 41 : sa nature, ses trois suites (coprofirst#3853), ses quatre photos
    /// et son devis (`meta.photos_urls`, `meta.fichiers_urls`), comme le serveur les sert.
    private static func piecesDe41(_ parking: String) -> String {
        #"{"affaire": {"natures": ["activite"], "urgente": true, "nombre_suites": 3, "#
            + #""statut": "en_cours", "a_la_main": "Syndic", "prestataires_en_main": "", "#
            + #"\#(servi("reserve", lieu: parking))}, "#
            + #""photos_urls": ["/uploads/tickets/41-1.jpg", "#
            + #""/uploads/tickets/41-2.jpg", "/uploads/tickets/41-3.jpg", "/uploads/tickets/41-4.jpg"], "#
            + #""fichiers_urls": ["/uploads/tickets/0123456789abcdef0123456789abcdef_Devis%20plombier.pdf"]}"#
    }

    /// `meta` d'une affaire datée, à la forme que sert coprofirst v3.79.0 (`meta.affaire`,
    /// `flux/commun.pastilles_affaire`) : début à 9 h, à `dans` jours d'aujourd'hui, et
    /// fin le jour `jusquA`. Le délai est celui du serveur simulé, écrit comme lui ; les natures,
    /// celles que `utils/nature_affaire` dérive (une actualité datée en porte deux).
    private static func metaAffaire(
        _ horloge: Horloge, dans: Int, jusquA: Int? = nil, etat: String, libelle: String?,
        natures: [String] = ["calendrier"], lecture: String = "tous", lieu: String = "", suites: Int? = nil,
        standBy: String? = nil
    ) -> String {
        func iso(_ jours: Int, heure: Int) -> String {
            let instant = horloge.le(jours, a: heure)
            // UTC naïf, comme le serveur sérialise ses colonnes de date.
            return instant.formatted(
                Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day().dateTimeSeparator(.standard)
                    .time(includingFractionalSeconds: false))
        }
        let fin = jusquA.map { "\"\(iso($0, heure: 17))\"" } ?? "null"
        let delai = libelle.map { "\"\($0)\"" } ?? "null"
        // `nombre_suites` (coprofirst#3853) : absent, comme d'une installation antérieure, si `nil`.
        let compte = suites.map { #", "nombre_suites": \#($0)"# } ?? ""
        let pause = standBy.map { #", "stand_by_reprise": "\#($0)""# } ?? ""
        return #"""
            {"affaire": {"debut": "\#(iso(dans, heure: 9))",
             "fin": \#(fin), "echeance": {"etat": "\#(etat)", "jours": \#(dans), "libelle": \#(delai),
             "plusieurs_jours": \#(jusquA != nil)},
             "natures": [\#(natures.map { "\"\($0)\"" }.joined(separator: ", "))],
             \#(servi(lecture, lieu: lieu))\#(compte)\#(pause)}}
            """#
    }

    /// `lecture` et `perimetre_libelle` de `meta.affaire`, comme coprofirst v3.88.1 les sert
    /// (#129, #130) : la pastille par son nom (`lecturesServies`), le lieu (`""` : le défaut).
    private static func servi(_ lecture: String, lieu: String) -> String {
        #""lecture": \#(lecturesServies[lecture] ?? "null"), "perimetre_libelle": "\#(lieu)""#
    }
}
