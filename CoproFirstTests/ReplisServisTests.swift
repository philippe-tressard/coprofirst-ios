// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import Foundation
import Testing

@testable import CoproFirst

// Un code servi que l'app ne connaît pas encore se dit par une phrase, jamais tel quel
// (#449, #444) — « État à voir sur le site », comme l'Android (coprofirst-android#424).

private let inconnu = "en_revue"

@Test func lEtatInconnuDUneDemandeDuProfilSeDitCommeSurLAndroid() {
    #expect(ReplisServis.etat == "État à voir sur le site")
    #expect(ReplisServis.libelle(inconnu, dans: ["en_attente": "En attente"], repli: ReplisServis.etat)
        == "État à voir sur le site")
    #expect(ReplisServis.libelle("en_attente", dans: ["en_attente": "En attente"], repli: ReplisServis.etat)
        == "En attente")
    #expect(DemandeModificationView.etat(inconnu) == "État à voir sur le site")
    #expect(DemandeModificationView.etat("rejetee") == "Rejetée")
}

@Test func unRoleOuUnStatutInconnuSeDitParSaPhrase() {
    #expect(RolesUtilisateur.libelleStatut(inconnu) == ReplisServis.statut)
    #expect(RolesUtilisateur.libelleRole(inconnu) == ReplisServis.role)
}

@Test func lesTablesDuMenuNeRendentJamaisLeCode() {
    #expect(LibellesAcces.statutAcces(inconnu).libelle == ReplisServis.etat)
    #expect(LibellesAcces.statutBail(inconnu).libelle == ReplisServis.etat)
    #expect(LibellesAcces.statutObjet(inconnu).libelle == ReplisServis.etat)
    #expect(LibellesAcces.typeAcces(inconnu) == ReplisServis.type)
    #expect(LibellesAcces.typeObjet(inconnu) == ReplisServis.type)
    #expect(LibellesPrestataires.type(inconnu) == ReplisServis.type)
    #expect(RegleCommunaute.typeAnnonce(inconnu) == ReplisServis.type)
    #expect(RegleCommunaute.categorieAnnonce(inconnu) == ReplisServis.categorie)
    #expect(EtatAvis.libelle(inconnu) == ReplisServis.etat)
}
