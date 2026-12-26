// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La fiche d'une personne sans compte (`FicheSansCompte.svelte`, #765) : les sections de la fiche d'une personne,
/// moins celles qui n'existent que par un compte — mandats et délégations, dossiers, participation, compte.
struct FicheSansCompteView: View {
    let fiche: FicheSansCompte
    let source: SourceDesFiches

    var body: some View {
        CadreDeFiche(titre: fiche.nomAffiche, aVerifier: fiche.aVerifier) {
            PastilleTeinte(libelle: TextesBadgesCS.sansCompte, badge: "badge-gray", compacte: true)
        } sections: {
            SectionDeFiche(titre: TextesFiches.identite) { identite }
            SectionsLotsEtBaux(lots: fiche.lots, baux: fiche.baux, source: source)
            SectionAcces(acces: fiche.acces, vers: .lot, source: source)
        }
    }

    private var identite: some View {
        Carte {
            VStack(alignment: .leading, spacing: 8) {
                if !fiche.liens.isEmpty {
                    LigneFiche(libelle: TextesFiches.lien, valeur: fiche.liens.joined(separator: ", "))
                }
                ForEach(fiche.courriels, id: \.self) { CoordonneesView(email: $0, telephone: nil) }
                ForEach(fiche.telephones, id: \.self) { CoordonneesView(email: nil, telephone: $0) }
                if !fiche.sources.isEmpty {
                    LigneFiche(
                        libelle: TextesFiches.connuPar,
                        valeur: fiche.sources.map(TextesFiches.source).joined(separator: "\n"))
                }
                ForEach(fiche.comptesDuMemeNom, id: \.self) { compte in
                    LigneVersFiche(libelle: TextesFiches.compteAuMemeNom, personne: compte, source: source)
                }
                if let avertissement = fiche.avertissement {
                    LigneFiche(libelle: TextesFiches.aSavoir, valeur: avertissement)
                }
            }
        }
    }
}
