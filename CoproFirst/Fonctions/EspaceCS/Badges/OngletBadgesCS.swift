// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// « Badges & télécommandes » (onglet `badges`, `BadgesCopropriete.svelte`) : qui
/// détient quoi. La recherche en tête (code, porteur, lot), le type dessous, puis le
/// parc, rangé par porteur — la question qu'on pose à cette liste est « que détient
/// cette personne ».
///
/// Consultation seule dans l'app : enregistrer, corriger, exporter et retirer un accès
/// se font sur le site (la note de `Parite/PARITE.md` le dit).
struct OngletBadgesCS: OngletDePage {
    let contexte: ContexteOnglet
    @State private var parc: [AccesDuParc]?
    @State private var erreur: String?
    @State private var recherche = ""
    @State private var type: TypeAcces?
    @Environment(\.palette) private var palette

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        if let service = contexte.serviceBadges {
            contenu(service)
                .task(id: contexte.actualisation) { await charger(service) }
        } else {
            MessageErreur(texte: TextesOnglets.serviceAbsent)
        }
    }

    @ViewBuilder
    private func contenu(_ service: any ServiceBadgesCS) -> some View {
        if let parc {
            VStack(alignment: .leading, spacing: 16) {
                EcartsDuParc(
                    service: service, installation: contexte.installation, actualisation: contexte.actualisation)
                liste(parc)
            }
        } else if let erreur {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesBadgesCS.erreurTitre).font(.headline).foregroundStyle(palette.text)
                MessageErreur(texte: erreur) { Task { await charger(service) } }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { _ in
                    CarteAccesDuParc(acces: TextesBadgesCS.exempleSquelette)
                }
            }
            .redacted(reason: .placeholder)
            .accessibilityLabel("Chargement")
        }
    }

    @ViewBuilder
    private func liste(_ parc: [AccesDuParc]) -> some View {
        if parc.isEmpty {
            ContentUnavailableView(
                TextesBadgesCS.videTitre, systemImage: "key.slash", description: Text(TextesBadgesCS.videMessage))
        } else {
            let filtres = filtrer(parc)
            VStack(alignment: .leading, spacing: 12) {
                ChampRecherche(
                    texte: $recherche, indication: TextesBadgesCS.recherche, identifiant: "cs.badges.recherche")
                FiltreTypes(type: $type)
                if filtres.isEmpty {
                    Text(TextesBadgesCS.aucunResultat).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                LazyVStack(spacing: 10) {
                    ForEach(filtres) { CarteAccesDuParc(acces: $0) }
                }
                Text(TextesBadgesCS.compte(filtres.count, sur: parc.count))
                    .font(.footnote)
                    .foregroundStyle(palette.textMuted)
                    .accessibilityIdentifier("cs.badges.compte")
            }
            .animation(.snappy(duration: 0.2), value: filtres.map(\.id))
        }
    }

    private func filtrer(_ parc: [AccesDuParc]) -> [AccesDuParc] {
        parc.filter { acces in
            (type == nil || acces.type == type)
                && Recherche.contientTousLesMots([acces.code, acces.porteurNom, acces.lotLibelle], recherche)
        }
        .sorted(by: AccesDuParc.parPorteur)
    }

    private func charger(_ service: any ServiceBadgesCS) async {
        do {
            parc = try await service.parc(contexte.installation)
            erreur = nil
        } catch {
            if parc == nil { erreur = ErreurService.phrase(error, sinon: TextesBadgesCS.erreurTitre) }
        }
    }
}

/// Le filtre « Type » : Tous, puis les familles du site (`TYPES_ACCES`, généré).
private struct FiltreTypes: View {
    @Binding var type: TypeAcces?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(TextesBadgesCS.type).styleLibelle()
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    Pastille(libelle: TextesBadgesCS.tous, retenue: type == nil) { type = nil }
                    ForEach(TypeAcces.allCases) { option in
                        Pastille(libelle: option.libelle, retenue: type == option) {
                            withAnimation(.snappy(duration: 0.2)) { type = type == option ? nil : option }
                        }
                        .accessibilityIdentifier("cs.badges.type.\(option.rawValue)")
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .sensoryFeedback(.selection, trigger: type)
        }
    }
}

/// Les mots de l'onglet, repris du site (`BadgesCopropriete.svelte`).
enum TextesBadgesCS {
    static var recherche: String { Langue.texte("4521, Dupont, appartement 12…") }
    static var type: String { Langue.texte("Type") }
    static var tous: String { Langue.texte("Tous") }
    static var erreurTitre: String { Langue.texte("Impossible d’afficher les badges") }
    static var videTitre: String { Langue.texte("Aucun badge enregistré") }
    static var videMessage: String {
        Langue.texte("Les badges apparaissent ici une fois l’import Excel résolu, ou déclarés par leurs porteurs.")
    }
    static var aucunResultat: String { Langue.texte("Aucun badge ne correspond à cette recherche.") }
    static var chezLocataire: String { Langue.texte("Confié au locataire") }
    static var sansCompte: String { Langue.texte("Sans compte") }
    static var prestataire: String { Langue.texte("Prestataire") }
    static var exceptionCS: String { Langue.texte("Exception CS") }
    static var commentaire: String { Langue.texte("Commentaire") }

    /// « Modifié le 18/12/2026 par Prénom NOM » (le site, en infobulle), ou « Modifié le 18/12/2026 » quand
    /// l'auteur n'est pas connu (accès modifié avant le 18/12/2026) ; rien sans date servie (#719).
    static func modification(le date: Date?, par auteur: String?) -> String? {
        guard let date else { return nil }
        let quand = FormatsDuSite.dateCourte(date)
        guard let auteur else { return Langue.texte("Modifié le \(quand)") }
        return Langue.texte("Modifié le \(quand) par \(auteur)")
    }

    /// L'indication de l'en-tête d'un encart d'écarts (`EnTeteDepliable`).
    static var deplierEcarts: String { Langue.texte("Déplie les écarts") }
    static var replierEcarts: String { Langue.texte("Replie les écarts") }

    /// Le compte d'un encart replié : « 1 constat », « 3 constats ».
    static func constats(_ n: Int) -> String {
        let nombre = FormatsDuSite.nombre(n)
        return n > 1 ? Langue.texte("\(nombre) constats") : Langue.texte("\(nombre) constat")
    }

    /// Le titre de l'encart des écarts d'un type d'accès (`ConstatsBadges.svelte`).
    static func ecarts(_ type: TypeAcces) -> String {
        switch type {
        case .vigik: Langue.texte("Écarts entre les badges et leurs lots")
        case .telecommande: Langue.texte("Écarts entre les télécommandes et leurs accès fixes")
        }
    }

    static func compte(_ n: Int, sur total: Int) -> String {
        let nombre = FormatsDuSite.nombre(n)
        guard n != total else { return n > 1 ? Langue.texte("\(nombre) badges") : Langue.texte("\(nombre) badge") }
        let sur = FormatsDuSite.nombre(total)
        return n > 1 ? Langue.texte("\(nombre) badges sur \(sur)") : Langue.texte("\(nombre) badge sur \(sur)")
    }

    static let exempleSquelette = AccesDuParc(
        type: .vigik, numero: 0, code: "0000",
        porteurNom: "Prénom Nom",  // langue : squelette masqué (redacted), jamais lu
        porteurRang: 0, porteurId: nil,
        lotLibelle: "Lot 00 — appartement",  // langue : squelette masqué (redacted), jamais lu
        statut: "actif", chezLocataire: false)
}
