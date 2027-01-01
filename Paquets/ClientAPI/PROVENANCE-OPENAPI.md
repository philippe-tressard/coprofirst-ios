<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v4.82.4 (commit 272592d2724c1f37bb50fbfcb8b7cffdd488d48a), pièce jointe `openapi.json` de la release |
| Commit | `272592d2724c1f37bb50fbfcb8b7cffdd488d48a` (`v4.82.4`) |
| Version du contrat | `4.49.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, son type]`, chaîne ou entier — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | le périmètre du rangement d'un objet, sur une route du plancher, de v4.91.0 (contrat 4.56.0) — porte `VersionContrat.rangementParPerimetre`<br>`AccesAdminOut` sans `personne_exterieure`, `peut_confier`, `locataire_nom`, lus un à un (#727)<br>`AccesPorteur` sans `personne_exterieure`, `peut_confier`, `note_occupant`, `modifie_le`, lus un à un (#727)<br>`BailArrivantOut` sans `locataire_cle`, `acces_par_le_conseil`, `bienvenue_publiee`, `date_entree_connue`, `arrivee_ancienne`, lus un à un (#727)<br>`BailOut` sans `locataire_cle`, `date_entree_connue`, lus un à un (#727)<br>`EtatReglement` sans `avertissement_question`, lus un à un (#727)<br>`NotificationRead` sans `etiquettes`, lus un à un (#727)<br>`StatutServi` sans `a_proposer`, lus un à un (#727)<br>`TicketRead` sans `nombre_suites`, `a_la_main`, `prestataires_en_main`, `stand_by_reprise`, `a_confirmer_le`, lus un à un (#727)<br>`UserRead` sans `regle_autres_batiments_mail`, `telemetrie_a_demander`, `telemetrie_question_a_poser`, `telemetrie_muette`, `telemetrie_question_reposee`, lus un à un (#727) |
| Écartées, dépréciées et jamais appelées | `/ecrans`, `/ecrans/{ecran_id}`, `/ecrans/moi/affiches`, `/ecrans/moi/affiches/{affiche_id}/images/{rang}`, `/acces/admin/{type_cle}/export.csv` |
