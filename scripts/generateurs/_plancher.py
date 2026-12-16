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

VERSION = "v3.149.3"
RAISON = (
    "contrat 3.5.0 : la plus ancienne version que servent demo.coprofirst.fr (v3.149.3, contrat 3.5.0) et "
    "5hostachy.fr (v3.150.4, contrat 3.6.0), mesurée par la concordance quotidienne (#83, #541 ; "
    "`version_logicielle` de GET /config, constaté le 13/12/2026). Elle porte le glossaire 1.2.0, les tables "
    "1.21.0 et la constante `cheminsDuManuel` (coprofirst#3355, #3367, #3368, #3375), et sert le manuel en "
    "anglais (contrat 3.5.0, #554) : suivi du serveur v3.149.0 (#569)"
)

#: Les PIÈCES JOINTES lues au-dessus du plancher : pièce → (version publiée, raison). Seulement
#: une donnée de BUILD, que l'app n'embarque ni ne décode — le glossaire juge le catalogue, rien
#: de plus — jamais une route ni un schéma (ceux-là ont leur porte de version, #286). La pièce
#: se lit à sa version quand elle dépasse celle qu'on génère ; une version au plancher ou
#: au-dessous ne sert plus, et la génération s'arrête (`_commun.Contexte.piece`) : la retirer.
PIECES_AU_DESSUS: dict[str, tuple[str, str]] = {
    # glossaire.json (v3.149.0, 1.2.0) : au plancher depuis v3.149.3 (#569), retiré.
}

#: Les TABLES publiées (`tables-clients.json`) lues au-dessus du plancher : table → (version
#: publiée, raison). La table entière se lit à cette version — les autres restent au plancher —,
#: à une condition que la génération vérifie : elle n'y fait qu'AJOUTER (chaque clé de la table
#: au plancher y garde sa valeur). Même retrait que les pièces : au plancher, la génération s'arrête.
TABLES_AU_DESSUS: dict[str, tuple[str, str]] = {
    # commentaireAvis (v3.145.0) et catalogueAnglais (v3.149.0) : au plancher depuis v3.149.3 (#569),
    # retirées.
}

#: Les TABLES DE BUILD lues au-dessus du plancher : comme `TABLES_AU_DESSUS`, mais l'app n'en embarque
#: rien — un juge de build les lit, comme une pièce de `PIECES_AU_DESSUS`. Aucun serveur ne lit ce
#: qu'elles disent : une valeur qui change (une traduction relue) se prend, sans la condition d'ajout.
#: Même retrait au plancher. Une table qu'un générateur ÉCRIT dans `CoproFirst/` n'a pas sa place ici :
#: l'app l'embarquerait, et la condition d'ajout sauterait sans juge.
TABLES_DE_BUILD_AU_DESSUS: dict[str, tuple[str, str]] = {
    "catalogueAnglais": (
        "v3.152.1",
        "tables 1.28.0 : « Titre » → Title et la notion minoritaire d'un mot à sa clé à contexte "
        "(coprofirst#3382, #3333, #584, #585) ; des phrases entières à variable à la place des morceaux "
        "(coprofirst#3422, #624) ; l'anglais du site, auquel scripts/traductions_site.py confronte le "
        "catalogue de l'app",
    ),
}
