// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'onglet « Fiche » : la résidence, puis ses règles, ses plans, son règlement, ses
/// comptes-rendus d'AG et ses diagnostics — dans l'ordre du site, chacun dans son bandeau (#936). En lecture :
/// la fiche, les documents et les rapports se déposent et se corrigent sur le site.
struct FicheView: View {
    let installation: Installation
    let service: any ServiceResidence
    let droits: DroitsOnglet
    /// La rubrique qui fait la page, dans le carnet du pliable (#278) : le sommaire en montre déjà une à la
    /// fois, un bandeau n'y ajouterait qu'un toucher. `nil` : tout l'onglet.
    var seule: RubriqueFiche?
    let etat: EtatDeLaFiche
    /// Dans le carnet du pliable, la page de la rubrique qu'un lien demande.
    var ouvrir: (RubriqueFiche) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    /// La réserve du locataire s'applique toujours.
    private var ouvertes: [RubriqueFiche] { RubriqueFiche.ouvertes(droits) }

    var body: some View {
        let service = service
        let installation = installation
        Chargement(
            charger: { try await service.fiche(installation) },
            contenu: { contenu, recharger in
                ScrollViewReader { defilement in
                    ScrollView {
                        if let contenu {
                            sections(contenu, defilement, recharger)
                                .padding(.horizontal, Mise.marge)
                                .padding(.vertical, 16)
                        } else {
                            nonConfiguree
                        }
                    }
                    .actualisable { recharger() }
                    .task(id: Demande(cible: etat.cible, page: seule)) { await montrer(contenu, defilement) }
                }
            },
            squelette: {
                ScrollView {
                    sections(Apercu.contenuFiche, nil) {}.padding(Mise.marge)
                }
            }
        )
    }

    /// La fiche jamais saisie : l'état vide du site (« Résidence non configurée »), sans
    /// « Réessayer » — rien ne changera avant que l'administration la saisisse (#645).
    private var nonConfiguree: some View {
        ContentUnavailableView(
            TextesResidence.nonConfiguree, systemImage: "building.2",
            description: Text(TextesResidence.nonConfigureeDetail))
            .padding(.top, 48)
    }

    /// Une pile entière, pas paresseuse : un bandeau sorti de l'écran y cessait d'exister pour VoiceOver
    /// (`OngletMateriel`), et un lien n'aurait rien où défiler.
    private func sections(
        _ contenu: ContenuFiche, _ defilement: ScrollViewProxy?, _ recharger: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            if let seule {
                if ouvertes.contains(seule) {
                    if seule.pliable { EnTeteRubrique(titre: seule.titre) }
                    rubrique(seule, contenu, recharger)
                }
            } else {
                ForEach(ouvertes.filter { !$0.pliable }, id: \.self) { rubrique($0, contenu, recharger) }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(ouvertes.filter(\.pliable), id: \.self) { bandeau($0, contenu, defilement, recharger) }
                }
            }
        }
    }

    private func bandeau(
        _ rubrique: RubriqueFiche, _ contenu: ContenuFiche, _ defilement: ScrollViewProxy?,
        _ recharger: @escaping () -> Void
    ) -> some View {
        let ouvert = etat.ouverte == rubrique
        return BandeauPliable(
            titre: rubrique.titre, compte: contenu.compte(rubrique),
            pli: Pliage(
                ouvert: ouvert,
                precision: contenu.enEchec[rubrique] == nil ? nil : TextesResidence.chargementImpossible,
                identifiant: rubrique.identifiant
            ) {
                Pliage.basculer(
                    versLe: ouvert ? nil : rubrique.identifiant, dans: defilement, anime: !mouvementReduit
                ) { etat.basculer(rubrique) }
            }
        ) {
            self.rubrique(rubrique, contenu, recharger)
        }
    }

    /// Ce qu'une rubrique montre, sous son bandeau comme sur sa page ; illisible, elle le dit et se relit.
    @ViewBuilder
    private func rubrique(
        _ rubrique: RubriqueFiche, _ contenu: ContenuFiche, _ recharger: @escaping () -> Void
    ) -> some View {
        if let echec = contenu.enEchec[rubrique] {
            MessageErreur(texte: echec.phrase, reessayer: recharger)
        } else {
            switch rubrique {
            case .identite:
                VStack(alignment: .leading, spacing: 16) {
                    BanniereResidence(fiche: contenu.fiche, installation: installation)
                    CarteFiche(contenu: contenu)
                }
            case .regles: RubriqueRegles(contenu: contenu)
            case .plans:
                RubriqueDocuments(
                    vide: TextesResidence.plansVide, documents: contenu.plans, contenu: contenu, gouttiere: .plan)
            case .reglement:
                RubriqueDocuments(
                    vide: TextesResidence.reglementVide, documents: contenu.reglements, contenu: contenu,
                    gouttiere: .reglement)
            case .comptesRendus:
                RubriqueDocuments(
                    vide: TextesResidence.comptesRendusVide, documents: contenu.comptesRendus, contenu: contenu,
                    gouttiere: .assemblee)
            case .diagnostics: RubriqueDiagnostics(contenu: contenu, installation: installation, service: service)
            }
        }
    }

    /// Ce qu'un lien demande, et la page où l'on est : au carnet, la même demande se reprend sur la bonne page.
    private struct Demande: Hashable {
        let cible: CibleDeLaFiche?
        let page: RubriqueFiche?
    }

    /// Ouvre la rubrique qui porte ce qu'un lien demande, puis l'amène à l'écran. Ce que la résidence n'a
    /// plus, ou que ce compte ne lit pas, laisse la Fiche comme elle est.
    private func montrer(_ contenu: ContenuFiche?, _ defilement: ScrollViewProxy) async {
        guard let cible = etat.cible else { return }
        guard let rubrique = contenu?.rubrique(de: cible), ouvertes.contains(rubrique) else {
            etat.cible = nil
            return
        }
        if let seule, seule != rubrique { return ouvrir(rubrique) }
        if seule == nil { etat.ouverte = rubrique }
        // Le temps que la rubrique dépliée se pose : avant, sa carte n'a pas de place où défiler.
        do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
        withAnimation(mouvementReduit ? nil : .snappy) {
            if case .rubrique = cible {
                defilement.scrollTo(rubrique.identifiant, anchor: .top)
            } else {
                defilement.scrollTo(cible, anchor: .top)
            }
        }
        etat.cible = nil
    }
}

/// Les rubriques de la Fiche, dans l'ordre du site — une section de l'onglet, une page du
/// sommaire dans le carnet du pliable (#278).
enum RubriqueFiche: String, CaseIterable, Sendable {
    case identite, regles, plans, reglement, comptesRendus, diagnostics

    /// Celles que ce compte lit : les comptes-rendus d'AG et les diagnostics ne s'affichent
    /// pas au locataire, comme sur le site.
    static func ouvertes(_ droits: DroitsOnglet) -> [RubriqueFiche] {
        allCases.filter { !droits.locataire || ($0 != .comptesRendus && $0 != .diagnostics) }
    }

    /// La photo et l'identité restent ouvertes ; les autres se plient (#936).
    var pliable: Bool { self != .identite }

    /// L'identifiant du bandeau, qui lui sert aussi d'ancre.
    var identifiant: String { "residence.bandeau.\(rawValue)" }

    var titre: String {
        switch self {
        case .identite: TextesResidence.copropriete
        case .regles: TextesResidence.regles
        case .plans: TextesResidence.plans
        case .reglement: TextesResidence.reglement
        case .comptesRendus: TextesResidence.comptesRendus
        case .diagnostics: TextesResidence.diagnostics
        }
    }
}

/// La photo de la résidence, au format du site (16/5), et son nom en légende.
private struct BanniereResidence: View {
    let fiche: FicheResidence
    let installation: Installation
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .aspectRatio(16 / 5, contentMode: .fit)
                .overlay {
                    if let photo = fiche.photo {
                        PhotoProtegee(chemin: photo, installation: installation)
                    } else {
                        ZStack {
                            palette.neutreFond
                            Label(TextesResidence.aucunePhoto, systemImage: "building.2")
                                .font(.subheadline)
                                .foregroundStyle(palette.textMuted)
                        }
                    }
                }
                .clipShape(.rect(cornerRadius: Mise.rayon, style: .continuous))
                .accessibilityLabel("La résidence")
            Text(fiche.nom)
                .font(.subheadline)
                .italic()
                .foregroundStyle(palette.textMuted)
        }
    }
}

/// L'identité de la résidence : ce qu'elle EST (immatriculation, lots), puis ce
/// qu'elle a CONTRACTÉ (assurance, syndic), puis sa composition par bâtiment.
private struct CarteFiche: View {
    let contenu: ContenuFiche
    @Environment(\.dynamicTypeSize) private var taille
    @Environment(\.palette) private var palette

    private var fiche: FicheResidence { contenu.fiche }

    var body: some View {
        Carte {
            VStack(alignment: .leading, spacing: 14) {
                if !fiche.adresse.isEmpty {
                    Champ(libelle: TextesResidence.adresse) { Text(fiche.adresse) }
                }
                // Une colonne aux très grandes tailles : deux y couperaient chaque libellé.
                let colonnes =
                    taille.isAccessibilitySize
                    ? [GridItem(.flexible(), alignment: .topLeading)]
                    : [GridItem(.adaptive(minimum: 140), alignment: .topLeading)]
                LazyVGrid(columns: colonnes, alignment: .leading, spacing: 12) {
                    if let immatriculation = fiche.immatriculation {
                        Champ(libelle: TextesResidence.immatriculation) {
                            // Un numéro ne se coupe pas : il rétrécit plutôt, aux très grandes tailles.
                            Text(immatriculation).fontWeight(.bold).foregroundStyle(palette.primary)
                                .lineLimit(1).minimumScaleFactor(0.5)
                        }
                    }
                    if let lots = fiche.lotsPrincipaux {
                        Champ(libelle: TextesResidence.lotsPrincipaux) { Text(FormatsDuSite.nombre(lots)) }
                    }
                    if let lots = fiche.lotsTotal {
                        Champ(libelle: TextesResidence.lotsTotal) { Text(FormatsDuSite.nombre(lots)) }
                    }
                }
                if fiche.assurance != nil || fiche.syndic != nil {
                    Divider().overlay(palette.border)
                    contrats
                }
                if !contenu.batiments.isEmpty {
                    Divider().overlay(palette.border)
                    CompositionBatiments(contenu: contenu)
                }
            }
        }
    }

    @ViewBuilder
    private var contrats: some View {
        if let assurance = fiche.assurance {
            Champ(libelle: TextesResidence.assurance) {
                Text(assurance + TextesResidence.echeance(fiche.assuranceEcheance, reconduit: fiche.assuranceReconduit))
            }
        }
        if let syndic = fiche.syndic {
            // Le lien mène à l'annuaire, qui porte les PERSONNES : la fiche ne les recopie pas.
            Champ(libelle: TextesResidence.syndic) {
                LienDeFiche(valeur: DestinationResidence.syndic) {
                    let cabinet = Text(syndic).foregroundStyle(palette.primary).underline()
                    let mandat = Text(TextesResidence.mandat(fiche.syndicEcheance, echu: fiche.syndicEchu))
                        .foregroundStyle(fiche.syndicEchu ? palette.danger : palette.text)
                        .fontWeight(fiche.syndicEchu ? .semibold : .regular)
                    Text("\(cabinet)\(mandat)").multilineTextAlignment(.leading)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Ouvre l'annuaire du syndic")
                .rangeeChoisie(DestinationResidence.syndic, debord: Mise.debordChoisi)
                .accessibilityIdentifier("residence.syndic")
            }
        }
    }
}

/// Un champ de la fiche : son libellé en capitales, sa valeur dessous.
private struct Champ<Valeur: View>: View {
    let libelle: String
    @ViewBuilder let valeur: () -> Valeur
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(libelle).styleLibelle()
            valeur()
                .font(.body.weight(.medium))
                .foregroundStyle(palette.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// La composition par bâtiment : un tableau, ou une liste aux très grandes tailles.
private struct CompositionBatiments: View {
    let contenu: ContenuFiche
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var taille

    private static var colonnes: [String] {
        [
            Langue.texte("Parkings"), Langue.texte("Caves"), Langue.texte("Appartements"),
            Langue.texte("Loc. commerciaux"),
        ]
    }

    private var lignes: [(nom: String, valeurs: [Int])] {
        var lignes = contenu.batiments.map {
            (Langue.texte("Bât. \($0.numero)"), [$0.parkings, $0.caves, $0.appartements, $0.locauxCommerciaux])
        }
        if contenu.fiche.parkingsCommuns > 0 {
            lignes.append((Langue.texte("Communs"), [contenu.fiche.parkingsCommuns, 0, 0, 0]))
        }
        return lignes
    }

    private var totaux: [Int] {
        (0..<Self.colonnes.count).map { i in lignes.reduce(0) { $0 + $1.valeurs[i] } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(TextesResidence.composition).styleLibelle()
            if taille.isAccessibilitySize {
                ForEach(lignes + [(Langue.texte("Total"), totaux)], id: \.nom) { ligne in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ligne.nom).font(.headline)
                        ForEach(Self.colonnes.indices, id: \.self) { i in
                            Text("\(Self.colonnes[i]) : \(valeur(ligne.valeurs[i]))").font(.subheadline)
                        }
                    }
                }
            } else {
                Grid(alignment: .trailing, horizontalSpacing: 8, verticalSpacing: 8) {
                    GridRow {
                        Text("Bâtiment").gridColumnAlignment(.leading)
                        // Un mot seul ne se coupe pas (« Apparte-ments ») ; « Loc. commerciaux » passe à la ligne.
                        ForEach(Self.colonnes, id: \.self) { colonne in
                            Text(colonne).fixedSize(horizontal: !colonne.contains(" "), vertical: false)
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(palette.textMuted)
                    .multilineTextAlignment(.trailing)
                    ForEach(lignes, id: \.nom) { ligne in
                        GridRow {
                            Text(ligne.nom).fontWeight(.medium)
                            ForEach(ligne.valeurs.indices, id: \.self) { Text(valeur(ligne.valeurs[$0])) }
                        }
                    }
                    Divider().overlay(palette.border).gridCellUnsizedAxes(.horizontal)
                    GridRow {
                        Text("Total").fontWeight(.semibold)
                        ForEach(totaux.indices, id: \.self) { Text(valeur(totaux[$0])).fontWeight(.semibold) }
                    }
                }
                .font(.subheadline)
                .monospacedDigit()
            }
        }
    }

    /// « — » pour zéro, comme le tableau du site.
    private func valeur(_ nombre: Int) -> String { nombre > 0 ? FormatsDuSite.nombre(nombre) : FormatsDuSite.tiret }
}
