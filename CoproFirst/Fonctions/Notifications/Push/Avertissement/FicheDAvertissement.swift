// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

/// Ce que l'app laisse à son extension de notification pour lire UNE alerte (#809, coprofirst#4053) :
/// la résidence, et le jeton de lecture de cet appareil, qui n'ouvre que GET /appareils/avertissement.
/// Jamais la session. Le jeton et son adresse voyagent ensemble : il ne peut partir vers un autre hôte.
struct FicheDAvertissement: Codable, Hashable, Sendable {
    let adresse: URL
    let jeton: JetonMasque
    let expireLe: Date
}

/// Où ces fiches se gardent, rangées par abonnement — la seule clé que porte une notification.
///
/// Au Trousseau, dans un groupe d'accès que l'app partage avec l'extension SEULE : la session, le
/// profil et le reste demeurent dans le groupe de l'app, que l'extension n'a pas dans ses droits.
/// `AfterFirstUnlockThisDeviceOnly` : une alerte arrive écran verrouillé.
struct CoffreDAvertissement {
    /// Le groupe, tel que `project.yml` le déclare aux deux cibles (équipe comprise).
    static let groupe = "GUX8KASNTG.fr.coprofirst.app.avertissement"
    private static let service = "fr.coprofirst.app.avertissement"
    private static let cle = "fiches"

    private let coffre: any CoffreDuCompte

    init(_ coffre: any CoffreDuCompte = CoffreTrousseau(service: Self.service, groupe: Self.groupe)) {
        self.coffre = coffre
    }

    /// La fiche de cet abonnement, tant que son jeton vaut.
    func fiche(_ abonnement: String, maintenant: Date = .now) -> FicheDAvertissement? {
        fiches[abonnement].flatMap { $0.expireLe > maintenant ? $0 : nil }
    }

    /// Une fiche neuve remplace celle de la même résidence : le serveur a retiré l'ancien jeton.
    func ranger(_ fiche: FicheDAvertissement, abonnement: String, maintenant: Date = .now) {
        var gardees = fiches.filter { $0.value.adresse != fiche.adresse && $0.value.expireLe > maintenant }
        gardees[abonnement] = fiche
        ecrire(gardees)
    }

    /// Tout ce qui lit les alertes de cet hôte : la déconnexion, une session que le serveur refuse.
    func oublier(hote: String) {
        let avant = fiches
        let gardees = avant.filter { $0.value.adresse.host() != hote }
        if gardees.count != avant.count { ecrire(gardees) }
    }

    private var fiches: [String: FicheDAvertissement] {
        coffre.lire(Self.cle).flatMap { try? JSONDecoder().decode([String: FicheDAvertissement].self, from: $0) } ?? [:]
    }

    private func ecrire(_ fiches: [String: FicheDAvertissement]) {
        guard !fiches.isEmpty, let donnees = try? JSONEncoder().encode(fiches) else { return coffre.effacer(Self.cle) }
        coffre.ranger(donnees, Self.cle)
    }
}
