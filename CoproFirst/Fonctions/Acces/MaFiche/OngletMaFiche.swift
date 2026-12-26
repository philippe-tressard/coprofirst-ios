// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import QuickLook
import SwiftUI

/// L'onglet « Ma fiche » : la fiche lue par la personne elle-même, et son PDF, qui s'ouvre dans Coup d'œil —
/// de là il se partage. « Tirer pour actualiser » relit l'un et l'autre (la page change l'identité de l'onglet).
struct OngletMaFiche: View {
    let source: SourceDesFiches
    let service: any ServiceMaFiche
    @State private var pdf: URL?
    @State private var apercu: URL?
    @State private var enCours = false
    @State private var erreur: String?
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    init(service: any ServiceMaFiche, installation: Installation) {
        self.service = service
        source = SourceDesFiches(service: service, installation: installation)
    }

    var body: some View {
        let (service, installation) = (service, source.installation)
        Chargement(
            charger: { try await service.maFiche(installation) },
            contenu: { fiche, _ in
                VStack(alignment: .leading, spacing: 12) {
                    export
                    FicheDePersonneView(fiche: fiche, source: source)
                        .environment(\.ficheDeSoi, true)
                }
            },
            squelette: { SqueletteLots().redacted(reason: .placeholder) })
        .quickLookPreview($apercu)
    }

    private var export: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                Task { await exporter() }
            } label: {
                // Pendant la préparation, le sablier du site clignote à la place de l'icône, immobile
                // sous mouvement réduit (coprofirst#4099, #823).
                Label {
                    Text(TextesFiches.exporterEnPDF)
                } icon: {
                    Image(systemName: enCours ? "hourglass" : "square.and.arrow.up")
                        .symbolEffect(.pulse, isActive: enCours && !mouvementReduit)
                }
            }
            .buttonStyle(.contour)
            .disabled(enCours)
            .accessibilityValue(enCours ? TextesFiches.enPreparation : "")
            .gesteEnLigne()
            .accessibilityIdentifier("mafiche.exporter")
            if let erreur { MessageErreur(texte: erreur) }
        }
    }

    private func exporter() async {
        erreur = nil
        if let pdf {
            apercu = pdf
            return
        }
        enCours = true
        defer { enCours = false }
        do {
            let fichier = try await service.pdfDeMaFiche(source.installation)
            pdf = fichier
            apercu = fichier
        } catch {
            self.erreur = ErreurService.phrase(error, sinon: TextesFiches.exportImpossible)
        }
    }
}
