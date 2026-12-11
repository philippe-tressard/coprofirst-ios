// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// Les formats du site, à la MÊME règle que lui (#37) — la locale de la langue appliquée
/// (fr-FR, ou en-GB, #540), le fuseau de Paris. Rendus en français :
///
/// | App | Site (`front/src/lib/date.ts`, relu à v3.61.0) | Rendu |
/// |---|---|---|
/// | `date(_:)` | `fmtDate`, `front/src/lib/date.ts` | « 2 avr. 2026 » |
/// | `dateCourte(_:)` | `fmtDateShort`, idem | « 02/04/2026 » |
/// | `dateLongue(_:)` | `fmtDateLong`, idem | « 2 avril 2026 » |
/// | `dateHeure(_:)` | `fmtDatetime`, idem | « 2 avr. 2026, 16:30 » |
/// | `dateHeureCourte(_:)` | `fmtDatetimeShort`, idem | « 02/04/2026 16:30 » |
/// | `dateHeureLongue(_:)` | — (fiche d'une affaire, #346) | « 2 avril 2026 à 16:30 » |
/// | `jourHeureLong(_:)` | — (résumé d'un élément du fil, #346) | « jeudi 2 avril à 16:30 » |
/// | `heure(_:)` | `fmtTime`, idem | « 16:30 » |
/// | `relatif(_:)` | — (propre aux apps, #226) | « il y a 2 heures », « hier » |
/// | `jourCourt(_:semaine:)` | `fmtJourCourt`, idem (v3.79.0) | « mar. 17 nov. », « 19 nov. » |
/// | `jourISO(_:)` | `jourIso`, idem | « 2026-04-02 » (envoyé) |
/// | `jourDeLaSemaine(_:)` | — (en-tête d'un jour du fil, #522) | « jeudi » |
/// | `mois(_:)` | — (en-tête d'un jour du fil, #522) | « avril » |
/// | `moisAnnee(_:)` | `fmtMonthYear`, idem | « novembre 2026 » |
/// | `moisCourt(_:)` | `fmtMoisCourt`, idem | « nov. » |
/// | `nombre(_:)` | `fmtNombre`, `front/src/lib/utils.ts` | « 47 047 », « 64,5 » |
/// | `montant(_:devise:decimales:)` | `fmtMontant`, idem | « 1 234,5 € » |
/// | `octets(_:)` | `fmtOctets`, idem | « 512 Ko », « 3,4 Mo », « 1,25 Go » |
///
/// Une valeur absente s'écrit « — », comme sur le site. Aucun écran n'écrit son
/// propre format de date ou de nombre : il passe par ici.
enum FormatsDuSite {
    static let tiret = "—"
    /// La locale de la langue appliquée (#540) : les mots et l'ordre suivent la langue, le
    /// fuseau reste celui de Paris — la règle du site (`localeCourante`, coprofirst#3299).
    private static var locale: Locale { Langue.courante.locale }
    private static let posix = Locale(identifier: "en_US_POSIX")
    static let paris = TimeZone(identifier: "Europe/Paris") ?? .gmt

    // MARK: Dates

    /// `fmtDate` : « 2 avr. 2026 ».
    static func date(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return valeur.formatted(style.day().month(.abbreviated).year())
    }

    /// `fmtDateShort` : « 10/04/2026 ».
    static func dateCourte(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return valeur.formatted(style.day(.twoDigits).month(.twoDigits).year())
    }

    /// `fmtDateLong` : « 2 avril 2026 » (#12).
    static func dateLongue(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return valeur.formatted(style.day().month(.wide).year())
    }

    /// `fmtDatetime` : « 2 avr. 2026, 16:30 » — la date de `fmtDate`, une virgule,
    /// l'heure sur 24 h à Paris (#12).
    static func dateHeure(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return "\(date(valeur)), \(heure(valeur))"
    }

    /// `fmtDatetimeShort` : « 10/04/2026 14:30 » — la date courte, une espace, l'heure
    /// (#15, le journal des courriels).
    static func dateHeureCourte(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return "\(dateCourte(valeur)) \(heure(valeur))"
    }

    /// « 2 avril 2026 à 16:30 » : la date de création en tête de la fiche d'une affaire —
    /// les mots de `dateLongue`, l'heure de Paris (#346 : elle suivait l'appareil).
    static func dateHeureLongue(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return valeur.formatted(style.day().month(.wide).year().hour().minute())
    }

    /// « jeudi 2 avril à 16:30 » : le jour de la semaine, le quantième et l'heure de Paris —
    /// l'en-tête du résumé d'un élément du fil (#346 : il suivait l'appareil).
    static func jourHeureLong(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return valeur.formatted(style.weekday(.wide).day().month(.wide).hour().minute())
    }

    /// `fmtTime` : « 16:30 » — l'heure seule, sur 24 h à Paris (#41) : une
    /// notification du jour, une carte du fil.
    static func heure(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return valeur.formatted(style.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// L'âge d'un élément, au formateur relatif d'iOS (style « nommé ») : « il y a 2 heures »,
    /// « hier », « la semaine dernière ». Le site n'en a pas ; l'app le dit sur la carte d'une
    /// affaire et sur une alerte de la montre (#226) — et l'Android, à la même règle
    /// (`FormatsDuSite.relatif` de coprofirst-android). Dans la langue appliquée (#540), à
    /// l'heure de Paris.
    static func relatif(_ valeur: Date?, maintenant: Date = .now) -> String {
        guard let valeur else { return tiret }
        let formateur = RelativeDateTimeFormatter()
        formateur.locale = locale
        formateur.dateTimeStyle = .named
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.locale = locale
        calendrier.timeZone = paris
        formateur.calendar = calendrier
        return formateur.localizedString(for: valeur, relativeTo: maintenant)
    }

    /// Une date telle que l'API la sert (chaîne ISO), lue comme `new Date()` la lit.
    static func date(_ iso: String?) -> String { date(lire(iso)) }
    static func dateCourte(_ iso: String?) -> String { dateCourte(lire(iso)) }
    static func dateLongue(_ iso: String?) -> String { dateLongue(lire(iso)) }
    static func dateHeure(_ iso: String?) -> String { dateHeure(lire(iso)) }
    static func dateHeureCourte(_ iso: String?) -> String { dateHeureCourte(lire(iso)) }
    static func heure(_ iso: String?) -> String { heure(lire(iso)) }

    /// `fmtJourCourt` (coprofirst v3.79.0) : « mar. 17 nov. » — le jour d'un rendez-vous
    /// en peu de place, la vignette d'échéance du fil (#75). L'année ne s'ajoute que si
    /// elle n'est pas celle de `maintenant`, à Paris : « ven. 15 janv. 2027 ».
    /// `semaine: false` retire le jour de la semaine (« 19 nov. ») : la fin d'une plage.
    static func jourCourt(_ valeur: Date?, semaine: Bool = true, maintenant: Date = .now) -> String {
        guard let valeur else { return tiret }
        var format = style.day().month(.abbreviated)
        if semaine { format = format.weekday(.abbreviated) }
        if annee(valeur) != annee(maintenant) { format = format.year() }
        return valeur.formatted(format)
    }

    static func jourCourt(_ iso: String?, semaine: Bool = true, maintenant: Date = .now) -> String {
        jourCourt(lire(iso), semaine: semaine, maintenant: maintenant)
    }

    /// `anneeDe` : l'année d'un instant à Paris (le 31 décembre à 23 h 30 UTC est déjà l'an
    /// suivant), jamais au fuseau de l'appareil : celle que la date affichée écrit (#524).
    static func annee(_ valeur: Date) -> Int {
        Calendar(identifier: .gregorian).dateComponents(in: paris, from: valeur).year ?? 0
    }

    /// `jourIso` : le JOUR de Paris d'un instant, « 2026-04-10 » — la valeur qu'un
    /// formulaire envoie pour une date (#15, la fin d'une délégation). Jamais le jour
    /// UTC : il est faux d'un jour entre minuit et deux heures.
    static func jourISO(_ valeur: Date) -> String {
        let jour = Calendar(identifier: .gregorian).dateComponents(in: paris, from: valeur)
        return String(format: "%04d-%02d-%02d", jour.year ?? 0, jour.month ?? 0, jour.day ?? 0)
    }

    /// « jeudi » : le jour de la semaine seul, à Paris — l'en-tête d'un jour du fil
    /// (`Chronologie.entete`, #522 : il suivait l'appareil).
    static func jourDeLaSemaine(_ valeur: Date) -> String { valeur.formatted(style.weekday(.wide)) }

    /// « avril » : le mois seul, à Paris — l'en-tête d'un jour du fil (#522).
    static func mois(_ valeur: Date) -> String { valeur.formatted(style.month(.wide)) }

    /// `fmtMonthYear` : « novembre 2026 » — un mois servi « 2026-11 » (#16, la
    /// télémétrie sur douze mois), ou un instant.
    static func moisAnnee(_ valeur: Date?) -> String {
        guard let valeur else { return tiret }
        return valeur.formatted(style.month(.wide).year())
    }

    static func moisAnnee(_ mois: String?) -> String { moisAnnee(lire(mois.map { "\($0)-15" })) }

    /// `fmtMoisCourt` : « nov. » — le nom court d'un mois, de 1 à 12.
    static func moisCourt(_ mois: Int) -> String {
        lire(String(format: "2000-%02d-15", mois))?.formatted(style.month(.abbreviated)) ?? tiret
    }

    private static var style: Date.FormatStyle {
        Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, timeZone: paris)
    }

    /// Une chaîne ISO lue comme le navigateur la lit (`new Date(d)`) :
    /// - un JOUR seul (« 2026-04-10 ») est minuit UTC ;
    /// - un horodatage avec `Z` ou un décalage est absolu ;
    /// - un horodatage SANS fuseau est l'heure locale du navigateur — celle de Paris
    ///   pour le site : c'est elle qui est retenue ici.
    static func lire(_ iso: String?) -> Date? {
        guard let iso, !iso.isEmpty else { return nil }
        if iso.count == 10 { return analyser(iso, motif: "yyyy-MM-dd", fuseau: .gmt) }
        if let absolu = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(iso) { return absolu }
        if let absolu = try? Date.ISO8601FormatStyle().parse(iso) { return absolu }
        for motif in ["yyyy-MM-dd'T'HH:mm:ss.SSSSSS", "yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss"] {
            if let local = analyser(iso, motif: motif, fuseau: paris) { return local }
        }
        return nil
    }

    private static func analyser(_ texte: String, motif: String, fuseau: TimeZone) -> Date? {
        let formateur = DateFormatter()
        formateur.locale = posix
        formateur.timeZone = fuseau
        formateur.dateFormat = motif
        return formateur.date(from: texte)
    }

    // MARK: Personnes

    /// Le nom d'une personne : « Prénom NOM » tel que le SERVEUR l'affiche (`nom_affiche`,
    /// `locataire_nom_affiche`, `bailleur_nom_affiche`, `nom_aide_affiche` — contrat 1.25.0,
    /// coprofirst#2633 lot 4, #135), jamais composé dans un écran.
    ///
    /// Le nom servi seul : le plancher le sert partout (#87) ; vide, « — ». Aucun repli.
    static func nom(servi: String?) -> String {
        guard let nom = servi?.trimmingCharacters(in: .whitespaces), !nom.isEmpty else { return tiret }
        return nom
    }

    /// Le nom d'une fiche d'ANNUAIRE, qui peut manquer de nom servi : un annuaire gardé avant
    /// #135, une fiche renommée que la relecture ne retrouve pas, une fiche du conseil pas
    /// encore enregistrée (la feuille, elle, montre le nom que le serveur rend de la saisie,
    /// `NomDeLaSaisie`, `POST /noms/affiche`, #135). Non servi ou vide : prénom puis nom tels
    /// que servis ou saisis, « — » sans l'un ni l'autre. Ce repli vit ICI seulement :
    /// `scripts/verifier-regles-servies.py` refuse toute autre composition.
    static func nom(affiche: String?, prenom: String?, nom: String?) -> String {
        if let servi = affiche?.trimmingCharacters(in: .whitespaces), !servi.isEmpty { return servi }
        let morceaux = [prenom, nom].compactMap { $0?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return morceaux.isEmpty ? tiret : morceaux.joined(separator: " ")
    }

    // MARK: Nombres

    /// `fmtNombre` : `Intl.NumberFormat('fr-FR')` — espace fine insécable entre les
    /// milliers, virgule décimale, trois décimales au plus, arrondi « au plus proche ».
    static func nombre(_ valeur: Double?) -> String {
        guard let valeur else { return tiret }
        return decimal(valeur).formatted(
            .number.locale(locale).precision(.fractionLength(0...3)).rounded(rule: .toNearestOrAwayFromZero))
    }

    static func nombre(_ valeur: Int?) -> String { nombre(valeur.map(Double.init)) }

    /// `fmtMontant` : une devise, de zéro à `decimales` décimales (2, ou 4 pour le coût
    /// d'un appel d'IA).
    static func montant(_ valeur: Double?, devise: String = "EUR", decimales: Int = 2) -> String {
        guard let valeur else { return tiret }
        return montant(decimal(valeur), devise: devise, decimales: decimales)
    }

    /// Un montant servi en CENTIMES ENTIERS (`prix_centimes`, #376) : exact, sans flottant.
    static func montant(centimes: Int?, devise: String = "EUR") -> String {
        guard let centimes else { return tiret }
        return montant(Decimal(centimes) / 100, devise: devise, decimales: 2)
    }

    private static func montant(_ valeur: Decimal, devise: String, decimales: Int) -> String {
        valeur.formatted(
            .currency(code: devise).locale(locale).precision(.fractionLength(0...decimales))
                .rounded(rule: .toNearestOrAwayFromZero))
    }

    /// `fmtOctets` : une taille de fichier — octets, Ko arrondis, Mo à une décimale, Go à
    /// deux ; les seuils sont ceux de l'arrondi (jamais « 1 024 Ko ») (#16).
    static func octets(_ valeur: Int?) -> String {
        guard let valeur else { return tiret }
        let octets = Double(valeur)
        // Les unités se traduisent (« Ko » → « KB ») ; le nombre est déjà formaté (#540).
        if octets < 1024 { return Langue.texte("\(nombre(octets.rounded())) o") }
        let ko = octets / 1024
        if ko < 1023.5 { return Langue.texte("\(nombre(ko.rounded())) Ko") }
        let mo = ko / 1024
        if mo < 1023.95 { return Langue.texte("\(fixe(mo, decimales: 1)) Mo") }
        return Langue.texte("\(fixe(mo / 1024, decimales: 2)) Go")
    }

    /// Un nombre à décimales FIXES (`minimumFractionDigits` = `maximumFractionDigits`).
    private static func fixe(_ valeur: Double, decimales: Int) -> String {
        decimal(valeur).formatted(
            .number.locale(locale).precision(.fractionLength(decimales)).rounded(rule: .toNearestOrAwayFromZero))
    }

    /// Le nombre tel que JavaScript l'écrit (la plus courte écriture décimale) :
    /// arrondir `12.345` donne alors « 12,35 », comme `Intl`, et non « 12,34 ».
    private static func decimal(_ valeur: Double) -> Decimal {
        Decimal(string: String(valeur), locale: posix) ?? Decimal(valeur)
    }
}
