// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La PORTE de la passkey à enregistrer (#742, coprofirst#3823) : l'administrateur inscrit
/// depuis coprofirst v4.17.0 n'a d'autre geste que d'enregistrer sa passkey — le serveur lui
/// refuse tout le reste (403 `passkey_a_enregistrer`). L'app ne la crée pas : la page du site
/// l'enregistre (`CheminDuSite.passkeyObligatoire`), ouverte dans Safari, DANS l'app
/// (`SiteDansLApp`, jamais `openURL`). La page fermée, le compte se relit : le drapeau tombé,
/// la porte se lève (`RacineView`). Tirer vers le bas relit aussi. Comme l'Android (#638).
struct PortePasskeyAEnregistrer: View {
    let installation: Installation
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    /// La page du site ouverte par la porte ; sa fermeture, et elle seule, relit le compte.
    @State private var site: PageWeb?

    var body: some View {
        PorteDeResidence(installation: installation) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    EnTeteDeFormulaire(titre: TextesPortePasskey.titre, identifiant: "passkey.titre")
                    Text(TextesPortePasskey.aide)
                        .foregroundStyle(palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        site = PageWeb(url: CheminDuSite.adresse(
                            chemin: CheminDuSite.passkeyObligatoire, sur: installation.adresse))
                    } label: {
                        Text("Ouvrir le site").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plein)
                    .accessibilityIdentifier("passkey.ouvrirLeSite")
                    Text(TextesPortePasskey.retour)
                        .font(.footnote)
                        .foregroundStyle(palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Mise.marge)
                .largeurDeLecture()
            }
            .background(palette.bg)
            // Le titre est dans le contenu, comme la porte du mot de passe (#411).
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(
            item: $site, onDismiss: { Task { await parcours.rafraichirProfil() } },
            content: { page in SiteDansLApp(url: page.url) })
    }
}

/// Les mots de la porte, ceux de l'Android (#638) ; le titre est celui du site.
enum TextesPortePasskey {
    static var titre: String { Langue.texte("Enregistrer votre passkey") }

    static var aide: String {
        Langue.texte(
            """
            Votre compte d’administrateur se connecte avec une passkey. Elle s’enregistre sur le site de la \
            résidence : ouvrez-le, connectez-vous, puis enregistrez-la.
            """)
    }

    /// Le site s'ouvre DANS l'app : on le ferme, on ne « revient » pas (l'Android quitte l'app).
    static var retour: String {
        Langue.texte("Une fois la passkey enregistrée, fermez la page : la résidence s’ouvre.")
    }
}
