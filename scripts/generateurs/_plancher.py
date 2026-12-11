# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Le PLANCHER : la version de coprofirst sur laquelle l'app se génère — et le seul
endroit où elle s'écrit (`scripts/generer.py` et `scripts/concordance.py` la lisent).

L'app parle à des installations de versions différentes (vagues Urgence, Standard,
Fixe). Elle se génère donc sur la plus ANCIENNE version servie par une installation
connue : un contrat plus récent rendrait obligatoires des champs qu'une installation
plus ancienne n'envoie pas, et ses réponses ne se décoderaient plus. Ce n'est pas un
retard, c'est un choix.

Monter le plancher est une DÉCISION, prise quand toutes les installations connues ont
dépassé la nouvelle version : le ticket « à monter » de la concordance quotidienne dit
ce qu'elle exigera (champs nouvellement requis, fichiers qui changent). On change alors
`VERSION` et `RAISON`, puis `python3 scripts/generer.py`, dans la même PR.

Le plancher ne se croit pas sur parole : la concordance quotidienne MESURE le contrat
que sert chaque installation de `INSTALLATIONS` (`version_contrat` de GET /config, #83).
Une installation SOUS le plancher est un écart (l'app ne s'y ouvrirait plus) ; toutes
AU-DESSUS, le ticket « a-monter » dit jusqu'où le plancher peut monter.
"""

# Les installations connues dont la concordance mesure le contrat servi : des adresses
# publiques, nommées ici et nulle part ailleurs. Ce n'est pas un annuaire — l'app n'en a
# aucun, et n'en lit aucun (spec multi-coproprietes §4.1 bis de coprofirst).
INSTALLATIONS = ("demo.coprofirst.fr", "5hostachy.fr")

VERSION = "v3.135.0"
RAISON = (
    "contrat 3.1.0 : la plus ancienne version que servent demo.coprofirst.fr (v3.135.0) et 5hostachy.fr "
    "(v3.138.0, contrat 3.2.0), mesurée par la concordance quotidienne (#83, #541 ; `version_logicielle` "
    "de GET /config, constaté le 10/12/2026). Le contrat 3.1.0 ajoute la langue de chacun et le "
    "glossaire de la copropriété (coprofirst#3296) : `GET /langue`, `GET /glossaire`, `langue` de "
    "`MeUpdate` et de `UserRead`, tous facultatifs. Montée demandée par l'app en anglais (#540)"
)

#: Les PIÈCES JOINTES lues au-dessus du plancher : pièce → (version publiée, raison). Seulement
#: une donnée de BUILD, que l'app n'embarque ni ne décode — le glossaire juge le catalogue, rien
#: de plus — jamais une route ni un schéma (ceux-là ont leur porte de version, #286). La pièce
#: se lit à sa version quand elle dépasse celle qu'on génère ; une version au plancher ou
#: au-dessous ne sert plus, et la génération s'arrête (`_commun.Contexte.piece`) : la retirer.
PIECES_AU_DESSUS: dict[str, tuple[str, str]] = {
    "glossaire.json": (
        "v3.144.0",
        "glossaire 1.1.0 (coprofirst#3344) : relecture terminologique du 11/12/2026, formes courtes "
        "(`court`) et traductions retirées (`retirees`) que le catalogue doit refuser (#552) ; "
        "demo.coprofirst.fr sert encore v3.135.0, le plancher n'a pas à monter pour un juge de build",
    ),
}
