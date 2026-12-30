<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Provenance de `openapi.json`

GÉNÉRÉ par scripts/generer.py — NE PAS MODIFIER À LA MAIN.

| | |
|---|---|
| Source | philippe-tressard/coprofirst v4.70.0 (commit 7819bb487e89d4947570fe8c4234dc23a1d8511a), pièce jointe `openapi.json` de la release |
| Commit | `7819bb487e89d4947570fe8c4234dc23a1d8511a` (`v4.70.0`) |
| Version du contrat | `4.41.0` (`info.version` du contrat publié, servie par chaque installation en `version_contrat` de `GET /config`) |
| Préfixe servi | `/api` : les chemins du schéma s'entendent sous `https://<hôte>/api` |
| Normalisation | `anyOf: [X, null]` réécrit en `type: [X, "null"]` (`$ref` : nullabilité retirée) — le générateur supprimait ces champs ; paramètres `in: cookie` retirés — iOS envoie les cookies de session seul ; toute énumération d'un schéma servi OUVERTE en `anyOf: [enum, son type]`, chaîne ou entier — une valeur neuve d'une installation plus récente se lit au lieu de faire tomber la réponse (#444) |
| Au-dessus du plancher | `/admin/seconds-locataires`, `/admin/seconds-locataires/meme-foyer`, `/admin/seconds-locataires/depart`, `/admin/locataires-successifs` et `LocataireLu`, `SecondLocataireLu`, `DeuxLocataires`, `DepartDeLocataire`, `LocataireSuccessif`, `LocatairesDuLot`, de v4.71.0 (contrat 4.42.0) — porte `VersionContrat.secondsLocataires`<br>l'accueil d'un arrivant partagé sur le groupe, sur une route du plancher, de v4.75.0 (contrat 4.44.0) — porte `VersionContrat.accueilAuGroupe`<br>le retrait de sa photo de profil, sur `DELETE /uploads/avatar`, de v4.76.0 (contrat 4.45.0) — porte `VersionContrat.retraitPhoto`<br>`/materiel`, `/materiel/archives`, `/materiel/etiquettes.pdf`, `/materiel/{objet_id}`, `/materiel/{objet_id}/historique`, `/materiel/{objet_id}/photos`, `/materiel/{objet_id}/archivage`, `/materiel/{objet_id}/prendre`, `/materiel/{objet_id}/confier`, `/materiel/{objet_id}/vu`, `/materiel/{objet_id}/perdre`, `/materiel/{objet_id}/retrouver`, `/materiel/prets/{detention_id}`, `/materiel/prets/{detention_id}/rendre` et `DetentionRead`, `ObjetCree`, `ObjetRead`, `ObjetModifie`, `RetoucheObjet`, `Sortie`, `Remise`, `Perte`, `RetourPrevu`, de v4.79.0 (contrat 4.47.0) — porte `VersionContrat.materielEtCles`<br>`AccesAdminOut` sans `personne_exterieure`, `peut_confier`, `locataire_nom`, lus un à un (#727)<br>`AccesPorteur` sans `personne_exterieure`, `peut_confier`, `note_occupant`, `modifie_le`, lus un à un (#727)<br>`BailArrivantOut` sans `locataire_cle`, `acces_par_le_conseil`, `bienvenue_publiee`, `date_entree_connue`, `arrivee_ancienne`, lus un à un (#727)<br>`BailOut` sans `locataire_cle`, `date_entree_connue`, lus un à un (#727)<br>`EtatReglement` sans `avertissement_question`, lus un à un (#727)<br>`NotificationRead` sans `etiquettes`, lus un à un (#727)<br>`StatutServi` sans `a_proposer`, lus un à un (#727)<br>`TicketRead` sans `nombre_suites`, `a_la_main`, `prestataires_en_main`, `stand_by_reprise`, `a_confirmer_le`, lus un à un (#727)<br>`UserRead` sans `regle_autres_batiments_mail`, `telemetrie_a_demander`, `telemetrie_question_a_poser`, `telemetrie_muette`, `telemetrie_question_reposee`, lus un à un (#727) |
| Écartées, dépréciées et jamais appelées | `/ecrans`, `/ecrans/{ecran_id}`, `/ecrans/moi/affiches`, `/ecrans/moi/affiches/{affiche_id}/images/{rang}`, `/acces/admin/{type_cle}/export.csv` |
