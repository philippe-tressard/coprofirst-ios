// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import QuickLook
import SwiftUI

/// « Matériel & clés » (onglet `materiel`, `OngletMateriel.svelte`, #910) : où est chaque clé et
/// chaque matériel de la copropriété, qui l'a en main, et ce qu'il reste des consommables (#927). La
/// recherche en tête, le type et le suivi dessous, puis un bandeau par type, tous pliés à l'arrivée et un
/// seul ouvert à la fois, les Archives comprises ; dedans, une carte par fiche — prendre et rendre en UN
/// appui depuis la carte repliée.
///
/// 🔒 Ce que cette liste dit ne sort pas de l'écran : ni lecture gardée hors ligne, ni recherche
/// du système, ni widget, ni montre. Seules les étiquettes s'ouvrent dans Coup d'œil — elles
/// sont faites pour être imprimées : le serveur n'y met que le repère (et le nom d'un matériel),
/// jamais ce qu'une clé ouvre ni où elle se range.
struct OngletMateriel: OngletDePage {
    let contexte: ContexteOnglet
    @State private var etat = EtatMateriel()
    @State private var feuille: FeuilleMateriel?
    @State private var question: QuestionMateriel?
    @State private var etiquettes: URL?
    @State private var etiquettesEnCours = false
    @Environment(Parcours.self) private var parcours
    @Environment(\.palette) private var palette
    @Environment(\.defilementDePage) private var defilement
    @Environment(\.accessibilityReduceMotion) private var mouvementReduit

    init(contexte: ContexteOnglet) { self.contexte = contexte }

    var body: some View {
        if let service = contexte.serviceMateriel {
            let porte = PorteMateriel(service: service, installation: contexte.installation, avis: contexte.avis)
            contenu(porte)
                .task(id: contexte.actualisation) { await etat.charger(porte) }
                .sheet(item: $feuille, onDismiss: { contexte.avis.feuilleFermee() }, content: { feuille in
                    FeuillesMateriel(feuille: feuille, etat: etat, porte: porte, service: contexte.service)
                })
                .questionMateriel($question) { geste in Task { await repondre(geste, porte) } }
                .quickLookPreview($etiquettes)
                .task(id: etat.aMontrer) { await amenerLaFiche() }
                .ficheTenue(etat, par: porte)
                // Le QR code d'une étiquette (#926), l'onglet déjà ouvert compris.
                .onChange(of: parcours.porte.ficheVisee, initial: true) { _, fiche in
                    guard let fiche else { return }
                    parcours.porte.ficheVisee = nil
                    Task { await etat.viser(fiche, par: porte) }
                }
                .sensoryFeedback(.success, trigger: etat.aboutis)
        } else {
            MessageErreur(texte: TextesOnglets.serviceAbsent)
        }
    }

    @ViewBuilder
    private func contenu(_ porte: PorteMateriel) -> some View {
        if let objets = etat.objets {
            VStack(alignment: .leading, spacing: 16) {
                Button {
                    feuille = .nouvelle
                } label: {
                    Label(TextesMateriel.ajouter, systemImage: "plus").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(palette.primaryPlein)
                .controlSize(.large)
                .gesteEnLigne()
                .elementIdentifie("materiel.ajouter", lu: TextesMateriel.ajouter)
                if objets.isEmpty && etat.archives.isEmpty {
                    ContentUnavailableView(
                        TextesMateriel.videTitre, systemImage: "key", description: Text(TextesMateriel.videMessage))
                    .accessibilityIdentifier("materiel.vide")
                } else {
                    liste(porte)
                }
            }
        } else if let erreur = etat.erreur {
            VStack(alignment: .leading, spacing: 8) {
                Text(TextesMateriel.erreurTitre).font(.headline).foregroundStyle(palette.text)
                MessageErreur(texte: erreur) { Task { await etat.charger(porte) } }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { _ in SqueletteObjet() }
            }
            .redacted(reason: .placeholder)
            .accessibilityLabel("Chargement")
        }
    }

    @ViewBuilder
    private func liste(_ porte: PorteMateriel) -> some View {
        let sections = etat.sections
        let ouvert = etat.bandeauOuvert
        VStack(alignment: .leading, spacing: 12) {
            ChampRecherche(
                texte: $etat.filtre.recherche, indication: TextesMateriel.recherche, identifiant: "materiel.recherche")
            FiltresMateriel(filtre: $etat.filtre)
            if let vide = VideMateriel.pour(etat.filtre, actifs: etat.objets ?? [], archives: etat.archives) {
                Text(TextesMateriel.vide(vide))
                    .font(.subheadline)
                    .foregroundStyle(palette.textMuted)
                    .accessibilityIdentifier("materiel.rien")
            }
            // Pas une pile paresseuse : une fois un bandeau ouvert et la page descendue, les suivants se voyaient
            // sans plus exister pour VoiceOver. Les cartes du bandeau ouvert, elles, le restent.
            VStack(spacing: 10) {
                ForEach(sections) { section in
                    let estOuvert = ouvert == section.id
                    BandeauMateriel(section: section, ouvert: estOuvert) {
                        Pliage.basculer(
                            versLe: estOuvert ? nil : section.id.identifiant, dans: defilement,
                            anime: !mouvementReduit
                        ) { etat.basculer(section.id) }
                    } carte: {
                        carte($0, porte)
                    }
                }
            }
            Button {
                Task { await ouvrirEtiquettes(etat.filtre.nature.map(ChoixEtiquettes.nature) ?? .toutes, porte) }
            } label: {
                Label(TextesMateriel.etiquettes(etat.filtre.nature), systemImage: "printer")
            }
            .font(.subheadline)
            .tint(palette.primary)
            .disabled(etiquettesEnCours)
            .gesteEnLigne()
            .elementIdentifie("materiel.etiquettes", lu: TextesMateriel.etiquettes(etat.filtre.nature))
        }
        .animation(.snappy(duration: 0.2), value: sections.map { $0.objets.map(\.id) })
    }

    /// La fiche qu'on vient d'ajouter, ou que son étiquette demande, s'ouvre souvent sous le bord : elle vient à l'écran.
    private func amenerLaFiche() async {
        guard let fiche = etat.aMontrer else { return }
        // Le temps que la feuille se ferme et que la liste relue se pose.
        do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
        withAnimation(mouvementReduit ? nil : .snappy) { defilement?.scrollTo(AncreObjet(id: fiche), anchor: .top) }
        etat.aMontrer = nil
    }

    private func carte(_ objet: ObjetCommun, _ porte: PorteMateriel) -> some View {
        CarteObjet(
            objet: objet, ouverte: $etat.ouverte, occupe: etat.occupe, enVol: etat.enVol == objet.id,
            administrateur: contexte.droits.administrateur, porte: porte
        ) { demande in
            traiter(demande, objet, porte)
        }
    }

    /// Ce que la carte demande : un geste part tout de suite ; ce qui se saisit ouvre sa
    /// feuille ; ce qui ne se défait pas se confirme.
    private func traiter(_ demande: DemandeMateriel, _ objet: ObjetCommun, _ porte: PorteMateriel) {
        switch demande {
        case .geste(let geste): Task { await etat.agir(geste, par: porte) }
        case .confier(let de): feuille = .confier(objet, de: de)
        case .autreDate(let sortie): feuille = .retour(objet, sortie)
        case .reapprovisionner: feuille = .reapprovisionner(objet)
        case .corriger: feuille = .correction(objet)
        case .perte(let sortie): question = .perte(objet, sortie)
        case .supprimer: question = .suppression(objet)
        case .archiver(let archivee): Task { await etat.archiver(objet, archivee, par: porte) }
        case .etiquette: Task { await ouvrirEtiquettes(.objet(objet.id), porte) }
        }
    }

    private func repondre(_ question: QuestionMateriel, _ porte: PorteMateriel) async {
        switch question {
        case .perte(let objet, let sortie):
            await etat.agir(.perdre(objet: objet.id, sortie: sortie?.id), par: porte)
        case .suppression(let objet): await etat.supprimer(objet, par: porte)
        }
    }

    private func ouvrirEtiquettes(_ choix: ChoixEtiquettes, _ porte: PorteMateriel) async {
        etiquettesEnCours = true
        defer { etiquettesEnCours = false }
        do {
            etiquettes = try await porte.service.etiquettes(choix, dans: porte.installation)
        } catch {
            porte.avis.dire(ErreurService.depuis(error).phrase, ton: .error)
        }
    }
}

/// L'ancre d'une fiche dans la page qui défile, distincte de tout autre identifiant.
struct AncreObjet: Hashable {
    let id: Int
}

/// Ce qu'une carte demande à l'écran.
enum DemandeMateriel {
    case geste(GesteObjet)
    case confier(de: Detention?)
    case autreDate(Detention)
    case perte(Detention?)
    case corriger, supprimer, etiquette, reapprovisionner
    case archiver(Bool)
}

/// Les filtres « Type » et « Suivi » (`NATURES_OBJET`, `SUIVIS_OBJET`) : Tous, puis chaque valeur.
private struct FiltresMateriel: View {
    @Binding var filtre: FiltreObjets

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            rangee(TextesMateriel.type, NatureObjet.allCases, \.nature, "materiel.type", TextesMateriel.nature)
            rangee(TextesMateriel.suivi, SuiviObjet.allCases, \.suivi, "materiel.suivi", TextesMateriel.suivi)
        }
    }

    private func rangee<Valeur: Hashable & RawRepresentable<String>>(
        _ titre: String, _ valeurs: [Valeur], _ champ: WritableKeyPath<FiltreObjets, Valeur?>, _ identifiant: String,
        _ libelle: @escaping (Valeur) -> String
    ) -> some View {
        let retenue = filtre[keyPath: champ]
        return VStack(alignment: .leading, spacing: 6) {
            Text(titre).styleLibelle()
            RangeeDePastilles(retenue: retenue, debord: Mise.marge) {
                HStack(spacing: 8) {
                    Pastille(libelle: TextesMateriel.tous, retenue: retenue == nil) { filtre[keyPath: champ] = nil }
                        .repereDePastille(nil as Valeur?)
                    ForEach(valeurs, id: \.self) { valeur in
                        Pastille(libelle: libelle(valeur), retenue: retenue == valeur) {
                            withAnimation(.snappy(duration: 0.2)) {
                                filtre[keyPath: champ] = retenue == valeur ? nil : valeur
                            }
                        }
                        .accessibilityIdentifier("\(identifiant).\(valeur.rawValue)")
                        .repereDePastille(valeur as Valeur?)
                    }
                }
                .padding(.vertical, 2)
            }
            .sensoryFeedback(.selection, trigger: retenue)
        }
    }
}

private struct SqueletteObjet: View {
    var body: some View {
        Carte {
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "C-00 — Une clé de la copropriété").font(.headline)
                Text(verbatim: "📍 Là où elle se range").font(.subheadline)
            }
        }
    }
}
