#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que la skill `swiftui-patterns` interdit d'écrire dans le code de l'app (#345 à #348).

Les règles qu'elle énonce et que rien ne tenait (audit du 23/11/2026) :

- **formats** : une date, un nombre, un montant s'écrivent par `FormatsDuSite`, fr-FR et fuseau
  de Paris — jamais `.formatted(`, `format: .dateTime`, `format: .number`, un `DateFormatter` ou
  un `NumberFormatter` hors de `Commun/Texte/` (#346 : onze formats écrits dans des écrans, trois
  au fuseau de l'appareil) ;
- **fuseau** : le jour et l'année se prennent à Paris, comme le serveur et le site — jamais
  `Calendar.current` ni `TimeZone.current` hors de `Commun/Texte/` : `FormatsDuSite.annee`,
  `.jourISO`, ou `Chronologie.calendrier` (#522 : la semaine du fil ; #524 : l'année des
  relevés, rangés l'an d'avant à New York). Un `Calendar(identifier:)` sans `timeZone` échappe au
  motif : il se relit à la revue ;
- **mesures** : un rayon de coin et un cadre de 44 pt se lisent dans `Mise` (`Charte/`) — jamais
  `cornerRadius: <nombre>` ni `frame(… 44 …)` hors de `Charte/` (#347). Les petits espacements
  (`spacing:`, `padding`) restent libres : la skill le dit ;
- **lectures à la main** : l'API se lit par le client généré — jamais `.data(from:` ou
  `.data(for:` d'une `URLSession` hors des lectures nommées ici, ni le préfixe `"api/` hors de
  `ClientCoproFirst.swift` (#345 : le logo demandé à la main) ;
- **recopies** (#348) : un lien `mailto:` ou `tel:` se forme par `LienDeContact` ; le chemin
  d'une affaire se lit dans la table générée (`CheminDuSite.affaires`), jamais `"/tickets…"`
  écrit ; une feuille de saisie se pose dans `FeuilleDeSaisie`, jamais son squelette recopié
  (la phrase d'erreur en tête de formulaire en est la signature) ;
- **dépliages** (#384) : un en-tête qui déplie dit son état et son indication par
  `.depliage(…)` — jamais une indication « Déplie… / Replie… » écrite sur place, sans l'état
  que les tests d'interface lisent (`deplier(_:)`) ;
- **adresses** (#606) : une page du site s'adresse par sa route — `CheminDuSite.adresse(page:sur:)`
  pour une page du menu (la route générée), `adresse(chemin:sur:)` pour une route du site hors
  menu, déclarée dans `CheminDuSite` — jamais `adresse.appending(path: "faq")` écrit dans un
  écran (la FAQ et la politique de confidentialité l'écrivaient). Le motif lit une URL nommée
  `adresse` ou `installation`, les noms de tout le code : une autre se relit à la revue ;
- **surfaces** (#605) : le fond `surface` au rayon de la charte, et son filet, se posent par
  `.surface(contour:)` (`Commun/Composants/Surface.swift`) — jamais
  `.background(palette.surface, in: .rect(cornerRadius: …))` recopié (onze vues le recopiaient) ;
- **états** (#601) : un chevron qui TOURNE avec un état (`rotationEffect(.degrees(ouvert ? …`) est
  un en-tête qui déplie : son fichier pose autant de `.depliage(` que de chevrons tournés — la
  carte d'un contrat, recopiée de la fiche prestataire, avait perdu l'état et l'indication ;
- **barres** (#648) : une barre sous le grand titre (onglets, rubriques) se pose par
  `.barreSousLeTitre { … }` (`Commun/MiseEnPage/BarreSousLeTitre.swift`), au-dessus du contenu —
  jamais `safeAreaBar(`, dont l'effet de bord floutait le grand titre de Ma résidence et de la
  Communauté sous iOS 26.5, sans qu'aucun test d'interface puisse le voir ;
- **fonds** (#883) : le fond de la charte sous une page ou une feuille se pose par
  `.fondDePage()`, ou `.fondDeFormulaire()` pour une liste ou un formulaire
  (`Commun/Composants/FondDePage.swift`) — jamais `.background(palette.bg)`, qui s'arrête au bord du
  clavier et laisse le blanc du système dans ses coins arrondis (56 lignes l'écrivaient). Une barre
  ou un petit élément, dont le fond ne doit pas déborder, se déclare dans `EXCEPTIONS` ;
- **feuilles longues** (#884, règle de FICHIER) : une feuille qui porte ses boutons dans la barre
  (`.cancellationAction`, `.confirmationAction`, `BoutonsFeuille`) passe par `FeuilleDeSaisie`, ou
  pose `.barreDeFeuille()` — sans quoi iOS 27 replie la barre au défilement, et « Annuler » quitte
  l'écran et l'arbre d'accessibilité. Une présence dans le fichier, pas une par feuille ;
- **années** (#941) : le faux serveur et ses réponses simulées ne calculent aucune année — celle
  d'un exercice vient des réponses simulées, l'instant d'un geste de l'horloge du service simulé
  (`ServiceSimule.maintenant`). Un avis rangé dans « l'année du jour » ouvrait un exercice vide dès
  le 01/01/2027, et l'essai qui le comptait est tombé au changement d'année ;
- **jours** (#942) : le faux serveur ne compare rien au jour du POSTE (`< Date.now`,
  `> FormatsDuSite.jourISO(.now)`) — le jour se lit à l'horloge du service simulé, ou se reçoit de
  qui l'appelle. Une fiche simulée datée une fois pour toutes devenait « à vérifier » un an après,
  sans changement de code.

Une divergence légitime se déclare dans `EXCEPTIONS` : le fichier, la règle, le NOMBRE de lignes
qu'elle couvre et sa raison. Une ligne de plus est refusée ; une de moins aussi — l'exception
ne sert plus autant, son nombre baisse (plafond décroissant). Les tests (ils écrivent les valeurs
attendues), les fichiers générés (`Genere/`) et les commentaires ne sont pas lus.

Sortie : 0 conforme, 1 refus, 2 INCONNU (moins de `PLANCHER` fichiers lus). `--autotest`.
"""

from __future__ import annotations

import pathlib
import re
import sys
import tempfile

RACINE = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RACINE / "scripts"))
import portee  # noqa: E402  (la liste des dossiers, #341)

#: En deçà, la portée a cassé : INCONNU, jamais conforme (standards/04).
PLANCHER = 100

REGLES: dict[str, tuple[re.Pattern[str], str, str]] = {
    # règle : (motif, dossier où elle est permise, la consigne)
    "formats": (
        re.compile(r"\.formatted\(|format:\s*\.(?:dateTime|number)\b|\b(?:Date|Number)Formatter\("),
        "CoproFirst/Commun/Texte/",
        "par FormatsDuSite (Commun/Texte/FormatsDuSite.swift), fr-FR et fuseau de Paris",
    ),
    "fuseau": (
        re.compile(r"\b(?:NS)?(?:Calendar|TimeZone)\.(?:current|autoupdatingCurrent|local)\b"),
        "CoproFirst/Commun/Texte/",
        "à Paris : FormatsDuSite.annee(_:), .jourISO(_:), ou Chronologie.calendrier",
    ),
    "mesures": (
        re.compile(r"cornerRadius:\s*\d|\.frame\([^)]*\b44\b"),
        "CoproFirst/Charte/",
        "par Mise (Charte/Charte.swift) : rayon, rayonTuile, cible, medaillon…",
    ),
    "lectures": (
        re.compile(r"\.data\((?:from|for):|\"/?api/"),
        "Paquets/ClientAPI/Sources/ClientAPI/ClientCoproFirst.swift",
        "par le client généré (ServiceAPI.client, ou clientPublic pour une route publique)",
    ),
    "contacts": (
        re.compile(r"\"(?:mailto|tel):"),
        "CoproFirst/Commun/Composants/LienDeContact.swift",
        "par LienDeContact.courriel(_:) ou .appel(_:)",
    ),
    "chemins": (
        re.compile(r"\"/?tickets(?:[/\"]|\\\()"),
        "CoproFirst/Navigation/PagesParDefaut.swift",
        "par CheminDuSite.affaires, .affaire(_:), .adresse(affaire:sur:) — la route générée",
    ),
    "feuilles": (
        re.compile(r"MessageErreur\(texte: erreur\)\.listRowInsets"),
        "CoproFirst/Commun/Composants/FeuilleDeSaisie.swift",
        "par FeuilleDeSaisie(titre:erreur:) { … } barre: { BoutonsFeuille(…) }",
    ),
    "adresses": (
        re.compile(r"\b(?:adresse|installation)\.appending\(path:\s*\""),
        "CoproFirst/Session/Audience/",
        "par CheminDuSite.adresse(page:sur:) — la route générée — ou adresse(chemin:sur:) d'une route déclarée",
    ),
    "surfaces": (
        re.compile(r"\.background\(palette\.surface,\s*in:\s*\.rect\(cornerRadius:"),
        "CoproFirst/Commun/Composants/Surface.swift",
        "par .surface(contour:) — le fond, le rayon de la charte et le filet, écrits une fois",
    ),
    "barres": (
        re.compile(r"\.?safeAreaBar\("),
        "CoproFirst/Commun/MiseEnPage/BarreSousLeTitre.swift",
        "par .barreSousLeTitre { … } — la barre au-dessus du contenu, le grand titre net",
    ),
    "depliages": (
        re.compile(r"accessibilityHint\([^)]*(?:\"(?:Déplie|Replie)|\.(?:deplier|replier)\b)"),
        "CoproFirst/Commun/Composants/Depliage.swift",
        "par .depliage(ouvert:deplier:replier:) — l'état en valeur, que deplier(_:) lit",
    ),
    "fonds": (
        re.compile(r"\.background\(\s*palette\.bg\s*(?:\)|,\s*ignoresSafeAreaEdges)|\.background\s*\{\s*palette\.bg\b"),
        "CoproFirst/Commun/Composants/FondDePage.swift",
        "par .fondDePage(), ou .fondDeFormulaire() pour une liste ou un formulaire — sous le clavier aussi",
    ),
    "annees": (
        re.compile(r"\bannee\(|\.component\(\.year\b|dateComponents\(\[[^\]]*\.year\b|toGranularity:\s*\.year\b"),
        "CoproFirst/Commun/Texte/",
        "l'année d'un exercice se lit des réponses simulées (FixturesNotations.exerciceCourant), jamais de l'horloge",
    ),
    "jours": (
        re.compile(r"(?:(?<!-)[<>]=?|\.\.[.<])\s*(?:FormatsDuSite\.jourISO\()?(?:Date)?\.now\b"),
        "CoproFirst/Commun/Texte/",
        "le jour du faux serveur se lit à son horloge (ServiceSimule.maintenant) ou se reçoit de qui appelle",
    ),
}

#: Les fichiers du faux serveur et de ses réponses simulées.
FAUX_SERVEUR = re.compile(r"/(?:[^/]*Simule[^/]*|Fixtures[^/]*|Magasin[^/]*)\.swift$")
#: Une règle qui ne vaut que pour eux (#941, #942).
FICHIERS = {"annees": FAUX_SERVEUR, "jours": FAUX_SERVEUR}

#: Une règle qui ne vaut que pour une cible : l'Apple TV a sa surface, `surfaceDeTuile` (#605), et
#: aucun clavier posé sur ses pages (#883).
PORTEES = {"surfaces": "CoproFirst/", "fonds": "CoproFirst/"}

#: Règle de FICHIER (#601) : chaque chevron tourné par un état a son `.depliage(`.
CHEVRON_TOURNE = re.compile(r"rotationEffect\(\.degrees\(\s*!?[\w.]+\s*\?")
DEPLIAGE = re.compile(r"\.depliage\(")
ETATS = "par .depliage(ouvert:deplier:replier:) sur l'en-tête qui tourne son chevron — ou EnTeteDepliable"

#: Règle de FICHIER (#884) : les boutons d'une feuille dans une barre qui ne se replie pas.
BOUTON_DE_BARRE = re.compile(r"placement:\s*\.(?:cancellation|confirmation)Action\b|\bBoutonsFeuille\(")
BARRE_FIXE = re.compile(r"\bFeuilleDeSaisie\(|\.barreDeFeuille\(\)")
BARRES_DE_FEUILLE = "par FeuilleDeSaisie, ou .barreDeFeuille() sur le contenu de la pile — la barre reste au défilement"
#: Règle de FICHIER (#888) : le repère d'une pastille se pose après son accessibilité.
REPERE_AVANT = re.compile(r"\.repereDePastille\(.*\)\s*\.accessibility")
REPERES = ".repereDePastille(…) EN DERNIER : avant, il élargit le cadre de la pastille du retrait du fondu"
CONSIGNES_DE_FICHIER = {"etats": ETATS, "barre-de-feuille": BARRES_DE_FEUILLE, "repere": REPERES}

#: (fichier, règle) → (nombre de lignes, raison). Une raison dit pourquoi, et depuis quand.
EXCEPTIONS: dict[tuple[str, str], tuple[int, str]] = {
    ("CoproFirst/Donnees/Apercu.swift", "formats"): (
        1, "des données SIMULÉES : un horodatage ISO, comme le serveur sérialise ses colonnes "
           "(24/11/2026)"),
    ("CoproFirst/Fonctions/Communaute/Formulaires.swift", "formats"): (
        1, "le prix d'une annonce en SAISIE : le champ lit ce que tape le clavier de l'appareil, "
           "ce n'est pas un affichage (24/11/2026)"),
    ("Paquets/ClientAPI/Sources/ClientAPI/ClientCoproFirst.swift", "formats"): (
        1, "le transcodeur des dates de l'API (ISO 8601) : ce qui part au serveur, pas un affichage "
           "(24/11/2026)"),
    ("CoproFirst/Commun/Composants/LogoResidence.swift", "mesures"): (
        1, "l'arrondi du logo, proportionné à son cadre (5 pt pour 44), pas un rayon de carte "
           "(24/11/2026)"),
    ("CoproFirst/Donnees/ServiceSimule+Logo.swift", "mesures"): (
        1, "le DESSIN du logo d'une résidence simulée (UIBezierPath), pas une vue (24/11/2026)"),
    ("CoproFirst/Entree/EnSavoirPlus/EnSavoirPlusView.swift", "mesures"): (
        2, "la carte de présentation d'« En savoir plus », plus ronde que les cartes de liste : "
           "le rendu validé de l'accueil (24/11/2026)"),
    ("CoproFirst/Fonctions/EspaceCS/Reporting/RepartitionCroisee.swift", "mesures"): (
        3, "les barres d'un graphique (4 et 2 pt), à l'échelle de leur épaisseur (24/11/2026)"),
    ("CoproFirst/Fonctions/Residence/Apercu+Residence.swift", "chemins"): (
        2, "des entrées SIMULÉES du carnet, à la forme que sert le serveur (`lien`) (24/11/2026)"),
    ("CoproFirst/Fonctions/Notifications/BoiteSimulee.swift", "chemins"): (
        1, "une alerte SIMULÉE de la cloche, à la forme que sert le serveur (`lien`) (25/12/2026, #809)"),
    ("CoproFirst/Entree/Contenu/Vitrine.swift", "lectures"): (
        1, "`contenu.json` du SITE coprofirst.fr, pas l'API d'une installation (#51)"),
    ("CoproFirst/Session/PreuveAASA.swift", "adresses"): (
        1, "`/.well-known/apple-app-site-association` : un chemin de protocole, pas une page du "
           "site (13/12/2026, #606)"),
    ("Paquets/ClientAPI/Sources/ClientAPI/ClientCoproFirst.swift", "adresses"): (
        1, "le préfixe `/api` du client, écrit là seulement (13/12/2026, #606)"),
    ("CoproFirst/Session/PreuveAASA.swift", "lectures"): (
        1, "`/.well-known/apple-app-site-association`, la preuve d'un hôte : pas une route du "
           "contrat (#82)"),
    ("CoproFirst/Commun/Detail/Affaire/Fil/FilAffaire.swift", "etats"): (
        1, "le fil d'une affaire dit son état par sa propre valeur d'accessibilité (garder ouvert, "
           "regard de 4 s : `DepliageDuFil`), pas un dépliage à deux états (13/12/2026, #601)"),
    ("CoproFirst/Session/ServiceAPI+Detail.swift", "lectures"): (
        1, "les photos et pièces jointes de `/uploads/`, servies hors du contrat, derrière la "
           "session (forward_auth)"),
    ("CoproFirst/Commun/Detail/Affaire/ServiceGestesAffaire+Simule.swift", "jours"): (
        2, "la date de fin et la reprise d'un stand-by, refusées hors bornes : les dossiers simulés se "
           "datent du jour (`Apercu`), aucun essai n'y pose une date fixe — à passer à l'horloge du "
           "service quand ce fichier se touche (01/01/2027, #942)"),
    ("CoproFirst/Commun/Composants/BoutonsFeuille.swift", "barre-de-feuille"): (
        2, "les deux boutons eux-mêmes : la feuille qui les emploie tient sa barre (29/12/2026, #884)"),
    ("CoproFirst/Fonctions/Notifications/NotificationsView.swift", "barre-de-feuille"): (
        1, "page ou feuille : la feuille de la cloche pose `.barreDeFeuille()` sur elle, la page garde le "
           "repli (29/12/2026, #884)"),
    ("CoproFirst/Commun/Compte/AccordMesure.swift", "fonds"): (
        1, "la barre des réponses, posée au bas de la feuille : son fond ne déborde pas d'elle "
           "(29/12/2026, #883)"),
}

COMMENTAIRE = re.compile(r"^\s*//")


def lignes_fautives(chemin: str, texte: str) -> dict[str, list[str]]:
    """Par règle, les lignes d'un fichier qui l'enfreignent, « chemin:ligne : extrait »."""
    fautes: dict[str, list[str]] = {}
    if "/Genere/" in chemin:
        return fautes
    chevrons: list[str] = []
    boutons: list[str] = []
    depliages = 0
    for numero, ligne in enumerate(texte.splitlines(), 1):
        if COMMENTAIRE.match(ligne):
            continue
        code = ligne.split(" // ")[0]
        for nom, (motif, permis, _) in REGLES.items():
            if nom in FICHIERS and not FICHIERS[nom].search(chemin):
                continue
            if motif.search(code) and not chemin.startswith(permis) and chemin.startswith(PORTEES.get(nom, "")):
                fautes.setdefault(nom, []).append(f"{chemin}:{numero} : {ligne.strip()[:90]}")
        if CHEVRON_TOURNE.search(code):
            chevrons.append(f"{chemin}:{numero} : {ligne.strip()[:90]}")
        depliages += len(DEPLIAGE.findall(code))
        if BOUTON_DE_BARRE.search(code) and chemin.startswith("CoproFirst/"):
            boutons.append(f"{chemin}:{numero} : {ligne.strip()[:90]}")
    if len(chevrons) > depliages:
        fautes["etats"] = chevrons
    if boutons and not BARRE_FIXE.search(texte):
        fautes["barre-de-feuille"] = boutons
    for m in REPERE_AVANT.finditer(texte):
        numero = texte.count("\n", 0, m.start()) + 1
        fautes.setdefault("repere", []).append(f"{chemin}:{numero} : {m.group().splitlines()[0][:90]}")
    return fautes


def juger(racine: pathlib.Path) -> tuple[int, list[str]]:
    """Le nombre de fichiers lus, et les refus."""
    refus: list[str] = []
    trouvees: dict[tuple[str, str], list[str]] = {}
    lus = 0
    for f in portee.fichiers(racine, portee.CODE):
        lus += 1
        chemin = f.relative_to(racine).as_posix()
        for nom, lignes in lignes_fautives(chemin, f.read_text(encoding="utf-8")).items():
            trouvees[(chemin, nom)] = lignes
    for cle, lignes in sorted(trouvees.items()):
        declare = EXCEPTIONS.get(cle, (0, ""))[0]
        if len(lignes) > declare:
            consigne = REGLES[cle[1]][2] if cle[1] in REGLES else CONSIGNES_DE_FICHIER[cle[1]]
            refus += [f"❌ {cle[1]} : {ligne} → {consigne}" for ligne in lignes]
    for cle, (nombre, _) in sorted(EXCEPTIONS.items()):
        lues = len(trouvees.get(cle, []))
        if lues < nombre:
            refus.append(f"❌ exception {cle[1]} de {cle[0]} : {nombre} déclarées, {lues} lues — la baisser")
    return lus, refus


def autotest() -> bool:
    cas = {
        ("CoproFirst/V.swift", "Text(date, format: .dateTime.day())"): {"formats"},
        ("CoproFirst/V.swift", "Text(n, format: .number)"): {"formats"},
        ("CoproFirst/V.swift", "LabeledContent(t, value: n.formatted())"): {"formats"},
        ("CoproFirst/V.swift", "let f = DateFormatter()"): {"formats"},
        ("CoproFirst/Commun/Texte/FormatsDuSite.swift", "valeur.formatted(style)"): set(),
        ("CoproFirst/V.swift", "Text(FormatsDuSite.nombre(n))"): set(),
        ("CoproFirst/V.swift", "let a = Calendar.current.component(.year, from: d)"): {"fuseau"},
        ("CoproFirstWatch/V.swift", "var c = Calendar.autoupdatingCurrent"): {"fuseau"},
        ("CoproFirst/V.swift", "f.timeZone = TimeZone.current"): {"fuseau"},
        ("CoproFirst/V.swift", "let c = NSCalendar.current"): {"fuseau"},
        ("CoproFirst/V.swift", "f.timeZone = NSTimeZone.local"): {"fuseau"},
        ("CoproFirst/V.swift", "let a = FormatsDuSite.annee(d)"): set(),
        ("CoproFirst/V.swift", "let c = Chronologie.calendrier"): set(),
        ("CoproFirst/V.swift", ".background(c, in: .rect(cornerRadius: 10, style: .continuous))"): {"mesures"},
        ("CoproFirst/V.swift", "RoundedRectangle(cornerRadius: 22)"): {"mesures"},
        ("CoproFirst/V.swift", ".frame(width: 44, height: 44)"): {"mesures"},
        ("CoproFirst/V.swift", ".clipShape(.rect(cornerRadius: Mise.rayon))"): set(),
        ("CoproFirst/V.swift", ".frame(width: 144)"): set(),
        ("CoproFirst/Charte/Charte.swift", ".frame(width: 44)"): set(),
        ("CoproFirst/V.swift", 'let a = adresse.appending(path: "api/config/logo.png")'): {"lectures", "adresses"},
        ("CoproFirst/V.swift", "let (d, r) = try await session.data(from: url)"): {"lectures"},
        ("CoproFirst/V.swift", "try await session.data(for: requete)"): {"lectures"},
        ("Paquets/ClientAPI/Sources/ClientAPI/ClientCoproFirst.swift", 'appending(path: "api")'): set(),
        ("CoproFirst/V.swift", 'URL(string: "mailto:\\(email)")'): {"contacts"},
        ("CoproFirst/V.swift", 'URL(string: "tel:\\(chiffres)")'): {"contacts"},
        ("CoproFirst/V.swift", 'adresse.appending(path: "tickets/\\(id)")'): {"chemins", "adresses"},
        ("CoproFirst/V.swift", 'lien.hasPrefix("/tickets/")'): {"chemins"},
        ("CoproFirst/V.swift", 'static let routeAffaires = "/tickets"'): {"chemins"},
        ("CoproFirst/V.swift", 'Text("Mes tickets")'): set(),
        ("CoproFirst/V.swift", "Section { MessageErreur(texte: erreur).listRowInsets(EdgeInsets()) }"): {"feuilles"},
        ("CoproFirst/V.swift", '.accessibilityHint(ouvert ? "Replie l\'exercice" : "Déplie l\'exercice")'): {"depliages"},
        ("CoproFirst/V.swift", ".accessibilityHint(ouvert ? Textes.replier : Textes.deplier)"): {"depliages"},
        ("CoproFirst/V.swift", '.accessibilityHint("Ouvre la fiche")'): set(),
        # Le lien de la FAQ avant #606.
        ("CoproFirst/V.swift", 'Link(t, destination: installation.adresse.appending(path: "faq"))'): {"adresses"},
        ("CoproFirst/V.swift", 'let u = installation.appending(path: "politique-de-confidentialite")'): {"adresses"},
        ("CoproFirst/V.swift", 'let f = FileManager.default.temporaryDirectory.appending(path: "export.json")'): set(),
        ("CoproFirst/V.swift", "Link(t, destination: CheminDuSite.adresse(page: CheminDuSite.pageFAQ, sur: a))"): set(),
        ("CoproFirst/Session/Audience/PageVue.swift", 'installation.appending(path: String(chemin.dropFirst()))'): set(),
        ("CoproFirst/V.swift", ".background(palette.surface, in: .rect(cornerRadius: Mise.rayon, style: .continuous))"): {"surfaces"},
        ("CoproFirst/V.swift", ".background(palette.surface, in: .rect(cornerRadius: Mise.rayon - 4))"): {"surfaces"},
        ("CoproFirst/Commun/Composants/Surface.swift", ".background(palette.surface, in: .rect(cornerRadius: rayon))"): set(),
        ("CoproFirst/V.swift", ".background(palette.surface)"): set(),
        ("CoproFirstTV/V.swift", ".background(palette.surface, in: .rect(cornerRadius: MiseTV.rayon))"): set(),
        ("CoproFirst/V.swift", ".surface(contour: palette.border)"): set(),
        # La carte d'un contrat avant #601 : le chevron tourne, aucun `.depliage(`.
        ("CoproFirst/V.swift", "Image(systemName: \"chevron.down\")\n    .rotationEffect(.degrees(deplie ? 180 : 0))"): {"etats"},
        ("CoproFirst/V.swift", ".rotationEffect(.degrees(ouvert ? 90 : 0))\n}\n.depliage(ouvert: ouvert, deplier: d, replier: r)"): set(),
        ("CoproFirst/V.swift", ".rotationEffect(.degrees(a ? 180 : 0))\n.rotationEffect(.degrees(b ? 180 : 0))\n.depliage(ouvert: a, deplier: d, replier: r)"): {"etats"},
        ("CoproFirst/V.swift", ".rotationEffect(.degrees(45))"): set(),
        # La barre des onglets de Ma résidence avant #648.
        ("CoproFirst/V.swift", "safeAreaBar(edge: .top, spacing: 0, content: contenu)"): {"barres"},
        ("CoproFirst/V.swift", "content.safeAreaBar(edge: .top, spacing: 0) { barre() }"): {"barres"},
        ("CoproFirst/V.swift", ".barreSousLeTitre { BandeauHorsLigne() }"): set(),
        ("CoproFirst/V.swift", ".safeAreaInset(edge: .top, spacing: 0) { BandeauHorsLigne() }"): set(),
        # Le fond d'une feuille de saisie avant #883.
        ("CoproFirst/V.swift", "}\n    .scrollContentBackground(.hidden)\n    .background(palette.bg)"): {"fonds"},
        ("CoproFirst/V.swift", ".scrollContentBackground(.hidden)\n    // une raison\n    .background(palette.bg)"): {"fonds"},
        ("CoproFirst/V.swift", ".fondDeFormulaire()"): set(),
        # Le fond de la connexion avant #883, et ses autres écritures.
        ("CoproFirst/V.swift", "        .background(palette.bg)"): {"fonds"},
        ("CoproFirst/V.swift", "vide.frame(maxWidth: .infinity).background(palette.bg))"): {"fonds"},
        ("CoproFirst/V.swift", ".background(palette.bg, ignoresSafeAreaEdges: .all)"): {"fonds"},
        ("CoproFirst/V.swift", ".background { palette.bg.ignoresSafeArea() }"): {"fonds"},
        ("CoproFirst/V.swift", ".fondDePage()"): set(),
        ("CoproFirst/V.swift", ".background(palette.bg, in: .rect(cornerRadius: Mise.rayon))"): set(),
        ("CoproFirst/Commun/Composants/FondDePage.swift", "content.background { palette.bg.ignoresSafeArea() }"): set(),
        ("CoproFirstTV/V.swift", ".background(palette.bg)"): set(),
        # Les boutons d'une feuille que la barre emportait, avant #884.
        ("CoproFirst/V.swift", ".toolbar {\n    ToolbarItem(placement: .cancellationAction) { b }\n}"): {"barre-de-feuille"},
        ("CoproFirst/V.swift", "BoutonsFeuille(envoi: envoi, envoyer: envoyer)"): {"barre-de-feuille"},
        ("CoproFirst/V.swift", ".toolbar {\n    ToolbarItem(placement: .confirmationAction) { b }\n}\n.barreDeFeuille()"): set(),
        ("CoproFirst/V.swift", "FeuilleDeSaisie(titre: t, erreur: e) { c } barre: {\n    BoutonsFeuille(envoi: e, envoyer: f)\n}"): set(),
        ("CoproFirst/V.swift", "ToolbarItem(placement: .topBarTrailing) { b }"): set(),
        # La rubrique de la Communauté, rouge au premier passage (#888).
        ("CoproFirst/V.swift", ".repereDePastille(o)\n    .accessibilityAddTraits(t)"): {"repere"},
        ("CoproFirst/V.swift", ".accessibilityIdentifier(i)\n    .repereDePastille(o)"): set(),
        ("CoproFirst/V.swift", ".repereDePastille(a)\n    .repereDePastille(b)\n    .accessibilityIdentifier(i)"): {"repere"},
        ("CoproFirst/V.swift", ".repereDePastille(a).repereDePastille(b).accessibilityIdentifier(i)"): {"repere"},
        # L'avis rangé dans l'année du jour, rouge au 01/01/2027 (#941).
        ("CoproFirst/P/ServiceSimule+AvisPrestataire.swift", "let courante = annee ?? FormatsDuSite.annee(.now)"): {"annees"},
        ("CoproFirst/P/ServiceP+Simule.swift", "let a = calendrier.component(.year, from: maintenant)"): {"annees"},
        ("CoproFirst/P/FixturesP.swift", "let memes = calendrier.isDate(a, equalTo: b, toGranularity: .year)"): {"annees"},
        ("CoproFirst/P/ServiceSimule+AvisPrestataire.swift", "let courante = try annee ?? FixturesNotations.exerciceCourant()"): set(),
        ("CoproFirst/P/ServiceSimule+AvisPrestataire.swift", "guard let (lu, annee) = simules.retirer(avis, de: p) else {"): set(),
        ("CoproFirst/P/RecapitulatifAvis.swift", "let a = FormatsDuSite.annee(d)"): set(),
        # La tournée jugée au jour du poste, qui dérivait un an après la date de la fiche (#942).
        ("CoproFirst/M/ServiceM+Simule.swift", "aVerifier = (vuLe ?? creeLe) < Date.now.addingTimeInterval(-an)"): {"jours"},
        ("CoproFirst/B/FixturesB.swift", "let attend = garde && sortie > FormatsDuSite.jourISO(.now)"): {"jours"},
        ("CoproFirst/B/FixturesB.swift", "guard (ouverture...FormatsDuSite.jourISO(.now)).contains(jour) else {"): {"jours"},
        ("CoproFirst/M/ServiceM+Simule.swift", "aVerifier = (vuLe ?? creeLe) < instant.addingTimeInterval(-an)"): set(),
        ("CoproFirst/M/ServiceM+Simule.swift", "init(horloge: @escaping @Sendable () -> Date = { .now }) {"): set(),
        ("CoproFirst/M/ServiceM+Simule.swift", "note: saisie.notePropre, creeLe: .now)"): set(),
        ("CoproFirst/M/ReglesM.swift", "let enRetard = retour < FormatsDuSite.jourISO(.now)"): set(),
        ("CoproFirst/V.swift", "    // Text(n, format: .number) en commentaire"): set(),
        ("CoproFirst/M/Genere/T.swift", "Text(n, format: .number)"): set(),
    }
    ok = all(set(lignes_fautives(chemin, texte)) == attendu for (chemin, texte), attendu in cas.items())
    with tempfile.TemporaryDirectory() as d:
        racine = pathlib.Path(d)
        (racine / "CoproFirst").mkdir()
        (racine / "CoproFirst" / "V.swift").write_text("Text(n, format: .number)\n", encoding="utf-8")
        # Une exception déclarée dont le fichier n'a plus la ligne : refusée (à baisser).
        _, refus = juger(racine)
        ok = ok and any("V.swift" in r for r in refus) and any("la baisser" in r for r in refus)
    return ok


def main() -> int:
    if sys.argv[1:] == ["--autotest"]:
        if autotest():
            print("✅ autotest des écritures des vues")
            return 0
        print("❌ autotest des écritures des vues en échec")
        return 1
    lus, refus = juger(RACINE)
    if lus < PLANCHER:
        print(f"❓ {lus} fichiers Swift lus (moins de {PLANCHER}) : écritures des vues INCONNUES")
        return 2
    for ligne in refus:
        print(ligne)
    if refus:
        return 1
    print(f"✅ formats, fuseau, mesures, lectures, contacts, chemins, adresses, surfaces, feuilles, barres, fonds, barres de feuille, repères de pastille, dépliages et leurs états par leur point commun, aucune année calculée ni jour du poste comparé par le faux serveur ({lus} fichiers, {len(EXCEPTIONS)} exceptions)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
