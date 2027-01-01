// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Ce qui se SAISIT ouvre une feuille : une fiche neuve ou corrigée, « Confier à… », « Autre date »,
/// « Réapprovisionner ».
enum FeuilleMateriel: Identifiable {
    case nouvelle
    case correction(ObjetCommun)
    case confier(ObjetCommun, de: Detention?)
    case retour(ObjetCommun, Detention)
    case reapprovisionner(ObjetCommun)

    var id: String {
        switch self {
        case .nouvelle: "nouvelle"
        case .correction(let objet): "correction.\(objet.id)"  // langue : interne
        case .confier(let objet, let de): "confier.\(objet.id).\(de?.id ?? 0)"  // langue : interne
        case .retour(_, let sortie): "retour.\(sortie.id)"  // langue : interne
        case .reapprovisionner(let objet): "stock.\(objet.id)"  // langue : interne
        }
    }
}

struct FeuillesMateriel: View {
    let feuille: FeuilleMateriel
    let etat: EtatMateriel
    let porte: PorteMateriel
    /// Le service de la session : « Confier à… » y lit les comptes et les entreprises.
    let service: any ServiceCoproFirst

    var body: some View {
        switch feuille {
        case .nouvelle: FicheObjetFeuille(objet: nil, etat: etat, porte: porte)
        case .correction(let objet): FicheObjetFeuille(objet: objet, etat: etat, porte: porte)
        case .confier(let objet, let de):
            ConfierObjetFeuille(objet: objet, de: de, etat: etat, porte: porte, service: service)
        case .retour(let objet, let sortie): RetourFeuille(objet: objet, sortie: sortie, etat: etat, porte: porte)
        case .reapprovisionner(let objet): FeuilleStock(objet: objet, etat: etat, porte: porte)
        }
    }
}

/// Le jour d'un retour, ou la garde permanente (`ChampRetour.svelte`).
struct SaisieRetour: Equatable {
    var permanent = false
    var jour = RetourPropose.jour()

    /// Ce qui part : un jour civil de Paris, celui que le serveur compare au sien.
    var attendu: RetourAttendu { permanent ? .permanent : .le(FormatsDuSite.jourISO(jour)) }
}

private struct ChampRetour: View {
    @Binding var retour: SaisieRetour

    var body: some View {
        Section {
            Toggle(TextesSaisieMateriel.gardePermanente, isOn: $retour.permanent.animation(.snappy))
                .accessibilityIdentifier("materiel.retour.permanent")
            if !retour.permanent {
                DatePicker(
                    TextesSaisieMateriel.retourLe, selection: $retour.jour, in: Date.now..., displayedComponents: .date
                )
                .environment(\.timeZone, FormatsDuSite.paris)
                .accessibilityIdentifier("materiel.retour.jour")
            }
        } footer: {
            Text(retour.permanent ? TextesSaisieMateriel.aidePermanente : TextesSaisieMateriel.aideRappel)
        }
    }
}

/// « Autre date » : le jour attendu d'un exemplaire sorti, ou la garde permanente.
private struct RetourFeuille: View {
    let objet: ObjetCommun
    let sortie: Detention
    let etat: EtatMateriel
    let porte: PorteMateriel
    @State private var retour: SaisieRetour
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    init(objet: ObjetCommun, sortie: Detention, etat: EtatMateriel, porte: PorteMateriel) {
        self.objet = objet
        self.sortie = sortie
        self.etat = etat
        self.porte = porte
        _retour = State(
            initialValue: SaisieRetour(
                permanent: sortie.retourPrevu == nil && !sortie.enRetard, jour: RetourPropose.jour(pour: sortie)))
    }

    var body: some View {
        FeuilleDeSaisie(titre: TextesMateriel.autreDate, erreur: erreur) {
            Section {
                LabeledContent(TextesMateriel.titre(objet)) {
                    Text(verbatim: sortie.moi ? TextesMateriel.vous : sortie.nom)
                }
            }
            ChampRetour(retour: $retour)
        } barre: {
            BoutonsFeuille(envoi: envoi, identifiant: "materiel.retour.enregistrer") {
                envoi = true
                defer { envoi = false }
                do {
                    porte.avis.direApresFermeture(
                        try await etat.soumettre(.retour(sortie: sortie.id, retour.attendu), par: porte))
                    fermer()
                } catch {
                    withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
                }
            }
        }
        .disabled(envoi)
        .feuilleACrans()
    }
}

/// « Confier à… » (`FormulaireConfier.svelte`) : un compte, une entreprise du carnet, ou une
/// personne sans compte — UNE seule ; puis le jour du retour, ou la garde permanente.
private struct ConfierObjetFeuille: View {
    let objet: ObjetCommun
    /// De main en main : l'exemplaire que quelqu'un avait.
    let de: Detention?
    let etat: EtatMateriel
    let porte: PorteMateriel
    let service: any ServiceCoproFirst
    @State private var saisie = SaisieRemise()
    @State private var listes: DetenteursPossibles?
    @State private var listesIllisibles = false
    @State private var envoi = false
    @State private var erreur: String?
    @Environment(\.dismiss) private var fermer

    var body: some View {
        FeuilleDeSaisie(titre: TextesSaisieMateriel.confierTitre(objet.repere), erreur: erreur) {
            Section {
                // Un seul des trois : des pastilles, qui passent à la ligne quand le texte grandit.
                FlowCapsules {
                    ForEach(SaisieRemise.Genre.allCases) { genre in
                        Pastille(libelle: TextesSaisieMateriel.genre(genre), retenue: saisie.genre == genre) {
                            withAnimation(.snappy(duration: 0.2)) { saisie.genre = genre }
                        }
                        .accessibilityIdentifier("materiel.confier.genre.\(genre.rawValue)")
                    }
                }
                .sensoryFeedback(.selection, trigger: saisie.genre)
            } header: {
                Text(TextesSaisieMateriel.aQui)
            } footer: {
                Text(
                    de.map { TextesSaisieMateriel.passeDe(objet.repere, $0.moi ? TextesMateriel.vous : $0.nom) }
                        ?? TextesSaisieMateriel.quitteSaPlace(objet.repere))
            }
            switch saisie.genre {
            case .compte:
                choix(TextesSaisieMateriel.personne, listes?.comptes, $saisie.compte, "materiel.confier.compte")
            case .prestataire:
                choix(
                    TextesSaisieMateriel.prestataire, listes?.prestataires, $saisie.prestataire,
                    "materiel.confier.prestataire")
            case .exterieur:
                ChampsPersonneExterieure(
                    saisie: $saisie.personne, identifiant: "materiel.personne",
                    aide: TextesSaisieMateriel.aidePersonne, focusAuDepart: true)
            }
            ChampRetour(retour: $saisie.retour)
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesSaisieMateriel.confierBouton, actif: saisie.remise(de: de) != nil,
                identifiant: "materiel.confier.envoyer", envoyer: envoyer)
        }
        .disabled(envoi)
        .task { await lireLesListes() }
    }

    @ViewBuilder
    private func choix(
        _ titre: String, _ propositions: [DetenteursPossibles.Choix]?, _ retenu: Binding<Int?>, _ identifiant: String
    ) -> some View {
        Section {
            if let propositions {
                Picker(titre, selection: retenu) {
                    Text(TextesSaisieMateriel.choisir).tag(nil as Int?)
                    ForEach(propositions) { Text(verbatim: $0.nom).tag($0.id as Int?) }
                }
                .accessibilityIdentifier(identifiant)
            } else if listesIllisibles {
                MessageErreur(texte: TextesSaisieMateriel.listesIllisibles) { Task { await lireLesListes() } }
            } else {
                ProgressView()
            }
        } footer: {
            if saisie.genre == .compte { Text(TextesSaisieMateriel.prevenue) }
        }
    }

    private func lireLesListes() async {
        listesIllisibles = false
        do {
            listes = try await service.detenteursPossibles(porte.installation)
        } catch {
            listesIllisibles = true
        }
    }

    private func envoyer() async {
        guard let remise = saisie.remise(de: de) else { return }
        envoi = true
        defer { envoi = false }
        do {
            porte.avis.direApresFermeture(try await etat.soumettre(.confier(objet: objet.id, remise), par: porte))
            fermer()
        } catch {
            withAnimation(.snappy) { erreur = ErreurService.depuis(error).phrase }
        }
    }
}
