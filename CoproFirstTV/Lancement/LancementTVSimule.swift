// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation
import SwiftUI

#if DEBUG
/// L'Apple TV sans serveur, pour les captures et les essais au simulateur (#320) :
/// `-api-simulee -hall appairage|fil|fil-vide` — le code d'appairage qui attend d'être confirmé ;
/// le Fil du compte en tuiles (#429, #443, `FilSimule`, jeton de portée « tv »), ou un Fil vide.
/// La résidence sert le contrat du plancher, qui porte la TV du compte (#473). Le Fil se règle : `-fil-sans urgence,annonce…`
/// (`FilSimule.Manque`), `-fil-plein` (une alerte, trois urgences, six épinglés),
/// `-photos paysage,portrait,panorama,illisible,attente` (celles du dossier 41 et de l'annonce à la une, #928),
/// `-ouvrir <tuile>` (une tuile ouverte dès le lancement : `urgence.ticket_ouvert:41`, `epingles`…, #582),
/// `-onglet alertes|fil|communaute|reglages` (le menu ouvert au lancement, #582),
/// `-sans-cadence` (la grille immobile, pour la mesurer), `-mouvement-reduit`, `-grand-texte`. `-a-propos` ouvre « À propos » à l'entrée et à
/// l'appairage (`BoutonAProposTV`), `-composant <nom>` y ouvre les textes d'un paquet ;
/// `-theme clair|sombre` impose le thème. Debug seul (#84) ; hors de ces arguments, l'app
/// parle aux vraies installations, et rien n'est gardé au Trousseau.
enum LancementTVSimule {
    /// Une résidence inventée, à la palette « prune » ; celle des tests aussi. Elle sert la TV du
    /// compte (au plancher, #473).
    static let residence = residence(contrat: VersionContrat.plancher.description)

    /// La même, à un autre contrat — une version gardée sous le plancher, dans les tests.
    static func residence(contrat: String) -> Installation {
        Installation(
            adresse: URL(string: "https://tilleuls.example.com")!, nom: "Les Tilleuls", aUnLogo: false,
            codePalette: "prune", versionContrat: contrat)
    }

    @MainActor
    static func hall(_ arguments: [String]) -> HallTV? {
        guard arguments.contains("-api-simulee") else { return nil }
        let memoire = MemoireEcran(coffre: CoffreEnMemoire())
        let entree = EntreeTV()
        switch etape(arguments) {
        case "appairage": entree.reprendre(residence)
        case "fil", "fil-vide": memoire.ranger(.init(residence: residence, jeton: "jeton-simule"))
        default: break
        }
        let lecture: Result<FilDuHall, ErreurService>
        if etape(arguments) == "fil" {
            let plein = arguments.contains("-fil-plein")
            lecture = Result { try FilSimule.fil(sans: manques(arguments), plein: plein, photos: photos(arguments)) }
                .mapError { _ in ErreurService.inattendue(500) }
        } else {
            lecture = .success(.vide)
        }
        return HallTV(entree: entree, service: ServeurFilSimule(lecture: lecture), memoire: memoire)
    }

    static func reglages(_ arguments: [String]) -> ReglagesDuHall {
        ReglagesDuHall(
            sansCadence: arguments.contains("-sans-cadence"), mouvementReduit: arguments.contains("-mouvement-reduit"),
            grandTexte: arguments.contains("-grand-texte"), ouverte: valeur("-ouvrir", arguments),
            onglet: valeur("-onglet", arguments).flatMap(NavigationTV.Onglet.init(rawValue:)))
    }

    private static func manques(_ arguments: [String]) -> Set<FilSimule.Manque> {
        let noms = (valeur("-fil-sans", arguments) ?? "").split(separator: ",")
        return Set(noms.compactMap { FilSimule.Manque(rawValue: String($0)) })
    }

    private static func photos(_ arguments: [String]) -> [FilSimule.Photo]? {
        valeur("-photos", arguments)?.split(separator: ",").compactMap { FilSimule.Photo(rawValue: String($0)) }
    }

    static func theme(_ arguments: [String]) -> ColorScheme? {
        switch valeur("-theme", arguments) {
        case "clair": .light
        case "sombre": .dark
        default: nil
        }
    }

    static func aPropos(_ arguments: [String]) -> Bool {
        arguments.contains("-a-propos") || composant(arguments) != nil
    }

    static func composant(_ arguments: [String]) -> String? { valeur("-composant", arguments) }

    private static func etape(_ arguments: [String]) -> String? { valeur("-hall", arguments) }

    private static func valeur(_ cle: String, _ arguments: [String]) -> String? {
        arguments.firstIndex(of: cle).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
    }
}

/// Un serveur d'appairage simulé : les réponses d'interrogation se servent dans l'ordre, et se
/// règlent par test. Aucun réseau.
actor ServeurEcranSimule: ServiceEcranTV {
    var demande: Result<DemandeAppairageTV, ErreurService> = .success(
        DemandeAppairageTV(codeAppareil: "secret", codeCourt: "BCDF-GHJK", expireDans: 600, intervalle: 5))
    var interrogations: [ReponseAppairage] = []
    private(set) var interrogees = 0

    func regler(interrogations: [ReponseAppairage]) { self.interrogations = interrogations }
    func regler(demande: Result<DemandeAppairageTV, ErreurService>) { self.demande = demande }

    func demander(_ adresse: URL) async throws -> DemandeAppairageTV { try demande.get() }

    func interroger(_ codeAppareil: String, _ adresse: URL) async throws -> ReponseAppairage {
        interrogees += 1
        return interrogations.isEmpty ? .enAttente : interrogations.removeFirst()
    }
}
#endif
