// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import SwiftUI

/// Une tuile ouverte d'un clic (#582), en plein écran : son texte entier, puis la rangée de ses
/// photos (#928), défilent seuls, à gauche ; à droite, son QR code et où en est la lecture.
///
/// La télécommande : glisser ↑ ↓ fait défiler à la main, ← → passe d'une photo à l'autre (les deux
/// mettent en pause), Lecture/Pause — ou un clic — arrête ou reprend, Retour referme. Un seul élément
/// a le focus : la page entière.
struct LectureDeTuileView: View {
    let tuile: TuileDuHall
    let diffusion: DiffusionDuFil
    let geste: () -> Void
    let lectureEnCours: (Bool) -> Void
    @State private var defilement: DefilementDeLecture
    @FocusState private var focalisee: Bool
    @Environment(\.palette) private var palette

    init(
        tuile: TuileDuHall, diffusion: DiffusionDuFil, reduit: Bool, geste: @escaping () -> Void,
        lectureEnCours: @escaping (Bool) -> Void
    ) {
        self.tuile = tuile
        self.diffusion = diffusion
        self.geste = geste
        self.lectureEnCours = lectureEnCours
        _defilement = State(initialValue: DefilementDeLecture(parPages: reduit, photos: tuile.photos?.nombre ?? 0))
    }

    var body: some View {
        HStack(alignment: .top, spacing: MiseTV.joint * 2) {
            fenetre
            colonne
        }
        // Dans les marges sûres de tvOS, que la présentation plein écran garde ; le fond les couvre.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.bg.ignoresSafeArea())
        .focusable()
        .focused($focalisee)
        .focusEffectDisabled()
        .onAppear { focalisee = true }
        .onMoveCommand { sens in
            switch sens {
            case .up: defilement.deplacer(.haut)
            case .down: defilement.deplacer(.bas)
            case .left: passerLesPhotos(.gauche)
            case .right: passerLesPhotos(.droite)
            @unknown default: return
            }
            geste()
        }
        .onPlayPauseCommand { lirePause() }
        .onTapGesture { lirePause() }
        .task { await defilement.defiler() }
        // Tant que le texte défile seul, personne n'est inactif : la lecture ne se coupe pas.
        .onChange(of: defilement.enCours, initial: true) { _, enCours in lectureEnCours(enCours) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("hall.lecture")
        .accessibilityValue(tuile.id)
    }

    /// Le contenu, décalé par le défilement dans une fenêtre qui le coupe : le haut et le bas
    /// s'estompent quand il en reste à lire.
    private var fenetre: some View {
        GeometryReader { vue in
            ContenuDeLecture(tuile: tuile, diffusion: diffusion, defilement: defilement)
                .padding(MiseTV.dedans * 2)
                .frame(width: vue.size.width, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { defilement.hauteurContenu = $0 }
                .offset(y: -defilement.decalage)
                .animation(defilement.glissement, value: defilement.decalage)
        }
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { defilement.hauteurVue = $0 }
        .background(palette.fond(de: tuile))
        .clipShape(.rect(cornerRadius: MiseTV.rayon * 1.5, style: .continuous))
    }

    /// Le QR code de la tuile, l'état de la lecture, et sa progression.
    private var colonne: some View {
        VStack(alignment: .leading, spacing: MiseTV.joint) {
            if let (lien, titre) = tuile.lienUnique {
                VStack(spacing: 14) {
                    CodeQRView(adresse: diffusion.adresse(lien), cote: MiseTV.codeQRAgrandi, titre: titre)
                    Text(EcranDeHall.ouvrirDansLApp)
                        .font(.callout.weight(.semibold))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(MiseTV.dedans)
                .background(palette.surface, in: .rect(cornerRadius: MiseTV.rayon, style: .continuous))
            }
            Spacer(minLength: 0)
            etat
        }
        .foregroundStyle(palette.text)
        .frame(width: MiseTV.colonneLecture)
    }

    private var etat: some View {
        let (libelle, aide, symbole) =
            defilement.aLaFin
            ? (EcranDeHall.lectureFinie, EcranDeHall.pourRelire, "checkmark")
            : defilement.enPause
                ? (EcranDeHall.lectureEnPause, EcranDeHall.pourReprendre, "pause.fill")
                : (EcranDeHall.lectureAutomatique, EcranDeHall.pourArreter, "play.fill")
        return VStack(alignment: .leading, spacing: 10) {
            Label(libelle, systemImage: symbole).font(.headline)
            Text(aide).font(.caption).foregroundStyle(palette.textMuted)
            Text(EcranDeHall.glisserPourDefiler).font(.caption).foregroundStyle(palette.textMuted)
            if defilement.photos.defile {
                Text(EcranDeHall.glisserPourLesPhotos).font(.caption).foregroundStyle(palette.textMuted)
            }
            ProgressView(value: defilement.progression)
                .tint(palette.primary)
                .accessibilityIdentifier("hall.lecture.progression")
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("hall.lecture.etat")
    }

    private func lirePause() {
        defilement.lirePause()
        geste()
    }

    /// Une photo de plus ou de moins — et VoiceOver dit lesquelles sont à l'écran : la page, seul
    /// élément à avoir le focus, ne le lui apprend pas.
    private func passerLesPhotos(_ sens: DefilementDeLecture.Sens) {
        defilement.deplacer(sens)
        if let vues = defilement.photosVues { AccessibilityNotification.Announcement(vues).post() }
    }
}

extension DefilementDeLecture {
    /// Le mouvement d'un décalage, celui du texte comme celui des photos : un fondu par page sous le
    /// mouvement réduit ; seul, une seconde de glissement continu ; à la main, une réponse vive.
    var glissement: Animation {
        if parPages { return .easeInOut(duration: RythmeTV.fondu) }
        return enPause ? .smooth(duration: 0.4) : .linear(duration: 1)
    }
}
