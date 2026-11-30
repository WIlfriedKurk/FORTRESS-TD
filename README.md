# Hold The Fortress

Jeu de défense au tour par tour fait avec **Godot 4.7** : développe ta ville le jour, défends la porte la nuit.

## Jouer

- **Windows** : télécharge `HoldTheFortress.exe` dans la page [Releases](https://github.com/WIlfriedKurk/FORTRESS-TD/releases) et lance-le (aucune installation).
- **Depuis le code** : ouvre le dossier avec Godot 4.7, puis lance la scène principale (F5).

## Le jeu

- **Ville** : mine, scierie, forge, hôtel de ville. Récolte, fabrique équipements et structures.
- **Gacha** : invoque des unités avec des pièces, des packs ou des perles (x1, x10 ou tout d'un coup).
- **Porte** : place unités et structures sur la muraille et le terrain, puis lance le combat.
- **Progression** : niveaux d'unités, deux arbres de talents (combat et économie) avec des voies exclusives,
  boss avec choix de récompense, ennemis élites, expéditions, sauvegarde automatique et records.

## Raccourcis

| Touche | Action |
| --- | --- |
| Échap | Retour / menu pause |
| V M S F H P | Ville, Mine, Scierie, Forge, Hôtel, Porte |
| T / G | Talents / Gacha |
| C / I / E | Citoyens / Inventaire / Expéditions |
| Espace | Lancer le combat, pause, invoquer, passer l'animation |
| 1 2 3 | Vitesse du combat |
| Tab | Onglet suivant |
| F1 / F11 / N | Aide / Plein écran / Son |

## Tests

```
godot --headless --path . --script res://tests/features_test.gd
```
