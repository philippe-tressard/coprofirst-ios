// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import SwiftUI

/// Un élément du fil de la résidence — lu dans `FluxItem` de GET /flux, le flux que
/// lit le tableau de bord du site.
struct ElementDuFil: Identifiable, Hashable, Sendable {
    /// \`type:id\`, JAMAIS l'id seul (\`cleFluxItem\` du site) : le fil agrège plusieurs
    /// tables, et deux éléments de types différents peuvent porter le même id — un
    /// sondage ouvert puis clos en est un cas garanti.
    let id: String
    let type: String
    let date: Date
    let titre: String
    /// Le détail servi : le texte de la rubrique, ou le libellé de l'événement pour un dossier.
    var detail: String?
    let badges: [String]
    let meConcerne: Bool
    /// Ce qu'ouvre un toucher sur la carte.
    let cible: CibleDuFil
    /// Le délai et les dates d'une affaire datée (`meta.affaire`, coprofirst v3.79.0) ;
    /// `nil` sans date, ou servi par une installation plus ancienne (#75).
    var echeance: EcheanceDuFil?
    /// Les natures de l'affaire que porte la carte (`meta.affaire.natures`, dérivées par
    /// le serveur) ; vide pour une rubrique qui n'en a pas — `NatureDeLaCarte` (#78).
    var natures: [String] = []
    /// « Qui la lit » (`meta.affaire.lecture`, #129) ; `nil` hors affaire, ou non servie.
    var lecture: Lecture?
    /// Le lieu de l'affaire (`meta.affaire.perimetre_libelle`, #130) ; `nil` pour le défaut.
    var lieu: String?
    /// Ses photos et documents (`meta.photos_urls`, `meta.fichiers_urls`), comme le site les lit.
    var pieces: PiecesJointes = .aucune
    /// Le jour où le serveur la range dans une période (`FluxItem.jour`, « 2026-11-19 », à
    /// Paris : son échéance, sa publication sinon — coprofirst#2834) ; `nil` hors période.
    var jourServi: String?
    /// Le chemin de sa page sur le site, servi (`FluxItem.lien`) ; `nil` sans page. L'Apple TV
    /// en fait le QR code d'une tuile (#443).
    var lienServi: String?
    /// Son registre, SERVI (`FluxItem.registre`, contrat 2.17.0, #442) : `RegistreDuFil`.
    var registre: RegistreDuFil = .fil
    /// L'affaire presse, SERVI (`meta.affaire.urgente`) ; non hors affaire, ou non servi.
    var affaireUrgente = false
    /// Le serveur l'efface au Fil, SERVI (`meta.affaire.discret`, #733) ; non hors affaire, ou non servi.
    var affaireDiscrete = false
    /// Le nombre de suites du dossier, SERVI pour ce lecteur (`meta.affaire.nombre_suites`,
    /// coprofirst#3853) ; 0 hors dossier, ou non servi — la carte n'en dit rien.
    var suites = 0
    /// Qui a la main sur le dossier, SERVI (`meta.affaire.a_la_main`, #819) ; `nil` hors dossier,
    /// ou non servi.
    var quiALaMain: QuiALaMain?
    /// Le dossier est en stand-by jusqu'à ce jour, SERVI (`meta.affaire.stand_by_reprise`, #879) ; `nil`
    /// hors dossier, hors d'une pause, ou non servi.
    var standByReprise: String?
    /// L'extrait du texte d'un DOSSIER, SERVI en texte brut (`meta.description`, #928) ; `nil` pour
    /// une autre rubrique, sans texte, ou illisible. L'Apple TV le montre ; l'iPhone ouvre la fiche.
    var descriptif: String?

    var nature: NatureDuFil { NaturesDuFil.parType[type] ?? .inconnue }

    /// Au registre urgent : la carte dit « Urgent » au lieu de sa rubrique.
    var urgent: Bool { registre == .urgent }

    /// Le liseré rouge dit ce que dit la pastille « ⚡ Urgent » : l'affaire presse (servi), une
    /// actualité comprise — la règle de la liste des affaires, que le site applique au Fil depuis
    /// v3.159.2 (`FluxCard`, coprofirst#3711, #700). Le registre range la carte (`urgent`), il ne
    /// colore pas son bord : un dossier urgent rangé au bandeau « Épinglé » garde son liseré.
    var lisereRouge: Bool { affaireUrgente }
}

/// Le registre d'un élément du Fil (urgent, épinglé, fil), SERVI par le serveur à sa règle
/// unique (`api/app/utils/registre_fil.registre_de`, coprofirst#3169) : un élément urgent et
/// épinglé n'est qu'urgent. L'app le lit, elle ne le recompose jamais — ni des badges, ni de
/// l'état (#442). L'iPhone et la TV du compte (#443) le lisent ici.
enum RegistreDuFil: String, Hashable, Sendable {
    case urgent, epingle, fil

    /// La valeur servie ; absente ou inconnue, l'élément reste au fil : l'app n'invente pas
    /// une urgence. Le plancher (contrat 2.17.0) sert le registre à chaque élément.
    init(servi brute: String?) { self = brute.flatMap(Self.init(rawValue:)) ?? .fil }
}

extension ElementDuFil {
    /// Ce que la carte relit de `meta.affaire` — le MÊME branchement pour le service réel
    /// (`init(item:)`) et l'API simulée (`Apercu.fil`).
    mutating func poser(_ meta: MetaDuFil?) {
        natures = meta?.affaire?.natures ?? []
        lecture = meta?.affaire?.lecture?.valeur
        lieu = LieuServi.lieu(meta?.affaire?.perimetreLibelle)
        affaireUrgente = meta?.affaire?.urgente ?? false
        affaireDiscrete = meta?.affaire?.discret ?? false
        suites = meta?.affaire?.nombreSuites?.valeur ?? 0
        let affaire = meta?.affaire
        quiALaMain = QuiALaMain(
            mot: affaire?.aLaMain?.valeur, prestataires: affaire?.prestatairesEnMain?.valeur,
            statut: affaire?.statut?.valeur, suivi: affaire?.suiviActualite?.valeur)
        standByReprise = affaire?.standByReprise?.valeur
        pieces = meta?.pieces ?? .aucune
        let texte = meta?.description?.valeur?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        descriptif = CibleDuFil.typesDossier.contains(type) && !texte.isEmpty ? texte : nil
    }
}

/// Une journée du fil : son en-tête, ses éléments du plus récent au plus ancien.
struct JourDuFil: Identifiable, Hashable, Sendable {
    let jour: Date
    let elements: [ElementDuFil]
    var id: Date { jour }
}

extension Chronologie {
    /// Les éléments rangés jour par jour, le plus récent en tête.
    static func parJour(_ elements: [ElementDuFil]) -> [JourDuFil] {
        Dictionary(grouping: elements) { calendrier.startOfDay(for: $0.date) }
            .map { JourDuFil(jour: $0.key, elements: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.jour > $1.jour }
    }

    /// « AUJOURD'HUI · LUNDI 2 », « HIER · DIMANCHE 1ᵉʳ », puis « SAMEDI 31 OCTOBRE ».
    static func entete(_ jour: Date, maintenant: Date = .now) -> String {
        let quantieme = calendrier.component(.day, from: jour)
        let numero = quantieme == 1 ? Langue.texte("1ᵉʳ") : String(quantieme)
        let jourSemaine = FormatsDuSite.jourDeLaSemaine(jour)
        let age = joursDepuis(jour, maintenant: maintenant)
        if age == 0 {
            return "\(Langue.texte("Aujourd'hui"))\(Separateur.point)\(jourSemaine) \(numero)".uppercased()
        }
        if age == 1 {
            return "\(Langue.texte("Hier"))\(Separateur.point)\(jourSemaine) \(numero)".uppercased()
        }
        let memeAnnee = calendrier.isDate(jour, equalTo: maintenant, toGranularity: .year)
        let mois = FormatsDuSite.mois(jour)
        let annee = memeAnnee ? "" : " \(calendrier.component(.year, from: jour))"
        return "\(jourSemaine) \(numero) \(mois)\(annee)".uppercased()
    }

    /// L'interlettrage des libellés en capitales (`styleLibelle`), en points.
    static let interlettrage: CGFloat = 0.6

    /// L'en-tête tel qu'il s'affiche : en capitales espacées, et « 1ᵉʳ » collé.
    ///
    /// Les lettres modificatives « ᵉʳ » (U+1D49, U+02B3) ont leur propre chasse dans
    /// la police système : elles s'écartaient du chiffre (« 1 e r », capture du
    /// 02/11/2026), interlettrage ou non. Le « er » devient un VRAI exposant — petit
    /// corps, surélevé, sans interlettrage.
    static func enteteAffiche(_ jour: Date, maintenant: Date = .now) -> AttributedString {
        espacer(entete(jour, maintenant: maintenant))
    }

    static func espacer(_ texte: String) -> AttributedString {
        var affiche = AttributedString(texte)
        affiche.tracking = interlettrage
        if let modificatives = affiche.range(of: "ᵉʳ") {
            // Le chiffre qui précède aussi : l'interlettrage s'ajoute APRÈS chaque glyphe.
            let chiffre = affiche.characters.index(before: modificatives.lowerBound)
            affiche[chiffre..<modificatives.lowerBound].tracking = 0
            var exposant = AttributedString("er")
            exposant.font = .caption2.weight(.semibold)
            exposant.baselineOffset = 3
            exposant.tracking = 0
            affiche.replaceSubrange(modificatives, with: exposant)
        }
        return affiche
    }
}
