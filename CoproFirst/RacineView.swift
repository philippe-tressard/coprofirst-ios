// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// La racine : la pile d'entrée (l'accueil à la première ouverture, le retour à la
/// dernière résidence ensuite — `EntreeView`), puis l'espace de la résidence ouverte.
/// Elle pose la palette en vigueur pour tout l'écran.
struct RacineView: View {
    @Environment(Parcours.self) private var parcours
    /// La classe de taille horizontale décide de la navigation (`PresentationNavigation`),
    /// et la charnière d'un iPhone pliable en fait un carnet (#119).
    @Environment(\.horizontalSizeClass) private var classe

    var body: some View {
        @Bindable var parcours = parcours
        let palette = parcours.palette
        Group {
            if let ouverte = parcours.ouverte, let porte = parcours.porteDuCompte {
                // Le compte ferme la résidence (`PorteDuCompte`) : rien d'autre ne s'ouvre avant —
                // un mot de passe temporaire à choisir (#377), une passkey à enregistrer (#742), puis la revue des
                // moyens d'entrer (#868).
                Group {
                    switch porte {
                    case .motDePasse: MotDePasseTemporaireView(installation: ouverte)
                    case .passkey: PortePasskeyAEnregistrer(installation: ouverte)
                    case .moyens: PorteMoyensDEntree(installation: ouverte)
                    }
                }
                .transition(.opacity)
            } else if let ouverte = parcours.ouverte {
                OngletsView(installation: ouverte)
                    // Sous une feuille, les pages gardent leur mise (#860).
                    .classeTenueHorsFeuille()
                    // Le réseau revenu, la session reprise : l'espace se reconstruit, tout se relit (#101).
                    .id(parcours.consultation == nil)
                    .repriseEnLigne()
                    .transition(.opacity)
                    .sheet(isPresented: $parcours.proposerFaceID) {
                        FaceIDFeuille(installation: ouverte)
                            .feuilleACrans()
                    }
            } else {
                NavigationStack(path: $parcours.chemin) {
                    EntreeView()
                        .navigationDestination(for: Parcours.Etape.self) { etape in
                            switch etape {
                            case .enSavoirPlus: EnSavoirPlusView()
                            case .connexion(let preremplissage): ConnexionView(preremplissage: preremplissage)
                            case .demo: DemoView()
                            }
                        }
                }
                .tint(palette.primary)
                .transition(.opacity)
            }
        }
        .sheet(isPresented: $parcours.changerDeResidence) {
            FeuilleResidence()
                .feuilleACrans()
        }
        // Un lien universel (#18) : une seule porte, celle des notifications (#17).
        .onOpenURL { url in
            if let destination = LienUniversel.destination(url) { parcours.suivreDeDehors(destination) }
        }
        // « Continuer sur l'iPhone » depuis la montre (#226) : une résidence déjà connue seule.
        .onContinueUserActivity(ClocheSurLiPhone.type) { activite in
            if let destination = Destination.clocheDeLaMontre(activite.userInfo) {
                parcours.suivreDeDehors(destination, decouvrir: false)
            }
        }
        .sheet(item: $parcours.porte.pageWeb) { page in
            SiteDansLApp(url: page.url)
        }
        .environment(\.palette, palette)
        // La langue du compte de la résidence ouverte, sinon celle de l'appareil (#540).
        .langueAppliquee(Langue.effective(choix: parcours.ouverteAJour?.profil?.langue))
        .themeChoisi()
        .animation(.smooth(duration: 0.35), value: parcours.ouverte)
        .animation(.smooth(duration: 0.35), value: parcours.porteDuCompte)
        .avisEphemere(parcours.avisDesPortes)
        .animation(.smooth(duration: 0.4), value: palette.code)
        .onChange(of: palette.code, initial: true) { ApparenceNavigation.appliquer(palette) }
        .lecturePosture($parcours.posture)
        .poserHorsFeuille(PresentationNavigation.pour(classe, posture: parcours.posture)) { parcours.presenter($0) }
    }
}
