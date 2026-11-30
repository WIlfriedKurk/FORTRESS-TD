class_name Help
## "?" recaps for every section and the launch tutorial. Each line: [icon path, text].

const SECTIONS := {
	"ville": {"title": "Comment jouer", "lines": [
		["icons/hourglass", "Le jeu avance en TOURS. Seule la PORTE (gagner un combat) fait passer le tour."],
		["icons/coin", "Tous les 5 tours, il faut payer un TRIBUT de pièces (barre en haut). Sinon : fin de partie."],
		["town/mine", "La MINE et la SCIERIE produisent des ressources à chaque tour grâce à leurs ouvriers."],
		["town/forge", "La FORGE fabrique équipements, structures de défense et outils d'amélioration."],
		["town/hotel", "L'HÔTEL DE VILLE : tirages d'unités (gacha) et arbres de talent (âmes)."],
		["town/porte", "La PORTE : place tes défenseurs sur les deux grilles puis lance le combat."],
		["icons/gear", "Clavier : Échap ouvre le menu (et ferme les fenêtres). Tous les raccourcis y sont listés."],
		["res/fer", "EXPÉDITIONS (touche E) : envoie tes unités en réserve explorer pour du butin. Attention, un échec peut coûter des unités."],
		["icons/check", "La partie est sauvegardée automatiquement : Continuer sur l'accueil la reprend."]]},
	"mine": {"title": "La mine", "lines": [
		["units/paysan", "Clique sur + pour choisir quel citoyen travaille ici. Clique un ouvrier pour le retirer."],
		["res/pierre", "Chaque ouvrier fait 2 tirages par tour dans les filons ouverts (taux affichés)."],
		["icons/coin", "Ouvrir un filon coûte des pièces. Chaque ouvrier coûte un entretien par tour."],
		["items/pioche_2", "Pour monter de niveau : un outil fabriqué à la FORGE + des ressources de la SCIERIE."]]},
	"scierie": {"title": "La scierie", "lines": [
		["units/paysan", "Clique sur + pour choisir quel citoyen travaille ici. Clique un ouvrier pour le retirer."],
		["res/chene", "Chêne, bouleau puis bois multicolore : le bois sert à presque toutes les fabrications."],
		["icons/coin", "Ouvrir un filon coûte des pièces. Chaque ouvrier coûte un entretien par tour."],
		["items/hache_2", "Pour monter de niveau : un outil de la FORGE + des ressources de la MINE."]]},
	"forge": {"title": "La forge", "lines": [
		["units/paysan", "Il faut au moins 1 forgeron. Plus il y en a, plus les objets sont puissants."],
		["items/epee_1", "Équipement : épées (ATK), bottes (SPD), bâtons (MAG). 2 objets par unité (plus avec le talent Ceinturon)."],
		["structures/barricade_1", "Structures : barricades, tourelles et totems de soin à placer devant la porte."],
		["icons/lock", "Chaque commande occupe une file et sort à la fin du tour. Achète d'autres files."],
		["town/forge", "La FORGE s'améliore en dernier, avec les ressources de niveau supérieur."]]},
	"taverne": {"title": "Le gacha", "lines": [
		["icons/chest", "Recrute une unité au hasard. Chaque tirage payant coûte un peu plus cher."],
		["icons/pearl", "Les PERLES tombent parfois des ennemis : une perle = un tirage gratuit."],
		["icons/coin", "Chaque tribut payé t'offre un pack gratuit."],
		["units/heros", "Raretés : Commun, Rare, Épique et Légendaire (Héros et Sorcier)."]]},
	"talents": {"title": "Les arbres de talent", "lines": [
		["icons/soul", "Les âmes se gagnent en tuant des ennemis. Dépense-les dans les deux arbres."],
		["structures/tour_1", "Arbre COMBAT : à gauche la muraille et les tireurs, à droite le terrain et le corps à corps."],
		["icons/lock", "Remparts élargis et Terrain dégagé ouvrent les cases verrouillées des grilles de la PORTE."],
		["icons/check", "Le tronc change les combats : porte à pointes, vétérans, maîtrise des éléments, critiques, objets."],
		["icons/coin", "Arbre ÉCONOMIE : or, âmes, perles, production, forge, taverne, ouvriers et diplomatie."],
		["icons/lock", "Une branche s'ouvre quand la branche d'en dessous a au moins 1 niveau."],
		["icons/elem_feu", "Les VOIES (losanges, près des racines) : choisis-en UNE seule par arbre, l'autre est scellée."],
		["icons/soul", "Tu peux réinitialiser un arbre pour quelques pièces : toutes ses âmes te sont rendues."]]},
	"porte": {"title": "La défense", "lines": [
		["units/chevalier", "Glisse une carte sur une case (ou clique la carte puis la case). Clic droit : retirer."],
		["units/archer", "Muraille : tireurs et tourelles. Terrain : tout le monde, ils bloquent les ennemis."],
		["icons/stat_hp", "Attention : une unité qui meurt en défense est PERDUE définitivement (ses objets reviennent à l'inventaire)."],
		["icons/lock", "Au début, 4 cases par grille sont ouvertes. Les autres s'ouvrent dans l'arbre de talent."],
		["icons/stat_atk", "Les survivants gagnent de l'expérience (survie + ennemis tués) et montent de niveau : plus de PV et de dégâts."],
		["icons/elem_feu", "Feu bat Bois, Bois bat Vent, Vent bat Feu : x1.5 de dégâts (x0.7 dans l'autre sens)."],
		["icons/stat_mag", "La MAG recharge l'attaque spéciale. La SPD donne vitesse et coups critiques."],
		["enemies/gobelin", "Survole un défenseur ou un ennemi pour voir ses détails, clique pour les épingler."],
		["icons/stat_hp", "Le DANGER (à droite) estime le combat : Facile, Équilibré, Risqué ou Mortel. Renforce-toi s'il est rouge !"],
		["enemies/orc", "Dès le tour 6 arrivent des ÉLITES (cercle coloré) : plus solides, avec un pouvoir, mais butin double."],
		["icons/chest", "Après chaque boss vaincu, choisis une récompense parmi trois."]]},
}

## Launch tutorial: a few pages, each with a big picture.
const TUTORIAL := [
	{"icon": "town/porte", "title": "Bienvenue, seigneur !",
		"text": "Ta forteresse est assiégée. Tiens la PORTE vague après vague et garde la ville prospère."},
	{"icon": "icons/coin", "title": "Le tribut",
		"text": "Tous les 5 tours, le roi exige un tribut de pièces (barre en haut de l'écran). Les pièces tombent des ennemis vaincus."},
	{"icon": "town/mine", "title": "La ville",
		"text": "Affecte des citoyens à la MINE et à la SCIERIE pour récolter des ressources, puis fabrique de l'équipement à la FORGE."},
	{"icon": "units/mage", "title": "Tes unités",
		"text": "Recrute au gacha de l'HÔTEL DE VILLE. Chaque unité a un élément : Feu, Vent ou Bois."},
	{"icon": "icons/elem_vent", "title": "La roue des éléments",
		"text": "Feu bat Bois, Bois bat Vent, Vent bat Feu. Regarde l'élément des vagues et place les bonnes unités."},
	{"icon": "units/chevalier", "title": "Au combat !",
		"text": "À la PORTE, glisse tes unités sur les grilles et lance le combat. Les survivants gagnent des niveaux, mais une unité qui meurt est perdue pour de bon ! Le bouton ? de chaque écran résume tout."},
]
