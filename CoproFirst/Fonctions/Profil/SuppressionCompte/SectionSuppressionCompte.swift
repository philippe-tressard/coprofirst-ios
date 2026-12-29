// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Supprimer mon compte », sous « Vos droits (RGPD) » du Profil — le même geste que le
/// site (`SuppressionCompte.svelte`, coprofirst#2699) et ce qu'exige la revue d'Apple
/// (#166). Là où l'installation efface aussitôt (`EtatSuppressionCompte.immediat`, #875), le compte se SUPPRIME et
/// l'app en oublie tout (`Parcours.compteSupprime`) ; ailleurs, la personne DEMANDE et l'administration de la
/// résidence traite. Le délai et ce qui sera effacé sont SERVIS ; l'app ne les écrit nulle part.
struct SectionSuppressionCompte: View {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @State private var etat: EtatSuppressionCompte?
    @State private var erreur: String?
    @State private var formulaire = false
    @State private var envoi = false
    @State private var phrase: String?

    var body: some View {
        Section {
            if let erreur {
                Text("Impossible de lire l'état de votre demande : \(erreur)").font(.footnote)
            } else if let demande = etat?.demande, demande.inconnue {
                // Un statut inconnu de l'app (#450) : la demande se dit, sans geste à offrir.
                Text(demandeEnvoyee(demande) + " \(ReplisServis.etat).")
                    .font(.footnote).foregroundStyle(palette.textMuted)
                    .accessibilityIdentifier("profil.suppression.inconnue")
            } else if let demande = etat?.demande {
                Text(demandeEnvoyee(demande)).font(.footnote).foregroundStyle(palette.textMuted)
                Button("Retirer ma demande") { Task { await retirer() } }
                    .disabled(envoi)
                    .accessibilityIdentifier("profil.suppression.retirer")
            } else if let etat {
                Text(etat.immediat ? TextesSuppressionCompte.immediate : invitation(etat))
                    .font(.footnote).foregroundStyle(palette.textMuted)
                Button(role: .destructive) { formulaire = true } label: {
                    Label(
                        etat.immediat ? TextesSuppressionCompte.titre : TextesSuppressionCompte.demander,
                        systemImage: "person.crop.circle.badge.xmark")
                }
                .accessibilityIdentifier("profil.suppression.demander")
                // La feuille tient au BOUTON, pas à la `Section` : posée sur une section de `List`,
                // SwiftUI la présentait à chaque rangée et le toucher n'ouvrait rien (constaté au
                // simulateur le 13/11/2026, `SuppressionCompteUITests`).
                .sheet(isPresented: $formulaire) {
                    DemandeSuppressionFeuille(etat: etat) { await demander($0) }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
            if let phrase { Text(phrase).font(.footnote).foregroundStyle(palette.textMuted) }
        } header: {
            Text(TextesSuppressionCompte.titre).styleLibelle()
        }
        .listRowBackground(palette.surface)
        // Le contrat aussi : relu à l'ouverture, il peut ouvrir l'effacement immédiat, dont les phrases diffèrent.
        .task(id: Lecture(adresse: installation.adresse, immediat: installation.sert(.suppressionImmediate))) {
            await lire()
        }
    }

    private struct Lecture: Hashable {
        let adresse: URL
        let immediat: Bool
    }

    private func demandeEnvoyee(_ demande: DemandeSuppressionCompte) -> String {
        Langue.texte("Demande de suppression envoyée le \(FormatsDuSite.date(demande.creeLe)).")
            + (demande.delaiJours.map {
                Langue.texte(" L'administration de la résidence la traite sous \($0) jours au plus.")
            } ?? "")
    }

    private func invitation(_ etat: EtatSuppressionCompte) -> String {
        Langue.texte("Vous pouvez demander la suppression de votre compte")
            + (etat.delaiJours.map {
                Langue.texte(" ; l'administration de la résidence la traite sous \($0) jours au plus.")
            } ?? ".")
    }

    private var service: any ServiceSuppressionCompte { parcours.serviceSuppressionCompte }

    private func lire() async {
        do {
            etat = try await service.etatSuppression(installation)
            erreur = nil
        } catch {
            erreur = ErreurService.depuis(error).phrase
        }
    }

    /// `nil` : le geste a abouti ; sinon la phrase à montrer dans la feuille.
    private func demander(_ saisie: SaisieSuppression) async -> String? {
        do {
            switch IssueSuppression(try await service.demanderSuppression(saisie, dans: installation)) {
            case .efface:
                // Rien ne se relit : le serveur a fermé la session avec le compte.
                await parcours.compteSupprime(installation)
            case .conserve:
                phrase = TextesSuppressionCompte.demonstration
            case .demandee:
                phrase = Langue.texte("Demande de suppression envoyée. Un accusé de réception vous est adressé.")
                await lire()
            }
            return nil
        } catch {
            return ErreurService.depuis(error).phrase
        }
    }

    private func retirer() async {
        envoi = true
        defer { envoi = false }
        do {
            try await service.retirerDemandeSuppression(installation)
            phrase = Langue.texte("Demande de suppression retirée : votre compte est conservé.")
            await lire()
        } catch {
            phrase = ErreurService.depuis(error).phrase
        }
    }
}
