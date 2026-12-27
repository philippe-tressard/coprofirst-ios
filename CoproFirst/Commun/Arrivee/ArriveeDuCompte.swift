// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qu'une personne a déclaré, lu par le CONSEIL (`ArriveeDuCompte.svelte`) : à la validation de son compte et
/// sur sa fiche. `nil` à la construction : la résidence ne le sert pas, ou ce profil n'a pas de question.
@MainActor
@Observable
final class ArriveeDuCompte {
    let compte: Int
    let questions: QuestionsDArrivee
    private let service: any ServiceArrivee
    private let installation: Installation
    private(set) var lue: ArriveeDeclaree?
    private(set) var erreur: String?
    private(set) var enCours = false
    /// Les lots de la société que le conseil dit être à cette personne : aucun d'avance.
    var retenus: Set<Int> = []

    init?(compte: Int, statut: String, service: any Sendable, installation: Installation) {
        let questions = QuestionsDArrivee(statut: statut)
        guard !questions.aucune, let service = installation.arrivees(par: service) else { return nil }
        self.compte = compte
        self.questions = questions
        self.service = service
        self.installation = installation
    }

    func lire() async {
        do {
            poser(try await service.arrivee(duCompte: compte, dans: installation))
        } catch {
            if lue == nil { erreur = ErreurService.phrase(error, sinon: TextesArrivee.illisibles) }
        }
    }

    /// Compléter sur les réponses LUES à l'ouverture de la feuille : si la personne a répondu depuis, le serveur
    /// refuse, et la feuille rouverte montre les nouvelles.
    func completer(_ envoyee: SaisieArrivee.Envoyee, version: String) async throws {
        do {
            poser(try await service.completer(envoyee, version: version, duCompte: compte, dans: installation))
        } catch {
            await lire()
            throw error
        }
    }

    /// Un bien, ou toute la déclaration (`nil`).
    func traiter(_ bien: Int?) async throws {
        try await faire { try await service.traiter(bien: bien, duCompte: compte, dans: installation) }
    }

    func rattacher() async throws {
        let lignes = retenus.sorted()
        try await faire {
            try await service.confirmer(lotsDeSociete: lignes, duCompte: compte, dans: installation)
        }
    }

    private func faire(_ geste: () async throws -> ArriveeDeclaree) async throws {
        enCours = true
        defer { enCours = false }
        poser(try await geste())
    }

    /// La société corrigée propose d'autres lots : une case qui ne se voit plus ne part pas.
    private func poser(_ neuve: ArriveeDeclaree) {
        withAnimation(.snappy) {
            lue = neuve
            erreur = nil
            retenus.formIntersection(neuve.lotsDeSociete.map(\.id))
        }
    }
}

/// Les réponses, « non précisé » compris, et « Compléter ».
struct ReponsesDuCompte: View {
    let arrivee: ArriveeDuCompte
    /// Faux pour un compte fermé : le serveur refuse d'y ajouter une réponse.
    var modifiable = true
    /// Une fois la feuille refermée sur des réponses enregistrées.
    var complete: () -> Void = {}
    @State private var aCompleter: ArriveeDeclaree?
    @State private var enregistre = false
    @Environment(\.palette) private var palette

    var body: some View {
        if let lue = arrivee.lue {
            ForEach(lue.lignes(arrivee.questions, pourLeConseil: true)) { ligne in
                LigneFiche(libelle: ligne.libelle, valeur: ligne.valeur)
            }
            if modifiable {
                Button { aCompleter = lue } label: {
                    Text(TextesArrivee.completer).frame(minHeight: Mise.cible).contentShape(.rect)
                }
                    .gesteEnLigne()
                    .accessibilityIdentifier("arrivee.completer")
                    .sheet(item: $aCompleter, onDismiss: refermee) { lue in
                        FeuilleArrivee(questions: arrivee.questions, lue: lue, parLeConseil: true) { envoyee in
                            try await arrivee.completer(envoyee, version: lue.version)
                            enregistre = true
                        }
                        .feuilleACrans()
                    }
            }
        } else if let erreur = arrivee.erreur {
            Text(erreur).font(.subheadline).foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("arrivee.illisible")
        } else {
            ProgressView().frame(maxWidth: .infinity)
        }
    }

    private func refermee() {
        guard enregistre else { return }
        enregistre = false
        complete()
    }
}

/// Les lots que le fichier du syndic met au nom de la société déclarée (`LignesDeSociete.svelte`) : proposés, le
/// nom du fichier à côté, jamais cochés d'avance.
struct LotsDeLaSociete: View {
    @Bindable var arrivee: ArriveeDuCompte
    @Environment(\.palette) private var palette

    var body: some View {
        ForEach(arrivee.lue?.lotsDeSociete ?? []) { lot in
            let coche = arrivee.retenus.contains(lot.id)
            LigneACocher(coche: coche, identifiant: "arrivee.societe.\(lot.id)") {
                if coche { arrivee.retenus.remove(lot.id) } else { arrivee.retenus.insert(lot.id) }
            } contenu: {
                Text([lot.nomDuLot, lot.nomDuFichier].joined(separator: Separateur.tiret))
                    .foregroundStyle(palette.text)
            }
        }
    }
}
