// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Observation

/// Ce qu'un lien demande de montrer dans la Fiche (#936) : un document, un rapport de diagnostic, ou une
/// rubrique entière (« Voir le règlement dans la Fiche »). Sert aussi d'ancre de défilement à sa carte.
enum CibleDeLaFiche: Hashable, Sendable {
    case rubrique(RubriqueFiche)
    case document(Int)
    case rapport(Int)

    /// L'ancre du site (`#doc-12`, `#diag-3`) ; toute autre : rien.
    init?(ancre: String?) {
        let morceaux = (ancre ?? "").split(separator: "-", maxSplits: 1).map(String.init)
        guard morceaux.count == 2, let id = Int(morceaux[1]) else { return nil }
        switch morceaux[0] {
        case "doc": self = .document(id)
        case "diag": self = .rapport(id)
        default: return nil
        }
    }
}

/// Ce que la Fiche garde hors d'elle, pour qu'un autre onglet, puis le retour, la retrouve : le bandeau
/// ouvert — tous pliés à l'arrivée, un seul à la fois —, et ce qu'un lien demande, tant qu'il n'est pas montré.
/// Observé : au carnet du pliable, la page de droite, publiée dans sa colonne (`ListeEtFiche`), le lit d'elle-même.
@MainActor @Observable
final class EtatDeLaFiche {
    var ouverte: RubriqueFiche?
    var cible: CibleDeLaFiche?

    func basculer(_ rubrique: RubriqueFiche) { ouverte = ouverte == rubrique ? nil : rubrique }
}

@MainActor extension SelectionsDeLaPage {
    /// Ce qu'un lien demande à la Fiche, tant qu'il n'est pas montré : au lancement, la charnière se lit après
    /// le lien, et l'écran qui l'avait reçu laisse la place au carnet avant d'avoir chargé. En mémoire seulement.
    var cible: CibleDeLaFiche? { memoire.reprendre(CibleDeLaFiche.self, sous: cle("cible")) }

    func noter(cible: CibleDeLaFiche?) { memoire.noter(cible, sous: cle("cible")) }
}
