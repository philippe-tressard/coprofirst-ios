<!--
SPDX-FileCopyrightText: 2026 Philippe TRESSARD
SPDX-License-Identifier: AGPL-3.0-or-later WITH LicenseRef-CoproFirst-AppStore
-->

# Écrans livrés : le détail

Une page du [README](../README.md), « Écrans livrés ».

**Signaler et masquer** (coprofirst v3.118.0, contrat 2.9.0, #286) : un dossier se
signale au conseil syndical (🚩 du bandeau, à qui le lit sans le corriger), comme une
suite écrite par un autre (« ⋯ » de son entrée) et la réponse de l'assistant au
Règlement (sous la mention de l'IA). « Masquer ce que publie… », sur une annonce, une
réponse, un commentaire ou une suite d'un autre résident nommé, cache tout ce qu'il
publie, pour soi seul, après confirmation ; Profil › Personnes masquées le défait.
Ces routes sont au plancher depuis v3.121.2 (#313) : toute résidence qui s'ouvre les
sert, aucune porte ne les garde plus.
**Partager un dossier et l'ajouter à son agenda** (coprofirst v3.128.0, contrat 2.15.0,
#435) : l'icône « Partager » du bandeau remplace 🔗, comme sur le site — « Copier le lien »,
« Partager… » (la feuille de partage d'iOS) et, pour un dossier daté à venir, « Ajouter à
Calendrier », qui ouvre la feuille « Nouvel évènement » d'iOS préremplie du rendez-vous que
la résidence compose (titre, dates, lieu, description, lien) : la personne choisit son
calendrier et ajoute, sans autorisation à donner — l'app ne lit aucun calendrier. « Autre
agenda… » ouvre Google Agenda, Outlook.com, Outlook — Microsoft 365 ou Yahoo Agenda. Le Manuel utilisateur, servi par la résidence, le décrit.
**Reclasser un dossier Bug** (coprofirst v4.6.0, contrat 3.17.0, #717, coprofirst#3733) :
quand l'éditeur juge qu'un dossier Bug concerne la copropriété et non le site, son auteur lit,
sous la carte de la fiche, l'encart du site — la catégorie proposée et qui lira le dossier
reclassé, en gras — puis choisit « Reclasser en « … » » ou « Garder privé », chacun confirmé.
Reclassé, le dossier se lit comme les autres de sa catégorie, avec tout son fil ; gardé privé,
il se clôt. La fiche se relit et l'encart s'en va.
**Confier un badge à une personne extérieure** (coprofirst v4.7.0, contrat 3.18.0, #720,
coprofirst#3777) : dans Mes lots & accès, le copropriétaire du lot confie un badge ou une
télécommande à qui n'a pas de compte (infirmière, proche, artisan) — « Confier », sa fonction et
son nom, un téléphone et un courriel s'il le faut —, corrige la fiche ou la reprend (confirmé :
la fiche s'efface). Le conseil la lit aussi dans Espace CS › Badges & télécommandes, où la
confier se fait sur le site. Le geste ne s'offre que là où la résidence le permet
(`peut_confier`), derrière la porte de sa route.
**Les rubriques** (coprofirst v4.81.0, #905, coprofirst#4363) : l'Espace CS range ses onglets sous les quatre rubriques du site — À traiter, Lots & occupants, Accès & matériel, Conseil ; toucher une rubrique ouvre son premier onglet, et les onglets de la rubrique ouverte se lisent dessous. Le Paramétrage de même : Personnes, Exploitation, puis « Sur le site ».
**Demander un badge et suivre sa demande** (#908, coprofirst#4370) : dans Mes lots & accès, « Nouvel accès » demande le motif (perte, vol, supplémentaire), garde le commentaire à part et dit, avant l'envoi, ce que le syndic facturera et à qui ; « Mes demandes » montre chaque demande, celles que le conseil a enregistrées au nom du compte comprises, son suivi tel que la résidence le dit, ses codes, sa remise ou le motif d'un refus, et « Ma liste est à jour » quand le conseil fait relire les badges. Le traitement pas à pas par le conseil et le stock restent au site.
**Les badges du conseil, une ligne par porteur** (#929, #937, coprofirst#4423, coprofirst#4424) : dans Espace CS › Badges & télécommandes, chaque porteur a sa ligne, repliée à l'arrivée, un seul ouvert à la fois ; sa clé servie fait la ligne (v4.90.0, au plancher depuis v4.92.3, #946) : deux personnes au même nom ont chacune la leur. « Porteur non renseigné » se cherche sous ces mots, et ses accès ne redisent pas son tiret.
**Tenir le parc des badges** (#943) : au même endroit, le conseil enregistre un badge ou une télécommande, le corrige et exporte chaque type en classeur Excel. La feuille dit le code, l'état, ce que l'accès ouvre (les lots du porteur justifient une proposition, qui ne coche rien d'elle-même), la note que l'occupant lira, le commentaire que le conseil garde, le dossier lié, et qui le détient : un lot ou un résident, une personne extérieure, un prestataire, ou personne — il est alors en stock. Après l'enregistrement, la liste se relit et s'ouvre sur son porteur ; la note s'y lit sous le commentaire, « Pour l'occupant : ». L'administration seule supprime une ligne, après confirmation. Le fichier exporté s'efface au lancement suivant, et rien de cette liste ne se garde hors ligne.
**Enregistrer un arrivant** (coprofirst v4.9.0, contrat 3.19.0, #723, #744, coprofirst#3918) : dans
Espace CS › Baux, le conseil syndical enregistre le locataire qui emménage (le bail en cours du lot se termine à la
date d'entrée), corrige un bail ou le termine. Au contrat 3.36.0 (v4.25.0, #754), les baux d'une personne font un bloc
et « 🔑 Accès » lui confie ou reprend les badges du lot, sauf si un copropriétaire y est inscrit ; leur historique se lit
là et dans Mes lots. Au contrat 3.38.0 (v4.27.0, #760), « 👋 Message de bienvenue » l'annonce, une seule fois, moins de deux mois après son entrée (#768). Au contrat
3.41.0 (v4.28.0, #756, #758), les badges se lisent sous leur bail, la date d'entrée peut rester inconnue, un badge remis
nomme son locataire ; le bailleur remet et reprend les siens dans Mes lots, un à un, par « 🪄 Auto » ou « 🔑 Accès » (3.36.0, #770). Au contrat 4.1.0 (v4.29.0, #761), un lot dit son nom courant et la désignation du règlement ; partout, il porte le nom que le serveur lui donne (#766). Au contrat 4.5.0 (v4.31.0, #767), chaque bail dit son historique, les baux supprimés sont aux Archives, et le locataire lit tous ses lots loués par propriétaire. Au contrat 4.18.0 (v4.43.0, #820), le locataire rend un lot en disant pourquoi, le bailleur en retire un à qui n'a pas de bail, chacun commente un bail — un mot daté, qui ne se modifie pas —, et les lots rendus sans bail ont leur historique. Au contrat 4.23.0 (v4.47.0, #832), une sortie à venir garde le bail en cours : il se dit « Sortie enregistrée », jour compris, et « Annuler la sortie » la défait, chez le bailleur comme au conseil. Mes lots y mène le conseil (#750). Au contrat 4.14.0 (v4.38.0, #792), « Ma fiche », à tout profil : ses informations réunies, des autres le nom seul, et son PDF. Au contrat 4.12.0 (v4.37.0, #747), Mes lots et « Ma fiche » situent ses lots sur le plan de leur étage, et Espace CS › Plan des lots montre au conseil les niveaux dessinés et la coupe, d'où il ouvre la fiche d'un lot — et d'où la coupe ouvre les photos des sous-sols et des places. Au contrat 4.42.0 (v4.71.0, #887), quand un lot a deux locataires, « Comptes & accès » demande au conseil « Même foyer » ou le départ de l'un des deux ; les Archives de Baux disent qui s'est suivi sur chaque lot. La liste des baux se cherche (locataire, bailleur, lot, courriel, téléphone) et se plie par personne puis par lot, chez le conseil comme chez le bailleur ; au contrat 4.46.0 (v4.78.0, #906), le conseil lit qui loue à côté de chaque locataire.
**L'arrivée ou l'achat déclaré** (coprofirst v4.52.0, contrat 4.28.0, #837, coprofirst#4130) : au Profil, un copropriétaire ou un locataire dit qu'il vient d'acheter ou d'emménager, tout facultatif, et l'efface quand il veut ; le conseil lit ses réponses en approuvant son compte et sur sa fiche, coche les lots de sa société, prépare le bail d'un locataire ou note un bien comme traité.
**Les fiches du conseil** (coprofirst v4.30.0, contrat 4.4.0, #746, #755, #764, #765, coprofirst#3780) : dans
Espace CS › Fiches, le conseil cherche une personne ou un lot (bâtiment, étage, nature, lien, bail, badge, à
vérifier) et lit sa fiche complète, d'où il ouvre le lot, le dossier et chaque personne nommée, avec ou sans compte. En lecture ; le PDF reste au site. **Matériel & clés** (coprofirst v4.79.0, contrat 4.47.0, #910, coprofirst#4362) : dans Espace CS › Matériel & clés, le conseil voit où est chaque clé et chaque matériel et qui l'a en main, le prend, le rend ou le note « vu » d'un appui, le confie à un compte, à une entreprise du carnet ou à une personne sans compte, jusqu'à un jour dit ou en garde permanente, ajoute une fiche, la corrige, l'archive et ouvre ses étiquettes en PDF ; le rangement se dit en deux temps, son périmètre choisi dans les lieux de la résidence puis le lieu exact, et la carte les lit l'un devant l'autre (#934, au plancher depuis v4.92.3, #946) ; les fiches se rangent en un bandeau par type, pliés à l'arrivée, et le stock des consommables (ampoules, piles…) se tient d'un appui, « J’en prends », ou en feuille, « Réapprovisionner », qui dit la limite de 999 pièces quand l'ajout la dépasse (#927, #939, coprofirst#4415) ; le rappel d'un retard ouvre la fiche, dépliée, et le QR code d'une étiquette l'ouvrira de même quand les installations confieront son adresse à l'app (#926) ; ce qu'une clé ouvre, l'ajout de photos, le dossier d'une panne et la fiche neuve d'un consommable restent au site. L'onglet est au plancher depuis v4.82.4 (#897) : toute résidence qui s'ouvre le montre ; rien de cette liste ne va dans un widget, sur la montre ni dans la recherche du système.
**L'annuaire du conseil et du syndic** (Espace CS › Annuaire CS & Syndic) : une fiche se relie au seul inscrit de ce prénom **et** de ce nom (au contrat 4.48.0, v4.82.0 ; #907, coprofirst#4368 ; le nom seul donnait parfois le compte d'un parent). Le lien s'affiche dès la saisie, avant l'enregistrement ; trouvé en chemin, il se retire à la frappe suivante ; enregistré, il reste jusqu'à « Délier ». Sans correspondance, la fiche le dit : « Aucun inscrit lié : il en faut un seul à ce prénom et ce NOM ». La règle est au plancher depuis v4.82.4 (#897). La carte et la fiche disent à qui elle est liée (« Inscrit lié : Alix EXEMPLE ») — au conseil comme au syndic. Renommée, une fiche garde son lien : si ni le prénom ni le nom ne sont plus ceux de l'inscrit, « Enregistrer » demande d'abord, car les résidents verraient la photo de cet autre compte : « Garder le lien », ou « Revenir à la fiche » pour « Délier ». Quand seul l'enregistrement le révèle, la fiche est enregistrée et la feuille reste ouverte, avec la phrase qui le dit. Un lien déjà ainsi à l'ouverture ne se redemande pas tant que le nom ne change pas. Monter ou descendre un interlocuteur ne s'annonce plus : il a changé de place ; un échec, lui, se dit (#924, coprofirst#4414).

**La note du conseil pour l'occupant** (coprofirst v4.18.0, contrat 3.27.0, coprofirst#3849, coprofirst#3850) : dans Mes lots & accès,
chaque badge et télécommande dit son lot, « Modifié le … » (la date de la dernière modification,
sans son auteur) et, sous lui, « Note du conseil syndical : » et la note que le conseil écrit pour
l'occupant ; un badge remis au locataire porte « Chez le locataire », sauf pour le locataire
lui-même. Le commentaire du conseil reste à lui seul : l'app ne le lit jamais ici. Une résidence
plus ancienne ne sert ni la note ni la date : l'écran s'en passe.
L'accueil et la démo ne s'offrent qu'à un appareil qui n'a encore ouvert aucune
résidence ; ensuite l'app rouvre la dernière : Face ID demandé d'emblée si la
session est gardée, sinon la connexion avec l'adresse et le courriel retenus. La
barre du bas suit l'ordre réglé par l'administration de la résidence
(`pages_order`) et ne montre à chaque compte que les pages que la résidence lui ouvre
(`acces_menu`, servi depuis le contrat 2.11.0, au plancher depuis v3.126.5, #355) ;
« Plus » y porte toujours le Profil et À propos ; les entrées non livrées annoncent
« Bientôt ». **Sur iPad** en plein
écran (#221), une barre latérale liste toutes les pages, puis Profil et À propos ; en
Split View étroit, la barre du bas revient — la page ouverte reste ouverte au passage.
En paysage, une liste et la fiche qu'elle ouvre s'y tiennent côte à côte (#222) : Mes
dossiers, le fil, Ma résidence (documents, carnet, règlement, syndic), les annonces, les
documents des contrats, les courriels et le reporting de l'Espace CS ; en portrait, deux
colonnes seulement, la barre et la page, dont la liste ouvre sa fiche par-dessus elle,
comme sur l'iPhone. Au clavier matériel (#223) : ⌘N « Nouveau dossier », ⌘R actualise
une liste à tirer, ⌘F ouvre la recherche de l'écran qui en a une (Mes dossiers,
Prestataires, badges de l'Espace CS, utilisateurs de l'administration, choix du dossier
d'un avis) ; ⌘ tenu les liste.
Dans le Profil, **Mes appareils › Mes TV** (#443, au plancher depuis #473) : tout compte, quel que
soit son profil, appaire son Apple TV avec le code qu'elle affiche et un nom, voit ses TV
(dernière lecture, date d'appairage) et en retire une, après confirmation. Se déconnecter
de l'iPhone ne la retire pas. L'onglet « Écrans du hall » de l'Espace CS (#295), retiré de
l'app par #443, a quitté le site avec la coupure des écrans de hall (#464).
**Sur l'iPhone pliable** ouvert (#119, livré par #275), l'app se lit comme un carnet : les
pages en intercalaires sur la tranche droite, sous l'heure (#852), le fil une journée par double page (la
fiche ouverte en face) ; **pincer** ouvre la semaine du lundi au dimanche (#277), chaque
carte au jour où le serveur la range — son échéance, sa publication sinon —, et
**écarter les doigts** sur un jour ramène sa page (un fondu au mouvement réduit, une action
pour VoiceOver) ; Ma résidence y a un **sommaire** à gauche — les rubriques de la Fiche, le
carnet d'entretien, le règlement — et la page choisie à droite (#278) ; la page et la
fiche ouvertes s'y retrouvent après un arrêt par iOS ; plié, la barre du bas.
**Notifications** : la cloche de chaque écran. Sur le téléphone, ne sonnent que l'alerte d'une actualité marquée
urgente par le conseil syndical ou l'administrateur (#283) et, chez eux seuls, celle d'un dossier urgent (#889) : l'offre « Être averti sur ce téléphone » (#17) s'ouvre dans la cloche, jamais au lancement,
et la bannière dit le titre, les pastilles et le début du texte (#809), que l'appareil lit sur
la résidence (contrat 4.17.0) : Apple ne reçoit qu'une phrase fixe. Relais allumé (#318).
**Sans réseau** (#101), une résidence dont la session est gardée sous Face ID se
rouvre sur sa dernière lecture — le fil, les dossiers et leur détail, le profil,
l'annuaire, les documents et photos déjà ouverts —, datée en haut de l'écran
(« Hors ligne — à jour au 10/11/2026 à 14:32 ») ; on consulte, on n'agit pas : les
gestes restent en place, grisés, et disent pourquoi. Le réseau revenu, la session
reprend et tout se relit. Cette lecture est chiffrée, hors des sauvegardes, effacée à
la déconnexion et au-delà de 7 jours ; rien de l'administration ni de l'Espace CS.
**Installation suspendue** par la référence (Registre R6, #262, contrat 2.5.0) : en lecture
seule, le bandeau du site le dit sous la barre de chaque page, à la connexion et au
retour ; un geste
refusé (403, ou 409 au sixième compte du mode limité) dit la phrase du serveur, mot pour
mot. Le **carnet d'entretien** marque « À venir » un contrat qui n'a pas commencé (#259).
**Ma résidence en bandeaux** (#936) : dans la Fiche, la photo et l'identité restent ouvertes ; les règles, les
plans, le règlement, les comptes-rendus d'assemblée et les diagnostics se plient, chacun avec son compte. Dans
le carnet d'entretien, un bandeau par équipement dit sans se déplier combien d'éléments il range, la date du
plus récent et les visites attendues. Tout est plié à l'arrivée, un seul bandeau s'ouvre à la fois, et le seul
équipement d'une liste s'ouvre de lui-même ; le filtre et l'alerte des visites dépassées restent en tête. Une
rubrique qui n'a pas pu se lire dit « Chargement impossible » sans vider les autres ; un lien vers un document
ou un rapport ouvre la rubrique qui le porte.
Sous la version minimale que sert la résidence (#890, coprofirst#4301), une invitation à mettre l'app à jour se ferme d'un toucher ; la version installée ne part nulle part.

**Mesure d'audience** (coprofirst#2726, #198, contrat 1.31.0) : chaque écran vu part à la
résidence sous le chemin de la page équivalente du site (`/tickets/12`, `/admin#telemetry`)
et le canal « App iPhone », par lots de 20 au plus, toutes les 30 s et au passage en
arrière-plan — comme le site, que le tableau de bord mêle alors à l'app. La mesure ne se
rattache au compte qu'**avec son accord** (coprofirst#4226, #858, contrat 4.32.0), demandé à
l'ouverture puis au Profil ; sans réponse, ou avec « Non, anonyme », les pages sont comptées sans le compte.
Rien ne part si le compte a refusé à l'ancien texte, ni vers une résidence qui ne dit pas servir au moins le
plancher de l'app (une installation antérieure au contrat 1.31.0 compterait l'app comme le
site ; une version illisible ne dit rien, #254), ni hors ligne ; aucun identifiant d'appareil,
seulement sa classe — iPhone, iPad, Mac, Vision Pro (coprofirst#2774, #229). La **TV d'un
compte** (le Fil, `/tableau-de-bord`) et l'**Apple Watch** (la cloche, `/notifications`)
comptent aussi leurs pages vues, à l'ouverture et au retour au premier plan, classes « Apple
TV » et « Apple Watch », avec le jeton de l'appareil — à partir du contrat 2.19.0 seulement
(coprofirst#3195 : en dessous, le serveur rangerait le lot en anonyme, sans le refus du
compte) ; la montre, de plus, si l'iPhone le lui permet à la liaison (aucun refus connu au
Profil ; le serveur applique le refus). L'onglet
Télémétrie montre la répartition servie : « Accès : site ou application », et l'accès de
chaque page quand la période en a plusieurs.
