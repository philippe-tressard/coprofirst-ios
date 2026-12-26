// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Langue » : Automatique, 🇫🇷 Français ou 🇬🇧 English (#540, #546) — entre la saisie
/// d'une affaire et le thème, comme le Profil du site (`ChoixLangue.svelte`, coprofirst#3301).
///
/// Le choix vit sur le COMPTE (`langue`, PATCH /auth/me) : il suit l'utilisateur sur tous
/// ses appareils, et le serveur rend ses messages dans cette langue. « Automatique » n'est
/// AUCUN choix (`""`, l'état de qui n'a rien choisi) : l'appareil décide, ici et au serveur
/// (`Accept-Language`). Ce qui est retenu est le choix du compte, pas la langue appliquée.
/// Trois segments, comme le thème juste en dessous (« Automatique », Clair, Sombre). Le choix
/// enregistré, le profil se relit et l'app entière se redessine dans la nouvelle langue
/// (`langueAppliquee`) : un geste rare, sans animation. Un refus remet le segment où il
/// était, et le dit. L'app sans catalogue anglais : la section se tait.
struct SectionLangue: View {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    /// Le choix en cours d'envoi ; `nil` : celui que le compte a.
    @State private var demande: ChoixLangue?
    @State private var refus: String?

    /// Le choix du compte : une langue embarquée, sinon « Automatique ».
    private var coche: ChoixLangue {
        demande ?? ChoixLangue(servi: parcours.ouverteAJour?.profil?.langue)
    }

    var body: some View {
        if Langue.embarquees.count > 1 {
            Section {
                Picker("Langue de l'interface", selection: Binding(get: { coche }, set: { choisir($0) })) {
                    ForEach(ChoixLangue.offerts, id: \.self) { choix in
                        // Le drapeau décore, le nom se lit : VoiceOver dit
                        // « Français », pas « drapeau : France, Français ».
                        Text(verbatim: choix.segment)
                            .accessibilityLabel(Text(verbatim: choix.nom))
                            .tag(choix)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .gesteEnLigne()
                .disabled(demande != nil)
                .listRowBackground(palette.surface)
                .accessibilityIdentifier("profil.langue")
            } header: {
                Text("Langue").styleLibelle()
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if coche == .automatique {
                        Text(
                            """
                            « Automatique » suit la langue de votre appareil \
                            (actuellement : \(Langue.deLAppareil.nom)).
                            """)
                    }
                    // L'exception des consignes de l'arrivant, que le conseil traduit (#555, coprofirst#3338).
                    Text(
                        """
                        Ce choix vaut pour votre compte, sur tous vos appareils. Les textes rédigés par la \
                        copropriété restent dans leur langue, sauf les consignes de l'arrivant quand le \
                        conseil syndical les a traduites.
                        """)
                    if let refus {
                        Text(refus).foregroundStyle(palette.danger).transition(.opacity)
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: coche)
        }
    }

    private func choisir(_ choix: ChoixLangue) {
        guard choix != coche, demande == nil else { return }
        demande = choix
        refus = nil
        Task {
            do {
                try await parcours.serviceProfil.choisirLangue(choix.langue, dans: installation)
                // Le choix enregistré s'applique AUSSITÔT, au profil gardé : une relecture qui
                // échouerait (`rafraichirProfil` se tait) ne laisse pas le compte en anglais et
                // l'app en français. La relecture suit, pour le reste du profil.
                if let ouverte = parcours.ouverteAJour, var profil = ouverte.profil {
                    profil.langue = choix.langue?.rawValue ?? ""
                    parcours.connues.noter(profil, pour: ouverte)
                }
                await parcours.rafraichirProfil()
            } catch {
                refus = ErreurService.phrase(error, sinon: Langue.texte("La langue n'a pas pu être enregistrée"))
            }
            demande = nil
        }
    }
}

/// Un choix de Profil › Langue : « Automatique » (aucun choix, l'appareil décide) ou une langue
/// embarquée. « Automatique » part au serveur en `""`, jamais en mot.
enum ChoixLangue: Hashable {
    case automatique
    case langue(Langue)

    /// Les choix offerts : « Automatique » d'abord, puis chaque langue embarquée.
    static var offerts: [ChoixLangue] { [.automatique] + Langue.embarquees.map(ChoixLangue.langue) }

    /// Le choix que dit `langue` du profil servi : une langue embarquée, sinon « Automatique ».
    init(servi: String?) {
        if let servi, let langue = Langue(rawValue: servi), Langue.embarquees.contains(langue) {
            self = .langue(langue)
        } else {
            self = .automatique
        }
    }

    var langue: Langue? {
        if case .langue(let langue) = self { return langue }
        return nil
    }

    /// Le nom affiché : celui de la langue dans sa langue, « Automatique » dans la langue appliquée.
    var nom: String { langue?.nom ?? Langue.texte("Automatique") }

    /// Le segment : le drapeau d'une langue avant son nom. « Automatique » n'a aucun signe — avec
    /// le globe du site, il se coupait sur un iPhone (#815).
    var segment: String { langue.map { "\($0.drapeau) \(nom)" } ?? nom }
}
