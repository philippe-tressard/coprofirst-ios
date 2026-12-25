# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Les tables du juge des touchers (`touchers_onglets.py`) : ses exceptions datées, les
touchers qui ont leur POINT COMMUN et ceux qui BASCULENT. Séparées du juge pour qu'il tienne
sous les 500 lignes (#699) ; leur sens est dit dans la docstring du juge."""

from __future__ import annotations

# (fichier relatif à la racine, appel normalisé) → la raison, datée.
EXCEPTIONS = {
    ("CoproFirstUITests/AvisReglementUITests.swift", "app.toucher(onglets)"): (
        "aux tailles d'accessibilité, les onglets de la Résidence sont un MENU : une reprise "
        "le refermerait (toucher non idempotent, Gestes.swift) — 23/11/2026, #334"
    ),
    ("CoproFirstUITests/HistoriqueUITests.swift", "ouvrirLesGestes() finit par un geste nu"): (
        "le « ⋯ » d'une entrée est un MENU (`BoutonDesGestes`) : une reprise le refermerait ; "
        "l'appelant lit le geste du menu — 09/12/2026, #532"
    ),
    ("CoproFirstUITests/ConnexionUITests.swift", "toucherAuDessin(valider)"): (
        "ce test PROUVE qu'un seul toucher suffit (#47) : une reprise cacherait le bouton sous le "
        "clavier — 24/12/2026, #788"
    ),
    ("CoproFirstUITests/SaisieAffaireUITests.swift", 'app.toucher(el(app, "nouvelle.categorie.nuisance"))'): (
        "ces tests PROUVENT qu'un seul toucher choisit encore la catégorie (#801) : une reprise "
        "cacherait un toucher voulu que la garde du défilement aurait refusé — 25/12/2026, #801"
    ),
}

#: motif entier de l'identifiant d'un toucher → son point commun, qui attend l'effet.
POINTS_COMMUNS = {
    r"affaire\.modifier": "app.ouvrirModificationAffaire() (AttenteDetailAffaire.swift, #400)",
    # L'id en clair ou interpolé (`\\(id)`) : le point commun lui-même l'interpole, avec `jusqua:`.
    r"modifier\.prestataire\.(?:\d+|\\\(\w+\))\.retirer": "app.retirerPrestataire(id) (AttenteDetailAffaire.swift, #390)",
    # #390 : trois touchers perdus sous charge, dont l'effet ne se lisait pas. Chacun est
    # idempotent — ouvrir une page, choisir une catégorie, ouvrir une confirmation.
    r"barre\.[\w-]+": "app.toucher(entrée, jusqua: ce que montre la page) — la barre latérale (#390)",
    r"nouvelle\.categorie\.(?:\w+|\\\(\w+\))": (
        'app.toucher(vignette, jusqua: app.elementRetenu("nouvelle.categorie.…")) (#390)'),
    r"avis\.(?:\d+|\\\(\w+\))\.retirer": "app.toucher(retirer, jusqua: confirmation) (#390)",
    # #681 : le toucher du Toit perdu sous charge (run 50072337336), la tête lue aussitôt.
    r"[\w-]+\.perimetre\.(?!lieu$)(?:[\w/-]+|\\\(\w+\))": "app.retenir(pastille) (AttenteEtat.swift, #681)",
    # #685 : un toucher parti sans effet. `BoutonsFeuille` retire « Enregistrer » pendant l'envoi.
    r"modifier\.prestataires\.ajouter": "app.choisir(choix, dans: ajouter, jusqua: ligne) (ChoixDuMenu.swift)",
    r"acces\.feuille\.enregistrer": "app.toucher(enregistrer, jusqua: l'avis ou l'erreur) (#685)",
    # #699 : « Noter » perdu sous charge, la fiche restée sans feuille (run 50301960186).
    r"(?:prestataire|contrat)\.(?:\d+|\\\(\w+\))\.noter": "app.toucher(noter, jusqua: app.elementAcces(\"avis.enregistrer\")) (#699)",
    # #708 : la cloche touchée, la feuille jamais montée (main 42da201, Interface 6/6).
    r"cloche": "app.toucher(cloche, jusqua: ce que montre la feuille des notifications) (#708)",
    # #708 : « Tout sélectionner » perdu sous charge (run de 54c91c1), la sélection restée vide.
    r"notifications\.toutSelectionner": "app.basculerAuLibelle(bouton, vers: \"Tout désélectionner\") (AttenteEtat.swift, #708)",
    # #744 : « Renouvellements » du Reporting perdu sous charge (run 51198984614), le mode resté.
    r"reporting\.mode\.[\w-]+": "app.toucher(mode, jusqua: ce que montre le mode) (#744)",
    # #762 : l'accord perdu sous charge (run 51320610027), la feuille restée et la connexion jamais partie.
    r"confirmationHote\.confirmer": "ConfirmationHoteUITests.confirmer(app, jusqua: ce que montre la suite) (#762)",
    # #788 : une carte touchée sans effet, sa fiche jamais ouverte ; trois alertes touchées, « (3) »
    # jamais dit. Choisir une alerte BASCULE, mais hors de BASCULES : son effet EST son état, le compte
    # du bouton — la reprise ne part que s'il n'a pas bougé.
    r"fil\.(?:ticket|sondage)_\w+:\d+|fil\.document:\d+|affaires\.carte\.[\w-]+|annonce\.\d+": (
        "app.toucher(carte, jusqua: ce que montre sa fiche) (#788)"),
    r"notification\.(?:\d+|\\\(\w+\))": (
        'app.toucher(ligne, jusqua: app.elementDisant("notifications.supprimerSelection", "(n)")) (#788)'),
    # #788 : « Se connecter » touché au dessin (PR #782, iPad), la feuille absente 30 s plus tard ; cause non établie.
    r"connexion\.valider": "ConfirmationHoteUITests.valider(app) — jusqu'à la confirmation de l'hôte (#788)",
    # #788 : « Modifier mes informations » touché après 44 s de gel, la feuille jamais constatée (run
    # 51702908685) — et tout bouton posé sur une page qui OUVRE UNE FEUILLE. Pas l'entrée d'un menu
    # (`message.geste.modifier`) : le menu refermé, elle n'est plus là pour une reprise.
    r"profil\.modifierIdentite|affaire\.(?:suite|repondre)|affaires\.nouvelle|communaute\.creer"
    r"|delegations\.nouvelle|televisions\.appairer|pastille\.residence|avis\.(?:\d+|\\\(\w+\))\.modifier"
    r"|cs\.annuaire\.\w+\.(?:ajouter|modifier)": "app.toucher(bouton, jusqua: ce que montre sa feuille) (#788)",
    # #788 : « Tout marquer lu » touché après 18 s de gel, le bouton resté (run 51577868927). Son effet
    # est une DISPARITION : `jusqua:` attend un élément qui apparaît, il ne la lit pas.
    r"notifications\.toutMarquerLu": "app.toucherJusquaDisparition(tout) (AttenteEtat.swift, #788)",
}
#: Les motifs de POINTS_COMMUNS qui BASCULENT : `jusqua:` ne les excuse pas, leur reprise se
#: décide sur leur état (`app.retenir`) — ou, pour un menu, sur son choix (`app.choisir`).
BASCULES = {
    r"[\w-]+\.perimetre\.(?!lieu$)(?:[\w/-]+|\\\(\w+\))",
    r"modifier\.prestataires\.ajouter",
    r"notifications\.toutSelectionner",
}
