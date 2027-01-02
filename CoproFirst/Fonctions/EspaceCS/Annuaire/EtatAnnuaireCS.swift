// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Observation

/// L'état de « Annuaire CS & Syndic » : les deux fiches lues, et leurs gestes. Chaque
/// geste réécrit la fiche ENTIÈRE (`PUT`), qui rend la composition ENREGISTRÉE — les
/// fiches neuves y reçoivent leur numéro, les noms leur rapprochement : l'écran montre
/// ce que le serveur a retenu, pas ce qu'on lui a envoyé (#55).
@MainActor
@Observable
final class EtatAnnuaireCS {
    enum Lecture<Valeur: Equatable & Sendable>: Equatable, Sendable {
        case chargement
        case pret(Valeur)
        case erreur(String)

        var valeur: Valeur? { if case .pret(let valeur) = self { valeur } else { nil } }
    }

    private(set) var conseil = Lecture<ConseilCS>.chargement
    private(set) var syndic = Lecture<SyndicCS>.chargement

    func charger(_ service: any ServiceAnnuaireCS, _ installation: Installation) async {
        async let conseil = Self.lire { try await service.conseil(installation).lue() }
        async let syndic = Self.lire { try await service.syndic(installation).lue() }
        let (lusConseil, lusSyndic) = await (conseil, syndic)
        // Une relecture qui échoue garde ce qui est affiché.
        if lusConseil.valeur != nil || self.conseil.valeur == nil { self.conseil = lusConseil }
        if lusSyndic.valeur != nil || self.syndic.valeur == nil { self.syndic = lusSyndic }
    }

    func enregistrer(
        _ nouveau: ConseilCS, _ service: any ServiceAnnuaireCS, _ installation: Installation
    ) async throws {
        conseil = .pret(try await service.enregistrer(nouveau, dans: installation).retenue(de: nouveau))
    }

    func enregistrer(
        _ nouveau: SyndicCS, _ service: any ServiceAnnuaireCS, _ installation: Installation
    ) async throws {
        syndic = .pret(try await service.enregistrer(nouveau, dans: installation).retenue(de: nouveau))
    }

    /// Une fiche seule, posée à sa place : rend celle que le serveur a retenue — son numéro, son nom affiché (#135),
    /// son lien (#924).
    func enregistrer(
        _ fiche: MembreConseil, _ service: any ServiceAnnuaireCS, _ installation: Installation
    ) async throws -> MembreConseil {
        guard var nouveau = conseil.valeur else { return fiche }
        let rang = nouveau.poser(fiche)
        try await enregistrer(nouveau, service, installation)
        return conseil.valeur.flatMap { $0.membres.indices.contains(rang) ? $0.membres[rang] : nil } ?? fiche
    }

    func enregistrer(
        _ fiche: MembreSyndic, _ service: any ServiceAnnuaireCS, _ installation: Installation
    ) async throws -> MembreSyndic {
        guard var nouveau = syndic.valeur else { return fiche }
        let rang = nouveau.poser(fiche)
        try await enregistrer(nouveau, service, installation)
        return syndic.valeur.flatMap { $0.membres.indices.contains(rang) ? $0.membres[rang] : nil } ?? fiche
    }

    /// Un lien gardé une fois la fiche enregistrée : rien ne part, la question ne se repose pas.
    func garderLeLien(_ fiche: MembreConseil) {
        guard var retenu = conseil.valeur else { return }
        retenu.garderLeLien(de: fiche.id)
        conseil = .pret(retenu)
    }

    func garderLeLien(_ fiche: MembreSyndic) {
        guard var retenu = syndic.valeur else { return }
        retenu.garderLeLien(de: fiche.id)
        syndic = .pret(retenu)
    }

    private static func lire<V: Equatable & Sendable>(_ lecture: () async throws -> V) async -> Lecture<V> {
        do {
            return .pret(try await lecture())
        } catch {
            return .erreur(ErreurService.phrase(error, sinon: TextesAnnuaireCS.erreurChargement))
        }
    }
}

extension ConseilCS {
    /// Désigne le président — un seul : le choix en retire l'ancien (`surPresident`).
    func avecPresident(_ rang: Int?) -> ConseilCS {
        var copie = self
        for i in copie.membres.indices { copie.membres[i].estPresident = i == rang }
        return copie
    }
}

extension SyndicCS {
    /// Désigne l'interlocuteur principal — un seul (`designer`).
    func avecPrincipal(_ rang: Int?) -> SyndicCS {
        var copie = self
        for i in copie.membres.indices { copie.membres[i].estPrincipal = i == rang }
        return copie
    }

    /// Monte ou descend un interlocuteur : l'ordre compte, il est celui de l'annuaire.
    func deplace(_ rang: Int, de sens: Int) -> SyndicCS {
        var copie = self
        let cible = rang + sens
        guard copie.membres.indices.contains(rang), copie.membres.indices.contains(cible) else { return self }
        copie.membres.swapAt(rang, cible)
        return copie
    }
}
