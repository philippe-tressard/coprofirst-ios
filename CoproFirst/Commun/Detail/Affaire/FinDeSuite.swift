// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

/// La date de fin d'un dossier clos depuis « À confirmer » (`DateDeFin.svelte` et `stand-by.ts` du site,
/// coprofirst#4298, #881). On ne savait pas si les travaux étaient faits : la clôture prend le jour de la mise
/// à confirmer, sauf si le conseil en dit un autre, entre l'ouverture et aujourd'hui.
struct FinDeSuite: Hashable, Sendable {
    /// L'état d'où l'on sort : le contrat du plancher ne le nomme pas.
    static let aConfirmer = "a_confirmer"
    static var libelle: String { Langue.texte("Date de fin") }

    /// Les jours que le serveur accepte, à Paris.
    let bornes: ClosedRange<Date>
    /// Le jour que le serveur retient de lui-même : il ne s'envoie pas.
    let dOffice: String
    /// Les états servis qui closent : sous un autre, rien ne se montre ni ne part.
    let closent: Set<String>
    var jour: Date

    init(ouvert: Date, misAConfirmer: Date?, closent: Set<String>, maintenant: Date = .now) {
        let depuis = misAConfirmer ?? ouvert
        let debut = min(Chronologie.calendrier.startOfDay(for: ouvert), maintenant)
        bornes = debut...maintenant
        dOffice = FormatsDuSite.jourISO(depuis)
        jour = min(max(depuis, debut), maintenant)
        self.closent = closent
    }

    /// Offerte à qui peut changer l'état d'un dossier à confirmer, par une installation qui la connaît.
    static func offerte(pour affaire: DetailAffaire, dans installation: Installation) -> FinDeSuite? {
        guard installation.sert(.aConfirmer), affaire.droits.changerEtat, affaire.statut == aConfirmer else {
            return nil
        }
        return FinDeSuite(
            ouvert: affaire.creeLe, misAConfirmer: affaire.aConfirmerLe,
            closent: Set(affaire.referentiels.statuts.filter(\.clos).map(\.code)))
    }
}

extension SaisieSuite {
    /// La date se montre-t-elle ? Sous l'état choisi qui clôt, et lui seul.
    var finMontree: Bool { fin?.closent.contains(statut) == true }

    /// Ce qui part (`champDateFin` du site) : rien sous un état qui ne clôt pas, ni si le jour est celui que le
    /// serveur retient de lui-même.
    var dateFinEnvoyee: String? {
        guard finMontree, let fin else { return nil }
        let jour = FormatsDuSite.jourISO(fin.jour)
        return jour == fin.dOffice ? nil : jour
    }
}
