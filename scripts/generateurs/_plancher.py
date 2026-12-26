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

VERSION = "v4.5.0"
RAISON = (
    "contrat 3.16.0 : demo.coprofirst.fr (v4.3.3) sert le contrat 3.16.0 et 5hostachy.fr (v4.6.0) le "
    "3.17.0, mesuré le 20/12/2026 (`version_contrat` de GET /config, #83) ; aucune installation connue "
    "sous 3.16.0. v4.5.0 est la release la plus récente à ce contrat (concordance --montee, #716). "
    "Il porte `modifie_par_nom`, un champ facultatif : rien de retiré, rien de devenu requis"
)

#: Les PIÈCES JOINTES lues au-dessus du plancher : pièce → (version publiée, raison). Seulement
#: une donnée de BUILD, que l'app n'embarque ni ne décode — le glossaire juge le catalogue, rien
#: de plus — jamais une route ni un schéma (ceux-là ont leur porte de version, #286). La pièce
#: se lit à sa version quand elle dépasse celle qu'on génère ; une version au plancher ou
#: au-dessous ne sert plus, et la génération s'arrête (`_commun.Contexte.piece`) : la retirer.
PIECES_AU_DESSUS: dict[str, tuple[str, str]] = {
    # glossaire.json (v3.149.0, 1.2.0) : au plancher depuis v3.149.3 (#569), retiré.
    "glossaire.json": ("v4.7.0", "glossaire 1.5.0 : « personne extérieure » / « outside person », le terme "
                       "du badge confié hors de tout compte (coprofirst#3777, #720), juge du catalogue"),
}

#: Les TABLES publiées (`tables-clients.json`) lues au-dessus du plancher : table → (version
#: publiée, raison). La table entière se lit à cette version — les autres restent au plancher —,
#: à une condition que la génération vérifie : elle n'y fait qu'AJOUTER (chaque clé de la table
#: au plancher y garde sa valeur ; une table liste garde chaque élément à `id`, dans son ordre, et
#: n'ajoute qu'aux listes à `id` qu'il porte — `_commun._ne_fait_qu_ajouter`). Même retrait que les
#: pièces : au plancher, la génération s'arrête.
TABLES_AU_DESSUS: dict[str, tuple[str, str]] = {
    # commentaireAvis (v3.145.0) et catalogueAnglais (v3.149.0) : au plancher depuis v3.149.3 (#569),
    # retirées.
    "pages": ("v4.38.0", "l'onglet « Ma fiche » de Mes lots & accès (coprofirst#4026, #792) ; « Baux » de l'Espace CS "
              "(coprofirst#3918, #3919, #744), "
              "où passe la gestion des baux de la résidence ; « Fiches » (porté, #746) et « Plan des lots » "
              "(« Bientôt ») y arrivent avec lui (tables 1.37.0 à 1.46.0)"),
    "teintesPlan": ("v4.40.0", "la couleur des zones du plan des lots (coprofirst#4048, #747)"),
    "signesPlan": ("v4.40.0", "le pictogramme des signes du plan des lots (coprofirst#4048, #747)"),
    "typesLien": ("v4.29.0", "tables 1.57.0 : les libellés du filtre « Lien » des fiches (coprofirst#3951, #771)"),
}

#: Ce qu'une table de `TABLES_AU_DESSUS` garde à la valeur du PLANCHER : table → (id de l'élément, clé). Un texte
#: que la version haute réécrit sans qu'aucun ajout l'exige ; la table reste ainsi « rien que des ajouts ». Une
#: garde que la version haute ne change pas arrête la génération.
GARDES_AU_PLANCHER: dict[str, tuple[tuple[str, str], ...]] = {
    # v4.38.0 finit le descriptif de la PAGE « mon-lot » par « et votre fiche » : aucun générateur ne l'embarque.
    "pages": (("mon-lot", "descriptif"),),
}

#: Les TABLES DE BUILD lues au-dessus du plancher : comme `TABLES_AU_DESSUS`, mais l'app n'en embarque
#: rien — un juge de build les lit, comme une pièce de `PIECES_AU_DESSUS`. Aucun serveur ne lit ce
#: qu'elles disent : une valeur qui change (une traduction relue) se prend, sans la condition d'ajout.
#: Même retrait au plancher. Une table qu'un générateur ÉCRIT dans `CoproFirst/` n'a pas sa place ici :
#: l'app l'embarquerait, et la condition d'ajout sauterait sans juge.
TABLES_DE_BUILD_AU_DESSUS: dict[str, tuple[str, str]] = {
    # catalogueAnglais (v3.152.1, tables 1.28.0) : au plancher depuis v3.153.2 (#638), retirée.
    # catalogueAnglais (v3.157.0, tables 1.34.0, Badges & TC) : au plancher depuis v3.158.1 (#686), retirée.
    "catalogueAnglais": ("v4.43.0", "l'anglais du retour d'un lot (coprofirst#4055, #820), de « Ma fiche » "
                         "(coprofirst#4026, #792), de l'encart de reclassement d'un dossier Bug "
                         "(coprofirst#3733, #717), de la personne extérieure d'un badge (coprofirst#3777, "
                         "#720), du locataire arrivant du conseil (coprofirst#3778, #723), des fiches du "
                         "conseil (coprofirst#3780, #746), du message de bienvenue d'un locataire "
                         "(coprofirst#3935, #760), des badges sous chaque bail (coprofirst#3955, "
                         "#3956, #756) et du nom courant d'un lot (coprofirst#3959, #761), que "
                         "traductions_site.py confronte au catalogue de l'app"),
}
