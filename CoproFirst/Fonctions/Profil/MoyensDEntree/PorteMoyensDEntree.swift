// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La PORTE d'après réinitialisation (#868) : les passkeys et les comptes liés, une ligne chacun, à
/// garder ou à retirer. Rien n'est choisi d'avance et « Enregistrer » attend une réponse par ligne.
/// Le serveur ne la tient pas : « Plus tard » laisse entrer, et la question revient à la connexion
/// suivante (`Parcours.moyensARevoir`). Comme l'Android (#758).
struct PorteMoyensDEntree: View {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    /// La réponse de chaque ligne, par sa clé : un refus relit la liste sans les perdre.
    @State private var reponses: [String: Bool] = [:]
    @State private var motDePasse = ""
    @State private var envoi = false
    @State private var refus: String?

    var body: some View {
        PorteDeResidence(installation: installation, plusTard: envoi ? {} : { parcours.moyensARevoir = nil }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    EnTeteDeFormulaire(titre: TextesMoyens.titre, identifiant: "moyens.titre")
                    Text(TextesMoyens.aide)
                        .foregroundStyle(palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    if let service = parcours.service.moyens {
                        Chargement(
                            charger: { try await service.moyensDEntree(installation) },
                            contenu: { moyens, relire in formulaire(moyens, service: service, relire: relire) },
                            squelette: { Text(TextesMoyens.consequence) })
                    }
                }
                .padding(Mise.marge)
                .largeurDeLecture()
            }
            .background(palette.bg)
            // Le titre est dans le contenu, comme les autres portes (#411).
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func formulaire(
        _ moyens: [MoyenDEntree], service: any ServiceMoyensDEntree, relire: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(moyens) { moyen in ligne(moyen) }
            Text(TextesMoyens.consequence)
                .font(.footnote)
                .foregroundStyle(palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            SecureField(TextesMoyens.motDePasse, text: $motDePasse)
                .textContentType(.password)
                .padding(.horizontal, 14)
                .frame(minHeight: Mise.cible)
                .surface(contour: palette.borderChamp)
                .accessibilityIdentifier("moyens.motDePasse")
            if let refus { MessageErreur(texte: refus) }
            Button {
                Task { await envoyer(moyens, service: service, relire: relire) }
            } label: {
                Text(envoi ? Langue.texte("Enregistrement…") : Langue.texte("Enregistrer"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plein)
            .disabled(envoi || motDePasse.isEmpty || !moyens.allSatisfy { reponses[$0.id] != nil })
            .gesteEnLigne()
            .accessibilityIdentifier("moyens.enregistrer")
        }
    }

    private func ligne(_ moyen: MoyenDEntree) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(TextesMoyens.titre(moyen)).font(.headline)
            Text(TextesMoyens.usage(moyen)).font(.footnote).foregroundStyle(palette.textMuted)
            HStack(spacing: 8) {
                ForEach([true, false], id: \.self) { garder in
                    Pastille(
                        libelle: garder ? TextesMoyens.garder : TextesMoyens.retirer,
                        retenue: reponses[moyen.id] == garder
                    ) {
                        if !envoi { withAnimation(.snappy) { reponses[moyen.id] = garder } }
                    }
                    .accessibilityIdentifier("moyens.\(moyen.id).\(garder ? "garder" : "retirer")")
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surface(contour: palette.border)
        // Deux lignes portent les mêmes mots : le groupe dit laquelle.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(TextesMoyens.titre(moyen))
        .sensoryFeedback(.selection, trigger: reponses[moyen.id])
    }

    private func envoyer(
        _ moyens: [MoyenDEntree], service: any ServiceMoyensDEntree, relire: () -> Void
    ) async {
        envoi = true
        defer { envoi = false }
        do {
            let profil = try await service.repondreAuxMoyens(
                motDePasse: motDePasse, garder: moyens.filter { reponses[$0.id] == true },
                retirer: moyens.filter { reponses[$0.id] == false }, dans: installation)
            parcours.moyensRepondus(profil, dans: installation)
        } catch {
            refus = ErreurService.depuis(error).phrase
            relire()
        }
    }
}
