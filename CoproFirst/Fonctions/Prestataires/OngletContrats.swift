// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// L'onglet « Contrats » (`OngletContrats.svelte`) : un résumé, les contrats groupés
/// par équipement et rangés par échéance, les archives repliées en bas.
struct OngletContrats: View {
    let donnees: DonneesPrestataires
    let installation: Installation
    let service: any ServicePrestataires
    let gestes: GestesAvis
    @State private var archives: [Contrat]?
    @State private var deplie: Int?
    /// Le document ouvert : poussé sur iPhone, à côté des contrats sur iPad (#222).
    @State private var document: DocumentAOuvrir?
    @Environment(\.palette) private var palette

    var body: some View {
        ListeEtFiche(selection: $document) {
            contrats
        } fiche: { document in
            DocumentView(document, installation: installation)
        }
    }

    private var contrats: some View {
        let courants = donnees.contrats
        return VStack(alignment: .leading, spacing: 14) {
            if courants.isEmpty && (archives ?? []).isEmpty {
                NoteAcces(titre: TextesPrestataires.aucunContrat, texte: "", pictogramme: "doc.text")
            } else {
                Text(resume(courants)).font(.subheadline.weight(.medium)).foregroundStyle(palette.text)
                if courants.isEmpty {
                    NoteAcces(
                        titre: TextesPrestataires.aucunContratActif, texte: TextesPrestataires.contratsArchivesRanges)
                }
                ForEach(groupes(courants), id: \.code) { groupe in
                    Intertitre(titre: donnees.equipement(groupe.code))
                    ForEach(groupe.contrats) { carte($0) }
                }
                if let archives, !archives.isEmpty {
                    DisclosureGroup {
                        VStack(spacing: 10) { ForEach(archives) { carte($0, archive: true) } }.padding(.top, 8)
                    } label: {
                        Text("\(TextesPrestataires.archives) (\(archives.count))").font(.headline)
                    }
                    .tint(palette.primary)
                }
            }
        }
        .animation(.snappy(duration: 0.25), value: deplie)
        .task { archives = try? await service.contrats(installation, archives: true) }
    }

    private func carte(_ contrat: Contrat, archive: Bool = false) -> some View {
        CarteContrat(
            contrat: contrat, prestataire: donnees.prestataires.first { $0.id == contrat.prestataireId },
            archive: archive, installation: installation, service: service, gestes: gestes,
            deplie: Binding(get: { deplie == contrat.id }, set: { deplie = $0 ? contrat.id : nil }))
        // Un autre nombre servi (une actualisation) : la carte relit sa liste (#636).
        .id(contrat.nbDocuments)
    }

    /// Le résumé en tête : actifs, sans échéance. Le site compte aussi les visites
    /// en retard et à venir : c'est une règle de son front, que l'app ne recopie pas
    /// (coprofirst#2507 demande `en_retard`).
    private func resume(_ contrats: [Contrat]) -> String {
        let sans = contrats.filter { $0.prochaineVisite == nil }.count
        var morceaux = [TextesPrestataires.contratsActifs(contrats.count)]
        if sans > 0 { morceaux.append(TextesPrestataires.sansEcheance(sans)) }
        return morceaux.joined(separator: Separateur.point)
    }

    /// `groupesParEquipement` : l'ordre des équipements servis, puis l'alphabet.
    private func groupes(_ contrats: [Contrat]) -> [(code: String, contrats: [Contrat])] {
        var parCode: [String: [Contrat]] = [:]
        for contrat in contrats {
            // L'équipement tel que le contrat le porte : le repli du site sur la
            // spécialité du prestataire (`typeEquipementDuContrat`) n'est pas recopié.
            parCode[contrat.typeEquipement, default: []].append(contrat)
        }
        let rang = { (code: String) in donnees.equipements.first { $0.code == code }?.ordre ?? Int.max }
        return parCode.keys
            .sorted { rang($0) != rang($1) ? rang($0) < rang($1) : donnees.equipement($0) < donnees.equipement($1) }
            .map { ($0, parCode[$0, default: []].sorted(by: LibellesPrestataires.parEcheance)) }
    }
}

/// La carte d'un contrat (`CarteContrat.svelte`).
private struct CarteContrat: View {
    let contrat: Contrat
    let prestataire: Prestataire?
    let archive: Bool
    let installation: Installation
    let service: any ServicePrestataires
    let gestes: GestesAvis
    @Binding var deplie: Bool
    @State private var documents: [DocumentContrat]?
    @State private var lectureEchouee = false
    @Environment(\.palette) private var palette

    var body: some View {
        Carte {
            VStack(alignment: .leading, spacing: 10) {
                EnTeteDepliable(
                    titre: contrat.libelle, deplie: $deplie,
                    deplier: TextesPrestataires.deplierFiche, replier: TextesPrestataires.replierFiche)
                .accessibilityIdentifier("contrat.\(contrat.id)")
                capsules
                if deplie { detail.transition(.opacity) }
            }
        }
        .task(id: deplie) {
            guard documents == nil, contrat.lireLesDocuments(deplie: deplie) else { return }
            lectureEchouee = false
            let lus = try? await service.documents(contrat: contrat.id, dans: installation)
            // Une lecture ANNULÉE (la carte quitte l'écran) ne fige rien ; une lecture qui
            // échoue garde le nombre servi, sans roue sans fin, et se relit au dépliage
            // suivant (#636).
            guard !Task.isCancelled else { return }
            documents = lus
            lectureEchouee = lus == nil
        }
    }

    /// Le nombre de documents : la liste lue, sinon celui que le serveur sert.
    private var nombreDeDocuments: Int? { documents?.count ?? contrat.nbDocuments }

    /// Les capsules de la carte, comme celles du site (`CarteContrat.svelte`).
    private var capsules: some View {
        FlowCapsules {
            if let prestataire {
                PastilleTeinte(libelle: prestataire.nom, badge: "badge-gray", compacte: true)
            } else {
                PastilleTeinte(libelle: TextesPrestataires.sansIntervenant, badge: "badge-orange", compacte: true)
            }
            if let numero = contrat.numeroContrat, !numero.isEmpty {
                PastilleTeinte(libelle: "🔖 \(numero)", badge: "badge-gray", compacte: true)
            }
            // 🔁 La résiliation et le remplacement, tels que servis (#185) — sur les DEUX
            // cartes : l'ancien dit par qui, le nouveau qui il remplace. Plus longue que la
            // rangée, une pastille y passe à la ligne (#191).
            ForEach(Array(contrat.remplacement.pastilles.enumerated()), id: \.offset) { rang, libelle in
                PastilleTeinte(libelle: libelle, badge: "badge-gray", compacte: true)
                    .elementIdentifie(
                        "contrat.\(contrat.id).remplacement.\(rang)", lu: libelle)  // langue : identifiant
            }
            if contrat.prochaineVisite == nil && !contrat.remplacement.estDatee {
                PastilleTeinte(libelle: TextesPrestataires.sansEcheanceCapsule, badge: "badge-gray", compacte: true)
            }
            // Le rythme, tel que le serveur le sert (`frequence_libelle`) — vide : rien.
            if let frequence = contrat.frequenceLibelle?.nulSiVide {
                PastilleTeinte(libelle: frequence, badge: "badge-gray", compacte: true)
            }
            if let nombre = nombreDeDocuments, nombre > 0 {
                PastilleTeinte(libelle: "📄 \(nombre)", badge: "badge-gray", compacte: true)
            }
        }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Text(TextesPrestataires.leContrat).styleLibelle()
            LigneFiche(libelle: TextesPrestataires.debut, valeur: "📅 \(FormatsDuSite.dateCourte(contrat.dateDebut))")
            if let valeur = contrat.dureeValeur {
                LigneFiche(
                    libelle: TextesPrestataires.dureeInitiale,
                    valeur: "\(FormatsDuSite.nombre(valeur)) \(contrat.dureeUnite ?? "")")
            }
            if let frequence = contrat.frequenceLibelle?.nulSiVide {
                LigneFiche(libelle: TextesPrestataires.frequence, valeur: frequence)
            }
            if contrat.prochaineVisite != nil {
                LigneFiche(
                    libelle: TextesPrestataires.prochaineVisite,
                    valeur: "🗓 \(FormatsDuSite.dateCourte(contrat.prochaineVisite))")
            }
            if let resilieLe = contrat.remplacement.resilieLe {
                LigneFiche(libelle: TextesPrestataires.libelleResilieLe, valeur: FormatsDuSite.dateCourte(resilieLe))
            }
            if let remplacePar = contrat.remplacement.remplacePar {
                LigneFiche(libelle: TextesPrestataires.libelleRemplacePar, valeur: TextesPrestataires.lie(remplacePar))
            }
            ForEach(contrat.remplacement.remplace, id: \.id) { ancien in
                LigneFiche(libelle: TextesPrestataires.libelleRemplace, valeur: TextesPrestataires.lie(ancien))
            }
            if let notes = contrat.notes, !notes.isEmpty {
                Text(TextesPrestataires.description).styleLibelle().padding(.top, 4)
                Text(TexteDuSite.riche(notes)).font(.subheadline).tint(palette.primary)
            }
            Text(TextesPrestataires.documents(nombreDeDocuments ?? 0)).styleLibelle().padding(.top, 4)
            switch AffichageDesDocuments(documents, nombre: nombreDeDocuments, echec: lectureEchouee) {
            case .liste(let documents):
                ForEach(documents) { document in
                    let aOuvrir = DocumentAOuvrir(id: document.id, nom: document.fichierNom, titre: document.titre)
                    LienDeFiche(valeur: aOuvrir) {
                        Label(document.titre, systemImage: "doc.text").font(.subheadline)
                            .frame(minHeight: Mise.cible, alignment: .leading)
                    }
                    .tint(palette.primary)
                    .rangeeChoisie(aOuvrir, debord: Mise.debordChoisi)
                }
            case .aucun:
                Text(TextesPrestataires.aucunDocument).font(.subheadline).foregroundStyle(palette.textMuted)
            case .enLecture:
                ProgressView().frame(minHeight: Mise.cible)
            case .rien:
                EmptyView()
            }
            // Noter le prestataire depuis son contrat (`CarteContrat.svelte`) : le conseil
            // syndical, et seulement s'il y a un intervenant à noter.
            if gestes.conseil, let prestataire {
                BoutonNoter(
                    prestataire: prestataire, contrat: contrat.id, installation: installation, service: service,
                    gestes: gestes)
            }
        }
    }
}
