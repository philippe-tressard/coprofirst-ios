// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

// Ce que les deux fiches montrent de la même façon (`TableBauxFiche`, `TableMandatsFiche`,
// `TableAccesFiche`, `TableAffairesFiche` du site) : écrit une fois. `sansLot` : sur la fiche d'un lot, le
// lot ne se répète pas.

/// Une ligne « libellé — valeur » qui ouvre une fiche ; sans fiche à ouvrir (un nom que rien ne réunit, la
/// fiche qu'on lit déjà), la même ligne, qui ne se touche pas.
struct LigneVersFiche: View {
    let libelle: String
    let valeur: String
    let cible: FicheAOuvrir?
    let source: SourceDesFiches
    @Environment(\.ficheLue) private var lue
    @Environment(\.ficheDeSoi) private var deSoi

    var body: some View {
        if let cible, cible != lue, !deSoi {
            LienDansLaFiche(etape: .fiche(cible), source: source) {
                AvecChevron { LigneFiche(libelle: libelle, valeur: valeur) }
            }
            .buttonStyle(StyleAppui())
            .accessibilityIdentifier("fiche.lien.\(cible.identifiant)")
        } else {
            LigneFiche(libelle: libelle, valeur: valeur)
        }
    }
}

extension LigneVersFiche {
    /// Une personne : son nom, « Sans compte » quand le serveur le dit.
    init(libelle: String, personne: PersonneDeFiche, source: SourceDesFiches) {
        self.init(libelle: libelle, valeur: personne.nomSitue, cible: personne.fiche, source: source)
    }
}

/// Le téléphone et le courriel d'une personne liée, quand le serveur les sert.
struct CoordonneesDePersonne: View {
    let personne: PersonneDeFiche

    var body: some View {
        if personne.courriel != nil || personne.telephone != nil {
            CoordonneesView(email: personne.courriel, telephone: personne.telephone)
        }
    }
}

extension PersonneDeFiche {
    /// « Désirée MODÈLE (Sans compte) » : entre parenthèses, la mention passe à la ligne sans séparateur en tête.
    var nomSitue: String { sansCompte ? "\(nom) (\(TextesBadgesCS.sansCompte))" : nom }
}

struct SectionBaux: View {
    let baux: [BailDeFiche]
    var sansLot = false
    let source: SourceDesFiches

    var body: some View {
        SectionDeFiche(
            titre: TextesFiches.baux, compte: baux.count, vide: baux.isEmpty, messageVide: TextesFiches.aucunBail
        ) {
            ForEach(baux) { bail in
                let statut = LibellesAcces.statutBail(bail.statut)
                Carte {
                    VStack(alignment: .leading, spacing: 8) {
                        PastilleTeinte(libelle: statut.libelle, badge: statut.badge, compacte: true)
                        if !sansLot {
                            LigneVersFiche(
                                libelle: TextesFiches.lot, valeur: bail.lotNom, cible: .lot(bail.lotId), source: source)
                        }
                        LigneVersFiche(libelle: TextesFiches.locataire, personne: bail.locataire, source: source)
                        CoordonneesDePersonne(personne: bail.locataire)
                        LigneVersFiche(libelle: TextesFiches.bailleur, personne: bail.bailleur, source: source)
                        LigneFiche(libelle: TextesFiches.periode, valeur: TextesFiches.periode(bail))
                        if let objets = bail.objetsEtNotes {
                            LigneFiche(libelle: TextesFiches.objets, valeur: objets)
                        }
                    }
                }
            }
        }
    }
}

extension BailDeFiche {
    /// Les objets remis, un par ligne, puis les notes ; `nil` quand il n'y a ni l'un ni l'autre.
    var objetsEtNotes: String? {
        (objets.map { TextesFiches.quantite($0.quantite, $0.libelle) } + [notes].compactMap { $0 })
            .joined(separator: "\n").nulSiVide
    }
}

/// Les mandats de gestion ; sur la fiche d'une personne, l'appelant ajoute ses délégations dans la même section.
struct CartesDesMandats: View {
    let mandats: [MandatDeFiche]
    var sansLot = false
    let source: SourceDesFiches

    var body: some View {
        if mandats.isEmpty { VideDeFiche(texte: TextesFiches.aucunMandat) }
        ForEach(mandats) { mandat in
            Carte {
                VStack(alignment: .leading, spacing: 8) {
                    PastilleTeinte(
                        libelle: mandat.actif ? TextesFiches.enCours : TextesFiches.termine,
                        badge: mandat.actif ? "badge-green" : "badge-gray", compacte: true)
                    if !sansLot {
                        LigneVersFiche(
                            libelle: TextesFiches.lot, valeur: mandat.lotNom, cible: .lot(mandat.lotId), source: source)
                    }
                    LigneVersFiche(libelle: TextesFiches.mandataire, personne: mandat.mandataire, source: source)
                    CoordonneesDePersonne(personne: mandat.mandataire)
                    LigneVersFiche(libelle: TextesFiches.pour, personne: mandat.bailleur, source: source)
                    LigneFiche(libelle: TextesFiches.periode, valeur: TextesFiches.duAu(mandat.debut, mandat.fin))
                }
            }
        }
    }
}

/// Les badges et télécommandes, par le contenu de la carte du parc : un toucher ouvre le lot depuis la fiche
/// d'une personne, le porteur depuis celle d'un lot — chacun par sa ligne quand ils sont plusieurs (#755).
struct SectionAcces: View {
    enum Vers { case lot, porteur }
    let acces: [AccesDeFiche]
    let vers: Vers
    let source: SourceDesFiches

    var body: some View {
        SectionDeFiche(
            titre: TextesFiches.acces, compte: acces.count, vide: acces.isEmpty, messageVide: TextesFiches.aucunAcces
        ) {
            ForEach(acces) { acces in
                CarteQuiOuvre(
                    etape: acces.cible(vers).map(EtapeDeFiche.fiche), noms: acces.noms(vers), source: source,
                    identifiant: "fiche.acces.\(acces.id)"
                ) { avecNoms in
                    VStack(alignment: .leading, spacing: 6) {
                        ContenuAccesDuParc(acces: acces.acces, avecPorteur: avecNoms)
                        if let note = acces.noteOccupant { NoteDuConseil(note: note, id: acces.acces.numero) }
                    }
                }
            }
        }
    }
}

extension AccesDeFiche {
    /// La fiche que la carte ouvre : le lot, ou le porteur — le seul nommé, sinon celui de `porteur_id` ; à
    /// plusieurs, aucune : chacun a sa ligne.
    func cible(_ vers: SectionAcces.Vers) -> FicheAOuvrir? {
        switch vers {
        case .lot: lotId.map(FicheAOuvrir.lot)
        case .porteur where porteurs.isEmpty: acces.porteurId.map(FicheAOuvrir.personne)
        case .porteur: porteurs.count == 1 ? porteurs[0].fiche : nil
        }
    }

    /// Les porteurs à nommer sous la carte ; aucun quand elle ouvre déjà le seul.
    func noms(_ vers: SectionAcces.Vers) -> [NomDeFiche] {
        if vers == .porteur, porteurs.count == 1 { return [] }
        return porteurs.map { NomDeFiche(libelle: TextesFiches.porteur, personne: $0) }
    }
}

struct SectionDossiers: View {
    let dossiers: [DossierDeFiche]
    var sansLot = false
    let source: SourceDesFiches
    @Environment(\.palette) private var palette

    var body: some View {
        SectionDeFiche(
            titre: TextesFiches.dossiers, compte: dossiers.count, vide: dossiers.isEmpty,
            messageVide: TextesFiches.aucunDossier
        ) {
            ForEach(dossiers) { dossier in
                CarteQuiOuvre(
                    etape: .dossier(dossier.id),
                    noms: dossier.auteur.map { [NomDeFiche(libelle: TextesFiches.auteur, personne: $0)] } ?? [],
                    source: source, identifiant: "fiche.dossier.\(dossier.id)"
                ) { avecNoms in
                    contenu(dossier, avecAuteur: avecNoms)
                }
            }
        }
    }

    private func contenu(_ dossier: DossierDeFiche, avecAuteur: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FlowCapsules {
                Text(dossier.numero).font(.footnote.monospaced()).foregroundStyle(palette.textMuted)
                PastilleTeinte(
                    libelle: dossier.etat ?? ReplisServis.etat, badge: dossier.clos ? "badge-gray" : "badge-blue",
                    compacte: true)
            }
            Text(dossier.titre).font(.headline).foregroundStyle(palette.text)
            if !sansLot, let lot = dossier.lotNom { LigneFiche(libelle: TextesFiches.lot, valeur: lot) }
            LigneFiche(libelle: TextesFiches.ouvertLe, valeur: FormatsDuSite.date(dossier.ouvertLe))
            if let closLe = dossier.closLe {
                LigneFiche(libelle: TextesFiches.closLe, valeur: FormatsDuSite.date(closLe))
            }
            if avecAuteur, let auteur = dossier.auteur {
                LigneFiche(libelle: TextesFiches.auteur, valeur: auteur.nomSitue)
            }
        }
    }
}
