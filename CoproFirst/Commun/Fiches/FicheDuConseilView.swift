// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une fiche du conseil ouverte (`CadreFiche.svelte`, #746) : celle d'une personne, avec ou sans compte, ou d'un
/// lot, chargée puis montrée. Une fiche en ouvre une autre (`SuiteDeFiches`) ; le retour ramène à la précédente.
struct FicheDuConseilView: View {
    let cible: FicheAOuvrir
    let source: SourceDesFiches
    /// Ce que dit un geste fait sur la fiche.
    @State private var avis = AvisDuGeste()
    @Environment(\.palette) private var palette

    var body: some View {
        let (service, installation) = (source.service, source.installation)
        Group {
            switch cible {
            case .personne(let compte):
                Chargement(
                    charger: { try await service.fichePersonne(compte, dans: installation) },
                    contenu: { fiche, relire in
                        FicheDePersonneView(fiche: fiche, source: source, avis: avis, relire: relire)
                    },
                    squelette: { SqueletteDeFiche() })
            case .lot(let lot):
                Chargement(
                    charger: { try await service.ficheLot(lot, dans: installation) },
                    contenu: { fiche, _ in FicheDeLotView(fiche: fiche, source: source) },
                    squelette: { SqueletteDeFiche() })
            case .sansCompte(let reference):
                Chargement(
                    charger: { try await service.ficheSansCompte(reference, dans: installation) },
                    contenu: { fiche, _ in FicheSansCompteView(fiche: fiche, source: source) },
                    squelette: { SqueletteDeFiche() })
            }
        }
        // À côté de la liste, choisir une autre ligne garde la vue : l'identité la fait relire.
        .id(cible)
        .environment(\.ficheLue, cible)
        .background(palette.bg)
        .navigationBarTitleDisplayMode(.inline)
        .avisEphemere(avis)
    }
}

private struct CleFicheDeSoi: EnvironmentKey {
    static var defaultValue: Bool { false }
}

extension EnvironmentValues {
    /// La fiche lue par la personne ELLE-MÊME (`soi` du site, #792) : elle s'insère dans sa page, n'a ni « À
    /// vérifier » ni lien vers la fiche d'un lot ou d'une autre personne, et se dit « document personnel ».
    var ficheDeSoi: Bool {
        get { self[CleFicheDeSoi.self] }
        set { self[CleFicheDeSoi.self] = newValue }
    }
}

private struct CleFicheLue: EnvironmentKey {
    static var defaultValue: FicheAOuvrir? { nil }
}

extension EnvironmentValues {
    /// La fiche à l'écran : une ligne qui la nomme ne mène pas à elle-même.
    var ficheLue: FicheAOuvrir? {
        get { self[CleFicheLue.self] }
        set { self[CleFicheLue.self] = newValue }
    }
}

/// Le cadre d'une fiche : son titre, sa situation, ses pastilles, ses sections, puis ce qui est à vérifier et
/// le pied de confidentialité.
struct CadreDeFiche<Pastilles: View, Sections: View>: View {
    let titre: String
    var sousTitre: String?
    let aVerifier: [ConstatDuLot]
    @ViewBuilder let pastilles: () -> Pastilles
    @ViewBuilder let sections: () -> Sections
    @Environment(\.palette) private var palette
    @Environment(\.ficheDeSoi) private var deSoi

    var body: some View {
        if deSoi {
            contenu
        } else {
            ScrollView {
                contenu
                    .padding(Mise.marge)
                    .largeurDeLecture()
            }
        }
    }

    private var contenu: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 8) {
                Text(titre)
                    .font(.titre(.title))
                    .foregroundStyle(palette.text)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("fiche.titre")
                if let sousTitre {
                    Text(sousTitre).font(.subheadline).foregroundStyle(palette.textMuted)
                }
                FlowCapsules {
                    pastilles()
                    if !aVerifier.isEmpty {
                        PastilleTeinte(
                            libelle: TextesFiches.nombreAVerifier(aVerifier.count), badge: "badge-orange",
                            compacte: true)
                    }
                }
            }
            sections()
            if !deSoi {
                SectionDeFiche(
                    titre: TextesFiches.aVerifier, compte: aVerifier.count, vide: aVerifier.isEmpty,
                    messageVide: TextesFiches.rienAVerifier
                ) {
                    Carte { ConstatsDuLot(constats: aVerifier, avecLots: true) }
                        .accessibilityIdentifier("fiche.averifier")
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(TextesFiches.pied(le: .now, deSoi: deSoi))
                if !deSoi { Text(TextesFiches.surLeSite) }
            }
            .font(.footnote)
            .foregroundStyle(palette.textMuted)
            .padding(.top, 12)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("fiche.pied")
        }
    }
}

/// Une section : son titre et son compte, puis ses cartes — ou sa phrase, quand elle n'a rien.
struct SectionDeFiche<Contenu: View>: View {
    let titre: String
    var compte: Int?
    var vide = false
    var messageVide = ""
    @ViewBuilder let contenu: () -> Contenu

    var body: some View {
        Intertitre(titre: titre, compte: compte)
        if vide {
            VideDeFiche(texte: messageVide)
        } else {
            contenu()
        }
    }
}

/// « Aucun dossier. » : une ligne discrète, pas une carte — une fiche en compte souvent plusieurs.
struct VideDeFiche: View {
    let texte: String
    @Environment(\.palette) private var palette

    var body: some View {
        Text(texte).font(.subheadline).foregroundStyle(palette.textMuted)
    }
}

private struct SqueletteDeFiche: View {
    var body: some View {
        CadreDeFiche(
            titre: "Prénom Nom",  // langue : squelette masqué (redacted), jamais lu
            aVerifier: []
        ) {
            EmptyView()
        } sections: {
            ForEach(0..<4, id: \.self) { _ in
                Carte {
                    LigneFiche(
                        libelle: "Un champ",  // langue : squelette masqué (redacted), jamais lu
                        valeur: "Sa valeur")  // langue : squelette masqué (redacted), jamais lu
                }
            }
        }
    }
}
