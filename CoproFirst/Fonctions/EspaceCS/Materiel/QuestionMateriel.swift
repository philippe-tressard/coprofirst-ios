// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qui ne se défait pas se confirme (`confirmer` du site, en danger) : un exemplaire perdu ne
/// compte plus parmi ceux qui restent ; une fiche supprimée emporte son historique et ses photos.
enum QuestionMateriel: Identifiable {
    case perte(ObjetCommun, Detention?)
    case suppression(ObjetCommun)

    var id: String {
        switch self {
        case .perte(let objet, let sortie): "perte.\(objet.id).\(sortie?.id ?? 0)"  // langue : interne
        case .suppression(let objet): "suppression.\(objet.id)"  // langue : interne
        }
    }

    var titre: String {
        switch self {
        case .perte(_, let sortie): sortie == nil ? TextesMateriel.introuvable : TextesMateriel.perdu
        case .suppression: TextesMateriel.supprimer
        }
    }

    var message: String {
        switch self {
        case .perte(let objet, let sortie):
            sortie.map { TextesMateriel.perduPar($0.nom, objet.repere) } ?? TextesMateriel.plusASaPlace(objet.repere)
        case .suppression(let objet): TextesMateriel.supprimerQuoi(objet.repere, objet.libelle)
        }
    }

    var bouton: String {
        switch self {
        case .perte: TextesMateriel.declarerPerdu
        case .suppression: TextesMateriel.supprimerBouton
        }
    }
}

extension View {
    /// L'alerte de confirmation, posée sur la LISTE (jamais sur une rangée : elle n'entrerait
    /// pas dans l'arbre d'accessibilité) ; `repondre` reçoit la question confirmée.
    func questionMateriel(
        _ question: Binding<QuestionMateriel?>, repondre: @escaping (QuestionMateriel) -> Void
    ) -> some View {
        let ouverte = Binding(
            get: { question.wrappedValue != nil }, set: { if !$0 { question.wrappedValue = nil } })
        let titre = question.wrappedValue?.titre ?? ""
        return alert(titre, isPresented: ouverte, presenting: question.wrappedValue) { posee in
            Button(posee.bouton, role: .destructive) { repondre(posee) }
            Button(TextesFeuille.annuler, role: .cancel) {}
        } message: { posee in
            Text(verbatim: posee.message)
        }
    }
}
