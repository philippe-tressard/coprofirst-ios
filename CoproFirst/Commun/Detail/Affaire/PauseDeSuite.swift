// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La case « En stand-by » d'une Suite (`stand-by.ts` et `EvolForm.svelte` du site, coprofirst#4298, #879) :
/// une pause, pas un état — le dossier reste chez la même personne, les relances se taisent jusqu'à la reprise.
struct PauseDeSuite: Hashable, Sendable {
    /// La reprise servie avec le dossier (« 2027-01-15 ») ; `nil` hors d'une pause.
    let actuelle: String?
    var cochee: Bool
    var reprise: Date

    /// Une reprise atteinte depuis la lecture n'est plus une pause : le serveur la tairait.
    init(actuelle: String?, maintenant: Date = .now) {
        let premier = Self.premierJour(maintenant)
        let enCours = actuelle.flatMap { $0 >= FormatsDuSite.jourISO(premier) ? $0 : nil }
        self.actuelle = enCours
        cochee = enCours != nil
        reprise = FormatsDuSite.lire(enCours) ?? premier
    }

    /// Le premier jour que le serveur accepte : demain, à Paris.
    static func premierJour(_ maintenant: Date = .now) -> Date {
        let calendrier = Chronologie.calendrier
        let aujourdhui = calendrier.startOfDay(for: maintenant)
        return calendrier.date(byAdding: .day, value: 1, to: aujourdhui) ?? aujourdhui
    }

    /// Offerte par une installation qui la connaît, au conseil syndical — lu de ce que le serveur lui permet,
    /// jamais de son profil —, hors d'une actualité ; `nil` sinon.
    static func offerte(pour affaire: DetailAffaire, dans installation: Installation) -> PauseDeSuite? {
        guard installation.sert(.standBy), affaire.droits.changerEtat, affaire.referentiels.poseLesReservees,
            !affaire.estActualite
        else { return nil }
        return PauseDeSuite(actuelle: affaire.standByReprise)
    }

    /// Le jour choisi, tel qu'il part.
    var jour: String { FormatsDuSite.jourISO(reprise) }
}

/// Ce qu'une Suite envoie de la pause : posée jusqu'à un jour, ou levée. Des champs que le type généré ne
/// connaît pas (`CorpsEnvoye.completer`, clés `stand_by` et `stand_by_reprise`).
struct PauseEnvoyee: Hashable, Encodable, Sendable {
    let standBy: Bool
    var standByReprise: String?
}

extension SaisieSuite {
    /// La case se montre-t-elle ? Pas sous un état qui clôt : un dossier clos ne se met pas en stand-by.
    func pauseMontree(_ servis: ReferentielsAffaires) -> Bool {
        pause != nil && !servis.statuts.contains { $0.code == statut && $0.clos }
    }

    /// Ce qui part (`champsStandBy` du site) : rien si la case n'a pas bougé. Gardée avec un nouvel état, la
    /// pause se repose — il vient de la lever ; décochée avec lui, il n'y a plus rien à lever.
    var pauseEnvoyee: PauseEnvoyee? {
        guard let pause else { return nil }
        if pause.cochee {
            return changeEtat || pause.jour != pause.actuelle ? .init(standBy: true, standByReprise: pause.jour) : nil
        }
        return pause.actuelle != nil && !changeEtat ? .init(standBy: false) : nil
    }

    /// Le texte est requis quand l'entrée n'apporte que lui, ou qu'elle met en pause.
    var texteRequis: Bool { !changeEtat || pauseEnvoyee?.standBy == true }
}
