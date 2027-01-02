# SPDX-FileCopyrightText: 2026 Philippe TRESSARD
# SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
"""Ce que le catalogue (`catalogue.py`) admet hors de sa règle, chaque ligne avec sa raison : une
exception au glossaire, une forme retirée, une clé que nomme le serveur. `catalogue.py verifier`
refuse celle qui ne sert plus. Sorties de `catalogue.py`, qui touchait 500 lignes (#943)."""

from __future__ import annotations

#: Les clés où un terme du glossaire n'est PAS employé dans son sens : (clé, code du terme) →
#: raison. La traduction n'y doit pas la traduction servie du terme ; une exception dont la clé
#: a disparu, ou qui n'emploie plus le terme, est une faute — elle masquerait un retour.
#: La source des exceptions reprises du site : même clé, même raison.
SITE_HORS_NOTION = ("GLOSSAIRE_HORS_NOTION du site (front/scripts/catalogue-hors-notion.mjs "
                    "de v3.149.0, 12/12/2026)")

HORS_GLOSSAIRE: dict[tuple[str, str], str] = {
    ("Gestion des accès délégués pour les proches aidants : un proche peut consulter à votre place ce qui vous "
     "est adressé, sans pouvoir agir en votre nom ni que cela constitue une procuration d'assemblée générale.",
     "pouvoir"):
        "le verbe « pouvoir », pas un pouvoir d'AG — la même clé, la même raison que GLOSSAIRE_HORS_NOTION du "
        "site (front/scripts/check-catalogue.mjs de v3.144.0, 11/12/2026)",
    #  Les notions de coprofirst#3358 et #3362, au glossaire 1.2.0 (#558, #559) : la clé et la raison
    #  de GLOSSAIRE_HORS_NOTION du site, `SITE_HORS_NOTION`.
    ("(sans objet)",
     "sans_objet"):
        f"l’objet vide d’un courriel (« no subject ») — {SITE_HORS_NOTION}",
    ("La référence gravée sur l’objet, telle qu’elle s’y lit.",
     "objet_remis"):
        "un accès (badge, télécommande) de l’inventaire, pas un objet remis au locataire — GLOSSAIRE_HORS_NOTION du "
        "site (front/scripts/catalogue-hors-notion.mjs de v4.92.3, #943)",
    ("Achetez, vendez ou donnez des objets entre résidents.",
     "objet_remis"):
        f"l’objet d’une annonce (« item »), pas un objet remis — {SITE_HORS_NOTION}",
    ("L'objet",
     "objet_remis"):
        f"l’objet d’une annonce (« item »), pas un objet remis — {SITE_HORS_NOTION}",
    ("Décrivez l'objet, son état, conditions de remise…",
     "objet_remis"):
        f"l’objet d’une annonce (« item »), pas un objet remis — {SITE_HORS_NOTION}",
    ("Les %@ derniers messages reçus à l'adresse des dossiers, du plus récent au plus ancien. Un "
     "message refusé n'est pas perdu : corrigez ce que le motif indique (le plus souvent le numéro"
     " de dossier dans l'objet), puis transférez-le de nouveau.",
     "objet_remis"):
        f"l’objet d’un courriel (« subject »), pas un objet remis ; le site écrit `{{limite}}` et poursuit la "
        f"phrase dans sa clé — {SITE_HORS_NOTION}",
    ("Signaler perdu",
     "signaler"):
        f"un accès déclaré perdu (« report lost »), pas la modération — {SITE_HORS_NOTION}",
    ("Signaler cet accès comme perdu ?",
     "signaler"):
        f"un accès déclaré perdu (« report lost »), pas la modération — {SITE_HORS_NOTION}",
    ("Signalement enregistré",
     "signalement"):
        f"un accès déclaré perdu (« report lost »), pas la modération — {SITE_HORS_NOTION}",
    ("Vos badges Vigik : ceux que vous détenez (tableau ci-dessous), vos demandes (bouton « + "
     "Nouvel accès », en haut à droite, pour obtenir un badge supplémentaire) et vos déclarations "
     "(bouton « + Déclarer un accès », pour signaler un badge que vous détenez déjà). <a "
     "href=\"/faq#badge-prix\" style=\"font-size:.85rem\">Quel prix pour un badge ou une télécommande "
     "?</a>",
     "signaler"):
        f"déclarer un accès détenu, pas la modération — {SITE_HORS_NOTION}",
    ("Vos télécommandes de parking : celles que vous détenez (tableau ci-dessous), vos demandes "
     "(bouton « + Nouvel accès », en haut à droite, pour obtenir une télécommande supplémentaire) "
     "et vos déclarations (bouton « + Déclarer un accès », pour signaler une télécommande que vous"
     " détenez déjà). <a href=\"/faq#badge-prix\" style=\"font-size:.85rem\">Quel prix pour un badge "
     "ou une télécommande ?</a>",
     "signaler"):
        f"déclarer un accès détenu, pas la modération — {SITE_HORS_NOTION}",
}

#: Les clés dont la traduction emploie une forme RETIRÉE du glossaire hors de sa notion (« report »
#: d'un rapport qui n'est pas une enquête…) : clé → raison. Vide : aucune n'est admise (#552).
RETIREES_HORS_NOTION: dict[str, str] = {}

#: Les clés que le SERVEUR nomme, qu'aucun code de l'app n'emploie : clé → raison. iOS les cherche au
#: catalogue de l'app embarquée (la `loc-key` d'une bannière APNs) ; `extraire` les garde, `perimees`
#: ne les compte pas mortes. Une déclaration absente du catalogue est refusée.
CLES_DU_SERVEUR: dict[str, str] = {
    "Vous avez une nouvelle notification.":
        "`loc-key` de `aps.alert` (coprofirst#3320, v3.150.0, #584) : iOS traduit la bannière par elle ; "
        "sans elle, il affiche la clé, le français",
}
