<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v4.44.0 (commit 94624c6741391b661a945b75d62660a85d4fce84), pièce jointe `openapi.json` de la release |
| Commit | `94624c6741391b661a945b75d62660a85d4fce84` (`v4.44.0`) |
| Version du contrat | `4.19.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, son type]`, chaîne ou entier — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | `/auth/app/session` et `CodeAEchanger`, de v4.45.0 (contrat 4.20.0) — porte `VersionContrat.connexionApp`<br>`/bailleur/baux/{bail_id}/annuler-sortie`, `/bailleur/arrivants/{bail_id}/annuler-sortie` et aucun schéma, de v4.47.0 (contrat 4.23.0) — porte `VersionContrat.annulerSortie`<br>`/auth/mon-arrivee`, `/admin/utilisateurs/{utilisateur_id}/arrivee`, `/admin/utilisateurs/{utilisateur_id}/arrivee/traiter`, `/admin/utilisateurs/{utilisateur_id}/societe/confirmer` et `ArriveeLue`, `ArriveeSaisie`, `BienLu`, `BienSaisi`, `NatureBien`, `ArriveeCompletee`, `ArriveeDuConseil`, `BienATraiter`, `LigneDeSociete`, `LotSuggere`, `BienTraite`, `SocieteConfirmee`, de v4.52.0 (contrat 4.28.0) — porte `VersionContrat.arriveeDeclaree`<br>l'entrée « Départs » de l'Espace CS, qui ouvre le site, sur une route du plancher, de v4.56.0 (contrat 4.30.0) — porte `VersionContrat.departsDuConseil`<br>`/admin/utilisateurs/{utilisateur_id}/lots-du-nom`, `/admin/utilisateurs/{utilisateur_id}/lots-du-nom/confirmer` et `LigneProposee`, `LotsDuNom`, `PorteurDuNom`, `LotsDuNomConfirmes`, de v4.61.0 (contrat 4.33.0) — porte `VersionContrat.lotsDuNom`<br>`/auth/question-mesure/fermer` et aucun schéma, de v4.63.0 (contrat 4.37.0) — porte `VersionContrat.questionMesure`<br>`AccesAdminOut` sans `personne_exterieure`, `peut_confier`, `locataire_nom`, lus un à un (#727)<br>`AccesPorteur` sans `personne_exterieure`, `peut_confier`, `note_occupant`, `modifie_le`, lus un à un (#727)<br>`BailArrivantOut` sans `locataire_cle`, `acces_par_le_conseil`, `bienvenue_publiee`, `date_entree_connue`, `arrivee_ancienne`, lus un à un (#727)<br>`BailOut` sans `locataire_cle`, `date_entree_connue`, lus un à un (#727)<br>`NotificationRead` sans `etiquettes`, lus un à un (#727)<br>`TicketRead` sans `nombre_suites`, `a_la_main`, `prestataires_en_main`, lus un à un (#727) |
