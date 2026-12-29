// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

extension Parcours {
    /// La question se pose-t-elle à l'ouverture ? Compte lu à l'instant, en ligne, et le serveur le dit
    /// (coprofirst#4255) — d'une installation antérieure : tant qu'il n'y a pas de réponse. Pas déjà
    /// fermée — ni écartée par ce qui a ouvert l'app (`suivreDeDehors`). Après « Ouvrir avec Face ID ? », une
    /// seule feuille à la fois.
    func mesureAPoser(_ installation: Installation) -> Bool {
        !proposerFaceID && consultation == nil && mesureFermee != installation.adresse
            && mesureLue == installation.adresse && laQuestionEstDue
    }

    private var laQuestionEstDue: Bool {
        let profil = ouverteAJour?.profil
        return (profil?.questionMesureAPoser ?? profil?.mesureADemander) == true
            || profil?.questionMesureReposee == true
    }

    /// La résidence compte-t-elle un « Non » sans le nom (coprofirst#4287) ? Ses textes le disent alors.
    var mesureAnonyme: Bool { ouverteAJour?.profil?.mesureMuette != nil }

    /// La fenêtre fermée par la personne, sans répondre : elle ne revient plus, sur aucun appareil. Écartée
    /// par ce qui vient de dehors, ce n'est pas fermée : rien ne part. Pendant qu'une réponse s'envoie non
    /// plus. Un échec ne se dit pas — elle reviendrait une autre fois.
    @discardableResult
    func fermerQuestionMesure(_ installation: Installation) -> Task<Void, Never>? {
        ecarterLaQuestion(installation, porte: .questionMesure) { try await $0.fermerQuestionMesure(installation) }
    }

    /// « Plus tard » (coprofirst#4287) : ni une réponse ni un refus, la question revient à la connexion suivante.
    @discardableResult
    func reporterQuestionMesure(_ installation: Installation) -> Task<Void, Never>? {
        ecarterLaQuestion(installation, porte: .questionPlusTard) {
            try await $0.reporterQuestionMesure(installation)
        }
    }

    private func ecarterLaQuestion(
        _ installation: Installation, porte: VersionContrat,
        dire: @escaping @Sendable (any ServiceProfil) async throws -> Void
    ) -> Task<Void, Never>? {
        guard mesureAPoser(installation) else { return nil }
        mesureFermee = installation.adresse
        guard !audience.suspendue, installation.sert(porte) else { return nil }
        let service = serviceProfil
        return Task { try? await dire(service) }
    }

    /// La réponse à la question de la mesure d'audience (coprofirst#4226, #858). L'envoi se coupe AVANT et
    /// la file se JETTE : une page vue sans accord partirait sinon après un « Oui », et porterait le compte.
    func repondreMesure(_ accepte: Bool, dans installation: Installation) async throws {
        audience.suspendue = true
        audience.oublier()
        defer { audience.suspendue = false }
        let anonyme = ouverte?.adresse == installation.adresse && mesureAnonyme
        try await serviceProfil.refuserTelemetrie(!accepte, anonyme: anonyme, dans: installation)
        // La réponse se note sans attendre la relecture, qui peut manquer.
        if ouverte?.adresse == installation.adresse, var profil = ouverteAJour?.profil {
            profil.refusMesure = !accepte
            profil.mesureADemander = false
            profil.questionMesureAPoser = profil.questionMesureAPoser.map { _ in false }
            profil.mesureMuette = profil.mesureMuette.map { _ in false }
            profil.questionMesureReposee = profil.questionMesureReposee.map { _ in false }
            connues.noter(profil, pour: installation)
        }
        await rafraichirProfil()
    }
}
