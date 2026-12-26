// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SafariServices
import SwiftUI

/// Une page du site que l'app ne porte pas, dans Safari au-dessus de l'app (#18).
///
/// Safari intégré, et non `openURL` : ouvrir dans Safari une adresse que l'app déclare
/// (lien universel) la renverrait à l'app — une boucle. Le contrôleur de Safari ne suit
/// pas les liens universels ; il garde ses cookies à part de ceux de l'app.
struct PageWebView: UIViewControllerRepresentable {
    let url: URL
    @Environment(\.palette) private var palette

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controleur = SFSafariViewController(url: url)
        controleur.preferredControlTintColor = UIColor(palette.primary)
        controleur.dismissButtonStyle = .close
        return controleur
    }

    func updateUIViewController(_ controleur: SFSafariViewController, context: Context) {}
}

/// TOUTE page du site ouverte dans l'app : un lien, demander l'accès (#822), une passkey à enregistrer (#742, #814).
/// Sous l'API simulée, une page simulée : aucun test ne sort sur le réseau, et Safari ne se pilote pas.
struct SiteDansLApp: View {
    let url: URL
    @Environment(Parcours.self) private var parcours

    var body: some View {
        #if DEBUG
        if let simule = parcours.service as? ServiceSimule {
            SiteSimule(url: url, service: simule)
        } else {
            PageWebView(url: url).ignoresSafeArea()
        }
        #else
        PageWebView(url: url).ignoresSafeArea()
        #endif
    }
}

#if DEBUG
/// Le site simulé (`-api-simulee`) : son adresse, et sur les pages où le site enregistre une passkey, le geste
/// qui l'enregistre et referme, comme la personne le ferait — la fermeture suit le chemin réel.
private struct SiteSimule: View {
    let url: URL
    let service: ServiceSimule
    @Environment(\.dismiss) private var fermer

    var body: some View {
        VStack(spacing: 16) {
            Text(verbatim: url.absoluteString).accessibilityIdentifier("site.simule.adresse")
            if [CheminDuSite.passkeyObligatoire, CheminDuSite.profil].contains(url.path()) {
                Button {
                    service.enregistrerLaPasskeySurLeSite()
                    fermer()
                } label: {
                    Text(verbatim: "Passkey enregistrée — fermer")  // langue : page de l'API simulée, jamais servie
                }
                .buttonStyle(.plein)
                .accessibilityIdentifier("passkey.siteSimule.enregistrer")
            }
            Button { fermer() } label: {
                Text(verbatim: "Fermer")  // langue : page de l'API simulée, jamais servie
            }
            .buttonStyle(.contour)
            .accessibilityIdentifier("site.simule.fermer")
        }
        .padding(Mise.marge)
    }
}
#endif
