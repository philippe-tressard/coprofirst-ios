// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation

extension Parcours {
    /// Le serveur vient d'effacer le compte (#875) : l'app oublie tout ce qu'elle en gardait, sans une requête de plus —
    /// il n'y a plus de session pour la porter — et revient à la connexion de la résidence, qui reste connue.
    ///
    /// La résidence se quitte D'ABORD, d'un trait : une lecture encore en vol, refusée après coup, dirait sinon
    /// « Votre session a expiré » à la place (`sessionRefusee` n'écoute que la résidence ouverte).
    func compteSupprime(_ installation: Installation) async {
        connues.oublierLaPersonne(installation)
        var quittee = installation
        quittee.profil = nil
        revenirALaConnexion(quittee, avis: TextesSuppressionCompte.supprime)
        selections.oublier()
        CompteurNonLues.partage.oublier(installation)
        service.oublierLaSession(installation)
        await abonnes.compteSupprime(installation)
    }
}
