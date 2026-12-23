// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Message de bienvenue » (`BienvenueLocataire.svelte`, coprofirst#3935, #760) : le conseil annonce un
/// nouveau locataire au fil d'actualité, et au groupe WhatsApp si la case est cochée — jamais d'office, toute
/// la résidence le lit. La feuille dit ce qu'il annonce, et qu'il ne se publie qu'une fois par personne : le
/// serveur refuse le second envoi, et le bouton qui l'ouvre disparaît (`Bail.aAccueillir`).
struct BienvenueView: View {
    let bail: Bail
    let installation: Installation
    let service: any ServiceArrivants
    let fait: (PhraseAvis) -> Void
    @State private var auGroupe = false
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        FeuilleDeSaisie(titre: TextesBienvenue.titreDeFeuille, erreur: erreur) {
            Section {
                Text(TextesBienvenue.question(bail.nomLocataire))
            } footer: {
                Text(TextesBienvenue.annonce)
            }
            Section {
                Toggle(TextesBienvenue.auGroupe, isOn: $auGroupe)
                    .accessibilityIdentifier("bail.bienvenue.groupe")
            } footer: {
                Text(TextesBienvenue.auGroupeAide)
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesBienvenue.publier, identifiant: "bail.bienvenue.publier",
                envoyer: envoyer)
        }
        .disabled(envoi)
    }

    private func envoyer() async {
        envoi = true
        defer { envoi = false }
        do {
            let parti = try await service.accueillir(bail: bail.id, auGroupe: auGroupe, dans: installation)
            fait(TextesBienvenue.publie(demandeAuGroupe: auGroupe, parti: parti))
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}

extension Bail {
    /// Le conseil peut accueillir la personne de ce bail (`aAccueillir` du site) : bail en cours, nommée, sans
    /// message déjà publié, et entrée depuis moins de deux mois — ce que le serveur refuserait ne s'offre pas.
    var aAccueillir: Bool {
        !termine && bienvenuePubliee == false && !arriveeAncienne && locataireNomServi?.nulSiVide != nil
    }
}

/// Les mots du message de bienvenue, ceux du site.
enum TextesBienvenue {
    static var titre: String { Langue.texte("Message de bienvenue") }
    /// Court : entre « Annuler » et « Publier », « Message de bienvenue » se coupait.
    static var titreDeFeuille: String { Langue.texte("Bienvenue") }
    static var bouton: String { "👋 " + titre }
    static var publier: String { Langue.texte("Publier") }
    static var auGroupe: String { Langue.texte("Partager sur le groupe") }
    static var auGroupeAide: String {
        Langue.texte("Le message est publié sur le groupe WhatsApp de la copropriété.")
    }
    static var annonce: String {
        Langue.texte("""
            Il annonce son nom et son bâtiment à la résidence, sans courriel, téléphone ni numéro de lot. \
            Il ne se publie qu'une fois.
            """)
    }

    /// UNE phrase, le nom en gras par sa variable (`GesteEnPlace` du site).
    static func question(_ nom: String) -> AttributedString {
        var phrase = AttributedString(
            Langue.texte("Publier le message de bienvenue de \(nom) dans le fil d'actualité ?"))
        if let valeur = phrase.range(of: nom) { phrase[valeur].inlinePresentationIntent = .stronglyEmphasized }
        return phrase
    }

    /// La case cochée n'est pas l'envoi : la diffusion au groupe peut être éteinte, et l'avis le dit.
    static func publie(demandeAuGroupe: Bool, parti: Bool) -> PhraseAvis {
        guard demandeAuGroupe, !parti else { return PhraseAvis(texte: Langue.texte("Message de bienvenue publié")) }
        return PhraseAvis(
            texte: Langue.texte("""
                Message de bienvenue publié. La diffusion WhatsApp est désactivée : rien n'y est parti.
                """),
            ton: .info)
    }
}
