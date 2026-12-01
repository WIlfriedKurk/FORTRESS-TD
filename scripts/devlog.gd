class_name Devlog
## Version history shown on the title screen, plus the features planned in the design doc.

const VERSION := "0.16"

const VERSIONS := [
	{"v": "0.16", "title": "Équilibrage et équipes", "items": [
		"Difficulté au choix en début de partie (Facile, Normal, Difficile), réglée avec un joueur simulé qui utilise tout",
		"Mages moins puissants ; l'expérience est partagée entre tous les survivants",
		"Structures bien plus utiles : tourelles qui percent les armures, barricades qui renvoient les coups, totems qui réparent la porte",
		"Nouveaux ennemis VOLANTS : harpies et chauves-souris géantes",
		"ÉQUIPES : compose et nomme tes équipes dans Citoyens, place-les d'un clic à la porte et dans la tour",
		"16 SUCCÈS par partie avec récompenses, et un bilan complet en fin de partie",
		"3 nouvelles musiques : le marché, l'assaut et la tour",
		"Arbres de talents en 3D, reliques de la tour, offrande d'âmes une fois un arbre fini"]},
	{"v": "0.15", "title": "La tour et le nouveau visage", "items": [
		"LA TOUR remplace les expéditions : 30 étages, un boss tous les 5, le dragon au sommet (touche E)",
		"Créatures de la tour : slimes qui se divisent, hommes-lézards qui esquivent, golems de pierre",
		"Un assaut par tour ; les unités envoyées se reposent 1 tour, personne ne meurt dans la tour",
		"Nouvelle interface sombre et dorée à la place du bois, partout",
		"Mine, scierie, forge et hôtel de ville refaits, chacun dans son décor 3D et avec sa propre disposition",
		"Citoyens rangés comme l'inventaire : filtres par type, élément et activité, tri, fiche détaillée",
		"Tu peux renommer tes unités",
		"Filtres et tris aussi dans l'inventaire et sur les cartes d'unités de la porte",
		"Guide illustré réorganisé en 12 chapitres, avec un sommaire ; il s'ouvre à chaque nouvelle partie",
		"Textes revus : invocations, invocations offertes, fours, etc."]},
	{"v": "0.14", "title": "Les morts-vivants", "items": [
		"Nouveaux ennemis dès le tour 9 : Squelette (se relève), Squelette à bouclier, Vampire (vol de vie), Nécromancien (relève les morts)",
		"Boucliers : barre bleue qui absorbe les dégâts, brisée 2x plus vite par la magie ; nouvelle élite « Protégé »",
		"Nouveau boss : le Seigneur Liche",
		"Événements de vague : brouillard, pluie, renforts, ruée, lune de sang, orage, ravitaillement, bénédiction",
		"Prévisions de vagues refaites : rôle, camp, menace, éléments, boucliers et événements de chaque vague",
		"FUSION : 3 unités identiques = 1 unité avec une étoile de plus",
		"Confort : vitesse x4, placement automatique (A), résumé des dégâts après chaque combat",
		"Guide illustré animé à la première ouverture du jeu (et dans le menu Échap)"]},
	{"v": "0.13", "title": "Mises à jour", "items": [
		"Au lancement, le jeu vérifie s'il existe une nouvelle version sur GitHub",
		"Si oui : fenêtre « MISE À JOUR » sur l'accueil avec un bouton Télécharger (la sauvegarde est conservée)"]},
	{"v": "0.12", "title": "Invocations et inventaire", "items": [
		"Perles x10 ou toutes d'un coup, packs gratuits tous d'un coup, avec récap de l'invocation",
		"Espace passe l'animation d'invocation",
		"Le Coffre devient l'Inventaire : filtres, grille simple et fiche détaillée au survol"]},
	{"v": "0.11", "title": "Sauvegarde, élites et expéditions", "items": [
		"Sauvegarde automatique : Continuer reprend la partie même après avoir fermé le jeu",
		"Récompense au choix (1 parmi 3) après chaque boss vaincu",
		"Ennemis ÉLITES dès le tour 6 : Enragé, Épineux, Véloce, Régénérant, Colosse",
		"Indicateur de danger avant chaque combat",
		"EXPÉDITIONS : envoie tes unités en réserve explorer pour du butin",
		"Records (meilleur tour, parties, boss vaincus) et icône du jeu"]},
	{"v": "0.10", "title": "Menu, clavier et voies", "items": [
		"Menu pause (Échap) : reprendre, options, raccourcis, aide, tutoriel, menu principal",
		"Raccourcis clavier : V M S F H P pour les lieux, Espace pour combattre et mettre en pause, 1 2 3 pour la vitesse...",
		"Bouton Continuer sur l'accueil",
		"Arbre de talent : deux VOIES exclusives par arbre, aperçu au survol, animations d'achat",
		"Réinitialisation d'un arbre contre quelques pièces",
		"Nouveaux onglets en métal sombre et or"]},
	{"v": "0.9", "title": "Niveaux et nouvel arbre", "items": [
		"Les unités gagnent de l'expérience et montent jusqu'au niveau 10 (PV et dégâts en plus)",
		"Grilles de la porte : 4 cases au départ, les autres se débloquent dans l'arbre de talent",
		"Arbre de combat refait : Riposte, Dernier rempart, Porte à pointes, Pluie de flèches, Surcharge...",
		"Nouveaux talents d'économie : Logements ouvriers et Diplomatie",
		"Ceinturon : un emplacement d'objet de plus par unité",
		"Jeu plus difficile : vagues plus nombreuses et plus solides, tribut plus élevé"]},
	{"v": "0.8.1", "title": "Stabilité", "items": [
		"Correction des crashs en changeant de menu",
		"Rendu Vulkan (plus stable que Direct3D 12)",
		"Fuites mémoire corrigées à la forge"]},
	{"v": "0.8", "title": "Hold The Fortress - tout en 3D", "items": [
		"Le jeu passe entièrement en 3D temps réel : ville, champ de bataille et accueil",
		"Modèles 3D exportés de Blender, animés en direct (marche, attaques, tirs, mort)",
		"Style plus massif inspiré des action-RPG modernes, ambiance dark fantasy",
		"Crépuscule, brouillard, braises, torches et halos lumineux",
		"Nouveau titre : HOLD THE FORTRESS"]},
	{"v": "0.7", "title": "Confort de jeu", "items": [
		"Journal de développement sur l'accueil",
		"Nouvelle police de texte, plus lisible",
		"Ressources gagnées par tour dans le HUD (survol : détail, estimation et stock)",
		"Nouveaux effets sonores réalistes (bois, métal, cuivres, carillons)"]},
	{"v": "0.6", "title": "Héros et Sorcier", "items": [
		"Nouvelle unité légendaire : le Sorcier et sa Pluie de météores",
		"Le Héros lance désormais une Aura héroïque sur ses voisins",
		"Journal des pièces : survol du compteur pour voir gains et dépenses",
		"Nouvelle musique (luth, flûte, cordes, tambours)",
		"Onglets et fenêtres plus propres, Échap pour fermer",
		"Les unités mortes en défense sont perdues, récap des pertes",
		"Option pour couper la musique ou les effets séparément"]},
	{"v": "0.5", "title": "Passage à la 3D", "items": [
		"Unités, ennemis, boss et bâtiments modélisés en 3D (Blender), variantes par élément",
		"Ville fortifiée avec muraille et porte, champ de bataille détaillé",
		"Tutoriel, boutons d'aide ?, options (volume, plein écran)",
		"Gacha animé, packs gratuits, perles, arbre de talent Économie",
		"Glisser-déposer, fiches détaillées des unités et des ennemis"]},
	{"v": "0.4", "title": "Boss et éléments", "items": [
		"4 boss et 4 ennemis spéciaux",
		"Éléments des ennemis et roue des éléments",
		"Coups critiques, ralentis, pièces volantes, bannières",
		"Menus animés"]},
	{"v": "0.3", "title": "Lisibilité", "items": [
		"Arbre de talent en forme de vrai arbre",
		"Stock visible à la forge, menus plus graphiques"]},
	{"v": "0.2", "title": "Pixel art et sons", "items": [
		"Pixel art, ville médiévale, interface en bois",
		"Coffre avec un sprite pour chaque objet",
		"Premiers sons et musiques"]},
	{"v": "0.1", "title": "Les fondations", "items": [
		"Ville, mine, scierie, forge, hôtel de ville et porte",
		"Tours de jeu, tribut, combats en vagues sur deux grilles 3x3"]},
]

## Planned features (from the design document).
const UPCOMING := [
	["town/hotel", "Quêtes et relations avec les voisins", "Royaumes voisins, diplomatie, alliances et rivalités."],
	["units/paysan", "Population", "Habitants, logements et croissance de la ville."],
	["icons/stat_mag", "Quêtes", "Objectifs secondaires avec des récompenses."],
]
