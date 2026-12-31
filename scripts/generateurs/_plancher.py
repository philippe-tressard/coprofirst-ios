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

VERSION = "v4.70.0"
RAISON = (
    "contrat 4.41.0 : demo.coprofirst.fr sert le 4.41.0 et 5hostachy.fr le 4.42.0, mesuré le 29/12/2026 "
    "(`version_contrat` de GET /config, #83). v4.70.0 est la release la plus récente à ce contrat, et la première "
    "dont le filtre Suivi range « À confirmer » à part (coprofirst#4320, #727)"
)

#: Les routes DÉPRÉCIÉES que l'app n'appelle pas : le client généré ne les compile pas (#727). coprofirst lit ce
#: tuple à l'étiquette de la version publiée et les ôte de ce qu'elle lui promet (coprofirst#3271) : un tuple
#: LITTÉRAL de chemins, toutes méthodes confondues, rien d'autre. La génération refuse un chemin absent du
#: plancher, qui n'est pas entièrement déprécié, ou que l'app appelle encore (`_ecartees.py`).
ECARTEES = (
    # L'écran de hall, coupé depuis le contrat 3.0.0 (coprofirst#3183). `/ecrans/appairage` et
    # `/ecrans/appairage/jeton` restent : l'Apple TV les appelle.
    "/ecrans",
    "/ecrans/{ecran_id}",
    "/ecrans/moi/affiches",
    "/ecrans/moi/affiches/{affiche_id}/images/{rang}",
    # L'export des accès en CSV, déprécié : l'app ne l'offre pas.
    "/acces/admin/{type_cle}/export.csv",
)

#: Les PIÈCES JOINTES lues au-dessus du plancher : pièce → (version publiée, raison). Seulement
#: une donnée de BUILD, que l'app n'embarque ni ne décode — le glossaire juge le catalogue, rien
#: de plus — jamais une route ni un schéma (ceux-là ont leur porte de version, #286). La pièce
#: se lit à sa version quand elle dépasse celle qu'on génère ; une version au plancher ou
#: au-dessous ne sert plus, et la génération s'arrête (`_commun.Contexte.piece`) : la retirer.
PIECES_AU_DESSUS: dict[str, tuple[str, str]] = {
}

#: Les TABLES publiées (`tables-clients.json`) lues au-dessus du plancher : table → (version
#: publiée, raison). La table entière se lit à cette version — les autres restent au plancher —,
#: à une condition que la génération vérifie : elle n'y fait qu'AJOUTER (chaque clé de la table
#: au plancher y garde sa valeur ; une table liste garde chaque élément à `id`, dans son ordre, et
#: n'ajoute qu'aux listes à `id` qu'il porte — `_commun._ne_fait_qu_ajouter` ; `value` vaut `id`). Même retrait que les
#: pièces : au plancher, la génération s'arrête.
TABLES_AU_DESSUS: dict[str, tuple[str, str]] = {
    "pages": ("v4.79.0", "l'onglet « Matériel & clés » de l'Espace CS (coprofirst#4362, #910), que seule ouvre une "
              "installation qui le sert (`VersionContrat.materielEtCles`)"),
}

#: Les listes de CODES qu'une table de `TABLES_AU_DESSUS` peut allonger : table → clés. Un code de plus n'y ouvre
#: rien : l'app ne le croise qu'avec ce que l'installation sert. Hors d'ici, une liste de codes ne change pas (les
#: rôles d'une page, par exemple, ouvriraient un accès). Les codes du plancher y restent, dans leur ordre.
LISTES_ALLONGEES: dict[str, tuple[str, ...]] = {
}

#: Ce qu'une table de `TABLES_AU_DESSUS` garde à la valeur du PLANCHER : table → (id de l'élément, clé). Un texte
#: que la version haute réécrit sans qu'aucun ajout l'exige ; la table reste ainsi « rien que des ajouts ». Une
#: garde que la version haute ne change pas arrête la génération.
GARDES_AU_PLANCHER: dict[str, tuple[tuple[str, str], ...]] = {
}

#: Les TABLES DE BUILD lues au-dessus du plancher : comme `TABLES_AU_DESSUS`, mais l'app n'en embarque
#: rien — un juge de build les lit, comme une pièce de `PIECES_AU_DESSUS`. Aucun serveur ne lit ce
#: qu'elles disent : une valeur qui change (une traduction relue) se prend, sans la condition d'ajout.
#: Même retrait au plancher. Une table qu'un générateur ÉCRIT dans `CoproFirst/` n'a pas sa place ici :
#: l'app l'embarquerait, et la condition d'ajout sauterait sans juge.
TABLES_DE_BUILD_AU_DESSUS: dict[str, tuple[str, str]] = {
    "catalogueAnglais": (
        "v4.82.2", "l'anglais du site pour la liste des baux, sa recherche et le bailleur (#906), et pour "
        "« Matériel & clés », la clé « Note|fiche » comprise (coprofirst#4362, #4379, #910)"),
}
