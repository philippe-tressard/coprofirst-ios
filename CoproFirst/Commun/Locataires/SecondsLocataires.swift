// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Deux locataires sur un même lot (`SecondsLocataires.svelte`, coprofirst#4323, #887), dans « Comptes & accès » :
/// ce qui attend une réponse d'abord, les mêmes foyers repliés dessous. Rien quand aucun lot n'en a deux.
struct SecondsLocataires: View {
    let contexte: ContexteOnglet
    let service: any ServiceLocatairesDUnLot
    @State private var cas: [SecondLocataire] = []
    @State private var erreur: String?
    @State private var refus: String?
    @State private var depart: SecondLocataire?
    @State private var enCours = false
    @State private var foyersOuverts = false
    @Environment(\.palette) private var palette

    var body: some View {
        // La pile reste quand il n'y a rien à montrer : une vue vide ne lancerait pas la lecture.
        VStack(alignment: .leading, spacing: 12) {
            if let erreur {
                MessageErreur(texte: erreur) { Task { await lire() } }
            } else if !cas.isEmpty || refus != nil {
                // Un refus se lit même quand la liste relue est vide.
                liste
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: contexte.actualisation) {
            refus = nil
            await lire()
        }
        .sheet(item: $depart) { cas in
            DepartDeLocataireFeuille(cas: cas) { parti, jour in await enregistrer(cas, parti, jour) }
                .feuilleACrans()
        }
    }

    @ViewBuilder private var liste: some View {
        TitreFile(texte: TextesLocatairesDUnLot.titre)
        Text(TextesLocatairesDUnLot.aide).font(.footnote).foregroundStyle(palette.textMuted)
        if let refus { MessageErreur(texte: refus) }
        let aDecider = cas.filter(\.aDecider)
        if aDecider.isEmpty {
            FileVide(texte: TextesLocatairesDUnLot.rienAConfirmer)
        }
        ForEach(aDecider) { carte($0) }
        let foyers = cas.filter { !$0.aDecider }
        if !foyers.isEmpty {
            ArchivesRepliees(
                titre: TextesLocatairesDUnLot.memesFoyers(foyers.count), ouvert: $foyersOuverts,
                identifiant: "cs.locataires.foyers"
            ) {
                ForEach(foyers) { carte($0) }
            }
        }
    }

    private func carte(_ cas: SecondLocataire) -> some View {
        Carte {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: TextesLocatairesDUnLot.lieu(cas))
                        .font(.caption).foregroundStyle(palette.textMuted)
                    ForEach([cas.ancien, cas.nouveau]) { locataire in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: locataire.nom).font(.headline).foregroundStyle(palette.text)
                            Text(verbatim: TextesLocatairesDUnLot.situation(locataire))
                                .font(.caption).foregroundStyle(palette.textMuted)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    if let hypothese = TextesLocatairesDUnLot.hypothese(cas.hypothese) {
                        PastilleTeinte(libelle: hypothese.libelle, badge: hypothese.badge)
                    }
                }
                if cas.gestesOuverts {
                    gestes(cas)
                } else {
                    Text(TextesLocatairesDUnLot.validerDAbord).font(.footnote).foregroundStyle(palette.textMuted)
                }
            }
        }
    }

    private func gestes(_ cas: SecondLocataire) -> some View {
        FlowEtiquettes {
            if cas.aDecider {
                Button(TextesLocatairesDUnLot.memeFoyer) { Task { await confirmerLeFoyer(cas) } }
                    .buttonStyle(.contour)
                    .disabled(enCours)
                    .gesteEnLigne()
                    .accessibilityIdentifier("cs.locataires.\(cas.nouveau.ref).meme-foyer")
            }
            if !cas.partisPossibles.isEmpty {
                Button(TextesLocatairesDUnLot.enregistrerUnDepart) { depart = cas }
                    .buttonStyle(.contour)
                    .disabled(enCours)
                    .gesteEnLigne()
                    .accessibilityIdentifier("cs.locataires.\(cas.nouveau.ref).depart")
            }
        }
    }

    private func lire() async {
        do {
            let lus = try await service.secondsLocataires(contexte.installation)
            withAnimation(.snappy) { (cas, erreur) = (lus, nil) }
        } catch {
            if !Task.isCancelled { erreur = ErreurService.depuis(error).phrase }
        }
    }

    private func confirmerLeFoyer(_ unCas: SecondLocataire) async {
        enCours = true
        defer { enCours = false }
        do {
            let lus = try await service.memeFoyer(unCas, dans: contexte.installation)
            withAnimation(.snappy) { (cas, refus) = (lus, nil) }
            contexte.avis.dire(TextesLocatairesDUnLot.memeFoyerEnregistre)
        } catch {
            // Un refus veut souvent dire que la situation a changé : la phrase, puis la liste relue.
            refus = ErreurService.depuis(error).phrase
            await lire()
        }
    }

    /// La phrase du refus, ou `nil` : la feuille se ferme alors.
    private func enregistrer(_ unCas: SecondLocataire, _ parti: LocataireDUnLot, _ jour: Date) async -> String? {
        do {
            let lus = try await service.depart(de: parti, le: jour, unCas, dans: contexte.installation)
            withAnimation(.snappy) { (cas, refus) = (lus, nil) }
            contexte.avis.direApresFermeture(TextesLocatairesDUnLot.departEnregistre)
            return nil
        } catch {
            await lire()
            return ErreurService.depuis(error).phrase
        }
    }
}

/// Qui est parti, quand, et les lots que ce départ rend, nommés avant de confirmer.
struct DepartDeLocataireFeuille: View {
    let cas: SecondLocataire
    let enregistrer: (LocataireDUnLot, Date) async -> String?
    @State private var ref: String?
    @State private var jour = Date()
    @State private var envoi = false
    @State private var refus: String?
    @Environment(\.dismiss) private var fermer

    init(cas: SecondLocataire, enregistrer: @escaping (LocataireDUnLot, Date) async -> String?) {
        self.cas = cas
        self.enregistrer = enregistrer
        _ref = State(initialValue: cas.partiRetenu)
    }

    private var parti: LocataireDUnLot? { cas.partisPossibles.first { $0.ref == ref } }

    var body: some View {
        FeuilleDeSaisie(titre: TextesLocatairesDUnLot.enregistrerUnDepart, erreur: refus) {
            Section(TextesLocatairesDUnLot.quiEstParti) {
                Picker(TextesLocatairesDUnLot.quiEstParti, selection: $ref) {
                    ForEach(cas.partisPossibles) { Text(verbatim: $0.nom).tag(Optional($0.ref)) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .accessibilityIdentifier("cs.depart.qui")
            }
            Section {
                DatePicker(
                    TextesLocatairesDUnLot.dateDuDepart, selection: $jour, in: ...Date(),
                    displayedComponents: .date
                )
                .environment(\.timeZone, FormatsDuSite.paris)
                .accessibilityIdentifier("cs.depart.date")
            } footer: {
                // Personne de désigné : aucun lot à nommer, plutôt qu'une phrase à trou.
                if let parti { Text(TextesLocatairesDUnLot.lotsRendus(parti.lots.joined(separator: ", "))) }
            }
        } barre: {
            BoutonsFeuille(
                envoi: envoi, libelle: TextesLocatairesDUnLot.enregistrerLeDepart, actif: parti != nil,
                identifiant: "cs.depart.enregistrer", envoyer: envoyer)
        }
        .interactiveDismissDisabled(envoi)
    }

    @MainActor
    private func envoyer() async {
        guard !envoi, let parti else { return }
        envoi = true
        defer { envoi = false }
        refus = await enregistrer(parti, jour)
        if refus == nil { fermer() }
    }
}
