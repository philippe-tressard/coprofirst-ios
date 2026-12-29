// SPDX-FileCopyrightText: 2026 Philippe TRESSARD
// SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore

import XCTest

/// Le point d'attente commun des tests du détail d'une affaire (#98) : on attend le
/// détail CHARGÉ, jamais une durée, puis le reste se lit par `.exists`. Chaque attente
/// a le plafond de toutes (`Attente.plafond`).
extension XCUIApplication {
    /// Le détail de l'affaire `numero` est chargé : son numéro (le squelette porte
    /// « A-0000 ») ET son bandeau, posé dans la même vue — 🔗 est offert à tout lecteur
    /// (`GesteAffaire.offerts`). Après, chaque icône du bandeau, chaque message et chaque
    /// suite se lit par `.exists` : rien n'arrive plus tard.
    ///
    /// Le numéro est au titre de la barre quand la fiche est poussée (iPhone) ; dans
    /// l'en-tête (`affaire.numero`) quand elle est à côté de sa liste (iPad, #222) — la
    /// colonne de fiche n'a pas de barre à elle. `ficheACote` dit laquelle.
    @MainActor
    func attendreDetailAffaire(_ numero: String) -> Bool {
        guard numeroDuDetail(numero).apparait() else { return false }
        return elementAcces("affaire.partager").apparait()
    }

    /// Ouvrir le détail de l'affaire `numero` en touchant `carte` (une carte du fil, une ligne
    /// d'une liste) JUSQU'À son numéro, puis l'attendre chargé — le seul chemin d'un test vers
    /// un détail, que `scripts/touchers_onglets.py` tient. Nu, un toucher perdu sous charge
    /// laissait le fil, et le test rougissait 30 s plus loin sur l'attente du détail, puis sur
    /// chaque geste qui suivait (main be4a5ad, MessagesAffaireUITests, #458). Ouvrir une fiche
    /// est idempotent : la reprise, déclarée au résumé, ne part que si le numéro n'est toujours
    /// pas là et la carte encore là (`toucher(_:jusqua:)`).
    @MainActor
    func ouvrirAffaire(
        _ carte: XCUIElement, numero: String, file: StaticString = #filePath, line: UInt = #line
    ) -> Bool {
        toucher(carte, jusqua: numeroDuDetail(numero), file: file, line: line)
        return attendreDetailAffaire(numero)
    }

    /// Le dossier ouvert depuis SA carte du Fil, amenée d'abord : la liste ne crée une carte qu'en
    /// approchant. Attendue sans défiler, celle d'A-0045 n'existait plus dès que la carte d'au-dessus
    /// gagnait une ligne — « Stand-by jusqu'au … », #879 (PR 886, lots 2 et 5).
    @MainActor
    func ouvrirAffaireDuFil(
        _ carte: String, numero: String, file: StaticString = #filePath, line: UInt = #line
    ) -> Bool {
        XCTAssertTrue(elementAcces("fil.ticket_ouvert:41").apparait(), "le fil est chargé", file: file, line: line)
        let carte = elementAcces(carte)
        XCTAssertTrue(amener(carte), "la carte \(numero), dans le fil", file: file, line: line)
        return ouvrirAffaire(carte, numero: numero, file: file, line: line)
    }

    /// Le numéro du détail chargé : au titre de la barre (fiche poussée), ou dans l'en-tête
    /// (fiche à côté de sa liste, `ficheACote`).
    @MainActor
    private func numeroDuDetail(_ numero: String) -> XCUIElement {
        ficheACote
            ? descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == 'affaire.numero' AND label == %@", numero)).firstMatch
            : navigationBars[numero]
    }

    /// ✏️ du bandeau, JUSQU'À la feuille « Modifier » lue (son « Enregistrer ») — le seul
    /// toucher de `affaire.modifier`, que `scripts/touchers_onglets.py` tient. Nu, un toucher
    /// perdu sous charge laissait le détail sans feuille, et le test rougissait 30 s plus loin
    /// sur sa première ligne (main 1c47c05, échantillon iPad du 25/11, #400). Ouvrir une
    /// feuille est idempotent : la reprise est déclarée au résumé, et ne part que si la feuille
    /// n'est toujours pas là (`toucher(_:jusqua:)`).
    @MainActor
    func ouvrirModificationAffaire(file: StaticString = #filePath, line: UInt = #line) {
        toucher(elementAcces("affaire.modifier"), jusqua: buttons["modifier.enregistrer"], file: file, line: line)
    }

    /// `nil` tant que rien n'a changé dans la feuille « Modifier » (« Enregistrer » inactif) ; sinon l'`etape`
    /// où c'est arrivé et ce que la feuille porte alors. Lue après CHAQUE geste qui ne doit rien changer :
    /// une seule lecture, tous les gestes faits, ne disait ni lequel ni quoi (main 8feda83, 24/12/2026, #776).
    @MainActor
    func modificationChangee(_ etape: String) -> String? {
        let enregistrer = buttons["modifier.enregistrer"]
        guard enregistrer.isEnabled else { return nil }
        // Relu : un état vrai une seule fois serait une lecture fausse, pas un changement.
        let relu = enregistrer.isEnabled
        var champs: [String] = []
        func lire(_ element: XCUIElementSnapshot) {
            let id = element.identifier
            if id.hasPrefix("nouvelle.categorie.") {
                if element.isSelected { champs.append("\(id) retenue") }
            } else if id.hasPrefix("modifier.") {
                champs.append("\(id) = « \(element.value ?? element.label) »")
            }
            element.children.forEach(lire)
        }
        if let arbre = try? snapshot() { lire(arbre) } else { champs = ["feuille illisible"] }
        return "la feuille a changé \(etape) (relu actif : \(relu)) — \(champs.joined(separator: " ; "))"
    }

    /// Le × du prestataire `id` dans la feuille « Modifier », JUSQU'À « Enregistrer » devenu actif —
    /// le seul toucher de `modifier.prestataire.<id>.retirer`, que `scripts/touchers_onglets.py`
    /// tient. Nu, un toucher perdu sous charge laissait la ligne et la feuille ouverte (main 67be1cd,
    /// 22/11 : le toucher parti à t = 128 s, « Enregistrer » resté inactif ; #390). La reprise ne part
    /// que si le × est encore là : il porte l'`id` du prestataire, pas son rang, elle ne retire donc
    /// jamais un autre prestataire. L'effet est « Enregistrer » actif, pas la ligne disparue : une
    /// feuille fermée par un toucher égaré n'a plus de ligne non plus. Il ne se lit qu'au PREMIER
    /// changement de la feuille (déjà actif, il ne prouverait rien) : d'où la précondition.
    @MainActor
    func retirerPrestataire(_ id: Int, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(
            modificationChangee("avant le ×"), "le × se lit au premier changement de la feuille",
            file: file, line: line)
        let retirer = elementAcces("modifier.prestataire.\(id).retirer")
        XCTAssertTrue(amener(retirer), "chaque prestataire a son ×", file: file, line: line)
        let actif = buttons.matching(
            NSPredicate(format: "identifier == 'modifier.enregistrer' AND isEnabled == true")).firstMatch
        toucher(retirer, jusqua: actif, file: file, line: line)
    }
}

extension XCUIApplication {
    /// Une fiche s'ouvre-t-elle à côté de sa liste ? Comme l'app le décide : la fenêtre en
    /// classe régulière ET plus large que haute (`FicheParDessus`) — en portrait, l'iPad
    /// pousse la fiche par-dessus la liste, comme l'iPhone. Jamais l'appareil.
    @MainActor
    var ficheACote: Bool {
        let fenetre = windows.firstMatch
        return fenetre.horizontalSizeClass == .regular && fenetre.frame.width > fenetre.frame.height
    }
}
