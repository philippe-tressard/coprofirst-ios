// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import ClientAPI
import Foundation

#if DEBUG
/// La table `appareil` de l'installation simulée, à la forme du serveur
/// (`utils/push/appareils.enregistrer`, `routers/appareils`) : un abonnement par
/// appareil et par résidence ; un même abonnement se RAFRAÎCHIT (jeton, environnement) ;
/// le retrait d'un abonnement inconnu rend 404 « Appareil introuvable » ; sans session,
/// 401 comme `get_current_user`. Les deux répondent 204, sans corps ; le jeton de lecture (#809), 201.
extension ServiceSimule: ServiceAppareils {
    /// Par hôte, les appareils enregistrés, rangés par abonnement.
    private var appareils: MagasinSimuleCS<[String: [String: AppareilPush]]> { MagasinSimuleCS.de(self) { [:] } }

    /// Ce que l'installation simulée garde pour cet hôte — lu par les tests.
    func appareilsEnregistres(_ installation: Installation) -> [AppareilPush] {
        Array((appareils.valeur[installation.hote] ?? [:]).values)
    }

    func enregistrerAppareil(_ appareil: AppareilPush, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(100))
        try exigerSession(installation)
        appareils.modifier { tables in
            var table = tables[installation.hote] ?? [:]
            // Un même jeton sous un autre abonnement change de main : une ligne par jeton.
            table = table.filter { $0.value.jeton != appareil.jeton }
            table[appareil.abonnement] = appareil
            tables[installation.hote] = table
        }
    }

    func retirerAppareil(_ abonnement: String, dans installation: Installation) async throws {
        try await Task.sleep(for: .milliseconds(100))
        try exigerSession(installation)
        let retire = appareils.modifier { $0[installation.hote]?.removeValue(forKey: abonnement) }
        if retire == nil { throw ErreurService.refus(.init(phrase: "Appareil introuvable")) }
    }

    func jetonDeLecture(_ abonnement: String, dans installation: Installation) async throws -> FicheDAvertissement {
        try await Task.sleep(for: .milliseconds(100))
        try exigerSession(installation)
        guard appareils.valeur[installation.hote]?[abonnement] != nil else {
            throw ErreurService.refus(.init(phrase: "Appareil introuvable"))
        }
        return FicheDAvertissement(
            adresse: installation.adresse, jeton: JetonMasque("lecture-simulee-\(abonnement)"),
            expireLe: .now.addingTimeInterval(60 * 86_400))
    }
}
#endif
