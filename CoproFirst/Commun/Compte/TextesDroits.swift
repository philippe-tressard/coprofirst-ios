// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les textes des droits (#854), au mot près ceux du site (`DroitsRgpd.svelte`, `TelemetrieRGPD.svelte`,
/// coprofirst 4.57.0).
enum TextesDroits {
    static var titre: String { Langue.texte("Vos droits (RGPD)") }

    /// Texte juridique : le français au mot près du site, l'anglais celui accepté par Philippe le 27/12/2026
    /// (coprofirst#4203). Ne rien reformuler sans un nouvel accord.
    static func droits(dans langue: Langue? = nil) -> String {
        Langue.texte(
            """
            Conformément au RGPD, vous pouvez exercer vos droits d'accès, de rectification, d'effacement, de \
            limitation et d'opposition, et votre droit à la portabilité des données traitées avec votre \
            consentement, en écrivant au responsable du traitement à l'adresse indiquée dans la politique de \
            confidentialité. Votre accord pour publier un avis se retire à tout moment depuis l'onglet Avis. \
            En cas de litige, vous pouvez saisir la CNIL.
            """, dans: langue)
    }

    /// Sous le texte traduit seulement : la version française fait foi.
    static func avisDeTraduction(dans langue: Langue? = nil) -> String? {
        guard (langue ?? .courante) != .fr else { return nil }
        return Langue.texte(
            "Cette traduction de courtoisie est donnée pour information : la version française fait foi.",
            dans: langue)
    }

    /// Sous « Refuser la collecte » : ce qui est rattaché au compte, dans les mots et la traduction du site.
    static func noteStatistiques(dans langue: Langue? = nil) -> String {
        Langue.texte(
            """
            Les pages et les onglets que vous ouvrez sont rattachés à votre compte : l'administration du site \
            voit quels écrans servent, qui utilise le site et quels comptes ne viennent plus. Les erreurs, les \
            durées d'affichage et les formulaires ouverts ou envoyés sont comptés sans lien avec votre compte. \
            Ces statistiques ne contiennent aucune donnée personnelle sensible et ne sont jamais partagées avec \
            des tiers. Votre refus arrête toute la collecte tant que vous êtes connecté ; pour effacer ce qui est \
            déjà rattaché à votre compte, utilisez le bouton ci-dessous.
            """, dans: langue)
    }
}

/// Le texte des droits et le lien vers la politique, écrits une fois (`TexteDroitsRgpd.svelte`) : au Profil, et
/// sous la question de la mesure d'audience à l'ouverture (coprofirst#4255).
struct TexteDesDroits: View {
    let installation: Installation
    @Environment(\.palette) private var palette

    var body: some View {
        Text(TextesDroits.droits())
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .accessibilityIdentifier("profil.droits")
        if let avis = TextesDroits.avisDeTraduction() {
            Text(avis).font(.caption).italic().foregroundStyle(palette.textMuted)
                .accessibilityIdentifier("profil.droits.avis")
        }
        Link(
            "Politique de confidentialité",
            destination: CheminDuSite.adresse(
                chemin: CheminDuSite.politiqueDeConfidentialite, sur: installation.adresse))
    }
}
