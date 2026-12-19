// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Les textes du Carnet d'entretien, comme le site les écrit (`CarnetEntretien.svelte`), résolus
/// dans la langue appliquée à chaque lecture (#540).
enum TextesCarnet {
    static var aide: String {
        Langue.texte("""
            Ce que la copropriété a fait entretenir, réparer et contrôler. Il est constitué automatiquement \
            à partir des contrats, des entretiens terminés et des dossiers résolus du bâti, rangés sous \
            l'équipement que le conseil syndical désigne — rien n'y est saisi à la main. Une question ou une \
            nuisance n'y figure pas.
            """)
    }
    static var sansEquipement: String { Langue.texte("Sans équipement rattaché") }
    static var vide: String {
        Langue.texte("Aucun contrat, aucune intervention terminée ni aucun ticket résolu pour ce périmètre.")
    }
    static var perimetre: String { Langue.texte("Périmètre") }
    static var tous: String { Langue.texte("Toute la résidence") }
    /// Le bilan de l'exercice (conseil syndical) reste sur le site pour l'instant.
    static var bilanSurLeSite: String {
        Langue.texte("Le bilan de l'exercice, réservé au conseil syndical, se consulte sur le site.")
    }

    /// « 2 visites attendues » : le compte, mis en valeur dans `echeanceDepassee`. Une clé par
    /// nombre : l'anglais a son pluriel.
    static func visitesAttendues(_ n: Int, dans langue: Langue? = nil) -> String {
        n > 1
            ? Langue.texte("\(String(n)) visites attendues", dans: langue)
            : Langue.texte("1 visite attendue", dans: langue)
    }

    /// « ⚠️ **2 visites attendues** dont l'échéance est dépassée : » — UNE phrase, le compte en
    /// gras par sa variable : l'anglais a son ordre (`{visites} past their due date:`, la phrase
    /// entière du site, `PhraseBalisee`, coprofirst#3422, #624).
    static func echeanceDepassee(_ n: Int, dans langue: Langue? = nil) -> AttributedString {
        let visites = visitesAttendues(n, dans: langue)
        var phrase = AttributedString(Langue.texte("\(visites) dont l'échéance est dépassée :", dans: langue))
        if let valeur = phrase.range(of: visites) { phrase[valeur].inlinePresentationIntent = .stronglyEmphasized }
        return AttributedString("⚠️ ") + phrase
    }
    /// Sous « Contrat », dans la gouttière : un contrat qui n'a pas encore commencé (#259).
    static var aVenir: String { aVenir(dans: nil) }
    static func aVenir(dans langue: Langue?) -> String { Langue.texte("À venir", dans: langue) }

    /// Où mène une entrée (`ORIGINES`) : « Ouvrir l'affaire : … ». Une origine inconnue de l'app
    /// (#444) n'est pas rangée en affaire : son lien s'ouvre sur le site (#450).
    static func nature(_ origine: String) -> Gouttiere.Nature {
        switch origine {
        case "contrat": .contrat
        case "intervention": .intervention
        case "affaire": .affaire
        default: .autre
        }
    }
}

/// L'onglet « Carnet d'entretien » : ce qui a été entretenu, réparé et contrôlé,
/// rangé par équipement ; les visites en retard en tête. Réservé aux propriétaires
/// et au conseil syndical (l'onglet ne s'ouvre qu'à eux).
struct CarnetView: View {
    let installation: Installation
    let service: any ServiceResidence
    let droits: DroitsOnglet
    @Environment(\.palette) private var palette
    @State private var perimetre: String?
    @State private var perimetres: [Perimetre] = []

    var body: some View {
        let service = service
        let installation = installation
        let perimetre = perimetre
        Chargement(
            charger: { try await service.carnet(perimetre: perimetre, dans: installation) },
            contenu: { carnet, recharger in
                ScrollView {
                    contenu(carnet).padding(.horizontal, Mise.marge).padding(.vertical, 16)
                }
                .actualisable { recharger() }
            },
            squelette: {
                ScrollView {
                    contenu(ContenuCarnet(entrees: Apercu.carnet, libellesEquipements: [:])).padding(Mise.marge)
                }
            }
        )
        // Le filtre est servi par le serveur (`?perimetre=`) : changer de périmètre recharge.
        .id(perimetre)
        .task { perimetres = (try? await service.perimetres(installation)) ?? [] }
    }

    private func contenu(_ carnet: ContenuCarnet) -> some View {
        LazyVStack(alignment: .leading, spacing: 20) {
            Text(TextesCarnet.aide).font(.subheadline).foregroundStyle(palette.textMuted)
            if !perimetres.isEmpty { filtre(compte: carnet.entrees.count) }
            if droits.cs {
                Label(TextesCarnet.bilanSurLeSite, systemImage: "chart.bar")
                    .font(.footnote)
                    .foregroundStyle(palette.textMuted)
            }
            if !carnet.enAlerte.isEmpty { EncartAlerte(entrees: carnet.enAlerte) }
            if carnet.entrees.isEmpty { RubriqueVide(texte: TextesCarnet.vide) }
            ForEach(carnet.groupes, id: \.titre) { groupe in
                VStack(alignment: .leading, spacing: 10) {
                    EnTeteRubrique(titre: groupe.titre, compte: groupe.entrees.count)
                    ForEach(groupe.entrees) { CarteEntree(entree: $0, installation: installation) }
                }
            }
        }
    }

    private func filtre(compte: Int) -> some View {
        Menu {
            Picker(TextesCarnet.perimetre, selection: $perimetre) {
                Text(TextesCarnet.tous).tag(String?.none)
                ForEach(perimetres) { Text($0.libelle).tag(Optional($0.code)) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease.circle")
                Text(perimetres.first { $0.code == perimetre }?.libelle ?? TextesCarnet.tous)
                Text(FormatsDuSite.nombre(compte)).monospacedDigit().fontWeight(.bold)
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .frame(minHeight: Mise.cible)
            .foregroundStyle(palette.text)
            .background(palette.surface, in: .capsule)
            .overlay { Capsule().strokeBorder(palette.border, lineWidth: 1) }
        }
        .accessibilityLabel(TextesCarnet.perimetre)
        .accessibilityValue(perimetres.first { $0.code == perimetre }?.libelle ?? TextesCarnet.tous)
        .sensoryFeedback(.selection, trigger: perimetre)
    }
}

/// L'alerte en TÊTE : ce que le carnet apprend et que rien d'autre ne dit.
private struct EncartAlerte: View {
    let entrees: [EntreeCarnet]
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(TextesCarnet.echeanceDepassee(entrees.count))
            ForEach(entrees) { entree in
                Text("• \(entree.libelle)" + (entree.alerte.map { "\(Separateur.tiret)\($0)" } ?? ""))
                    .font(.subheadline)
            }
        }
        .foregroundStyle(palette.warningTexte)
        .encartAvertissement()
        .accessibilityElement(children: .combine)
    }
}

/// Une entrée du carnet : la date et l'origine en gouttière, le libellé, l'extrait
/// du texte (HTML, par la porte `TexteDuSite`), le détail, l'alerte et le numéro.
private struct CarteEntree: View {
    let entree: EntreeCarnet
    let installation: Installation
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var ouvrir

    /// Une affaire s'ouvre dans l'app ; un contrat ou une intervention, sur le site
    /// (Prestataires n'est pas encore porté).
    private var affaire: Int? {
        guard entree.origine == "affaire", let lien = entree.lien else { return nil }
        return CheminDuSite.affaire(chemin: lien)
    }

    var body: some View {
        let gouttiere = Gouttiere(
            nature: TextesCarnet.nature(entree.origine), date: entree.jour,
            mention: entree.aVenir ? TextesCarnet.aVenir : nil)
        CarteAGouttiere(gouttiere: gouttiere) {
            Text(entree.libelle).font(.headline).foregroundStyle(palette.text)
            if let extrait = entree.extrait, !extrait.isEmpty {
                Text(TexteDuSite.apercu(extrait)).font(.subheadline).lineLimit(3).foregroundStyle(palette.textMuted)
            }
            if let detail = entree.detail, !detail.isEmpty {
                Text(detail).font(.subheadline).foregroundStyle(palette.textMuted)
            }
            HStack(spacing: 8) {
                if let alerte = entree.alerte, !alerte.isEmpty {
                    // Le badge orange du site (`badge-orange`).
                    PastilleTeinte(libelle: "⚠️ \(alerte)", badge: "badge-orange", compacte: true)
                }
                if let numero = entree.numero { PastilleTeinte.neutre("#\(numero)") }
            }
            lien
        }
        .rangeeChoisie(affaire.map(DestinationResidence.affaire))
    }

    @ViewBuilder
    private var lien: some View {
        if let affaire {
            LienDeFiche(valeur: DestinationResidence.affaire(affaire)) {
                Label("Voir le dossier", systemImage: "arrow.right").labelStyle(.titleAndIcon)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.primary)
            .frame(minHeight: Mise.cible)
        } else if let chemin = entree.lien, let adresse = URL(string: chemin, relativeTo: installation.adresse) {
            Button {
                ouvrir(adresse.absoluteURL)
            } label: {
                Label("Ouvrir sur le site", systemImage: "safari")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(palette.primary)
            .frame(minHeight: Mise.cible)
        }
    }
}
