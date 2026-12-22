# Strike Arena — Sable II

FPS tactique 3D inspiré de **Counter-Strike** réalisé avec **Three.js** et des **assets graphiques, sonores et musicaux 100 % gratuits et libres de droit** (voir [ASSETS_CREDITS.md](ASSETS_CREDITS.md)).

## Modes de jeu (sélectionnables dans le menu)
- **Battle Royale (FFA)** : 8 combattants (vous + 7 bots) en free-for-all sur toute la carte, **largués en parachute** à 190 m d'altitude façon Warzone : chute libre pilotée à la souris (piquer accélère la descente), `Espace` pour ouvrir la voile (ouverture automatique à 38 m), `Espace` à nouveau pour la larguer, atterrissage libre sur toute la carte. Tout le monde démarre avec un **pistolet de base** (USP pour vous, Glock pour les bots) et un couteau. Ouvrez les **caisses d'armes** dispersées sur les 4 zones (ville, plage, aéroport, collines) et **ramassez les armes des ennemis éliminés** (clic gauche sur la caisse / l'arme au sol) pour obtenir l'une des 40 armes du catalogue (fusils d'assaut, PM, pistolets, revolvers, fusils à pompe, fusils de précision). Pas d'achat, pas de respawn. Le dernier survivant l'emporte. Une **zone de gaz** se referme progressivement (comme dans Warzone) : restez dans le cercle sûr, sinon vous subissez des dégâts croissants.
- **Battle Royale Duo** : 15 binômes de 2 combattants (vous + votre coéquipier bot, contre 14 binômes de bots) largués en parachute sur toute la carte. Les coéquipiers d'un même binôme ne se tirent pas dessus et votre coéquipier bot reste près de vous. Même équipement de départ (pistolet + couteau), mêmes caisses d'armes et même zone de gaz que le Battle Royale, pas d'achat, pas de respawn. Le dernier binôme encore en vie l'emporte ; si vous êtes éliminé avant votre coéquipier, vous le suivez en spectateur.

## Butin (style Warzone)
- 22 **caisses d'armes** (cercle doré, caisse militaire) sont réparties en ville, sur la plage/promenade, à l'aéroport et sur les terrasses des collines : visez-en une à moins de ~4,5 m et **cliquez gauche** (ou **X** à la manette) pour l'ouvrir et récupérer l'arme (l'une des 40 armes du catalogue) avec ses munitions.
- À la mort d'un bot, son arme tombe au sol (cercle bleu, arme flottante) : visez-la et **cliquez gauche** pour la ramasser avec les munitions restantes.
- Si l'emplacement est déjà pris (principale ou pistolet), l'ancienne arme est lâchée à vos pieds.
- Une invite s'affiche à l'écran quand une caisse / arme est visée.

## Arsenal & accessoires
- **40 armes à feu** issues du pack Quaternius Guns50, chacune avec ses propres caractéristiques (dégâts, cadence, chargeur, portée, mobilité) : 9 fusils d'assaut, 3 bullpups, 5 PM, 6 pistolets, 5 revolvers, 6 fusils à pompe et 6 fusils de précision, plus la baïonnette et le lance-roquettes.
- Dans l'**armurerie** de la caserne, sélectionnez une arme pour voir ses statistiques et **monter / démonter des accessoires** : viseurs, silencieux, poignées, bipieds, lampes, baïonnettes, crosses et trépieds. Les accessoires modifient les caractéristiques (visée, portée, recul, dispersion...) et la configuration est sauvegardée dans le profil.

## Carte (grande carte jouable ~400 × 400 m)
- **Ville « Sable II » (centre)** : deux rues principales (Rue Centrale N-S et Rue du Marché E-O), trottoirs, passages piétons, lampadaires, véhicules, conteneurs, ruelles. Bâtiments entièrement visitables (portes, fenêtres, toits, intérieurs meublés) : Entrepôt A (Site A), Entrepôt B (Site B), Appartements Les Palmiers, Café Le Sable, Résidence Est, Kiosque. Extérieurs : place avec tour et château d'eau, marché avec étals, parking avec conteneurs. L'enceinte d'origine est percée de 4 portes (nord, sud, est, ouest) vers les nouvelles zones.
- **Plage (sud)** : promenade et chaussée littorale, sable, mer et écume, bar visitable « Bar Le Lagon », deux cabanes de plage visitables, ponton en bois praticable, parasols, palmiers, cactus, rochers, barque, bateau rapide et voilier.
- **Aéroport (est)** : piste balisée, taxiway, aires de trafic et parking, terminal visitable, hangar visitable avec grande porte, tour de contrôle, deux avions de ligne, véhicules, barrières et fret ; clôtures périphériques avec portes ouest et sud.
- **Collines (nord)** : trois terrasses praticables (hauteurs 2,2 m, 4,4 m et 6,6 m) reliées par trois rampes accessibles à pied, rochers, arbres, cactus et buissons, observatoire/bunker visitable au sommet.
- **Avant-poste ouest** : bureau visitable « AVANT-POSTE », checkpoint avec conteneurs, barils et sacs de sable, véhicules, rochers et végétation désertique.
- **Navigation & performance** : les bots BR se dispersent sur toute la carte via 17 points d'intérêt (99 nœuds / 111 arêtes, rampes incluses) ; grille spatiale pour les collisions, la ligne de vue et les tirs/raycasts des bots, ombres recentrées sur le joueur.
- **Décor GLB/glTF CC0** :
  - **Kenney** : voitures, bateaux, barils, caisses, bennes, bancs, palettes, barrières, palmiers, arbres, cactus, poubelle.
  - **Quaternius Stylized Nature MegaKit** (édition gratuite) : arbres rouges tordus et arbres morts du désert, arbres verts/pins, buissons, agaves, herbes sèches/vertes, rochers et galets sur la plage, les collines et l'avant-poste.
  - **Quaternius Toon Shooter Game Kit** (même style que les personnages) : conteneurs, caisses et cartons, palettes, sacs de sable, barrières, benne, lampadaires, cônes, barils, bouteilles de gaz, pneus, épave, tank jaune et structure toon à l'avant-poste, fret et mobilier à l'aéroport/plage/collines.
  - Tous ces kits sont sous licence **CC0 1.0** (voir `ASSETS_CREDITS.md`).

## Visée (ADS)
- Maintenir **clic droit** (ou **LT**) pour viser avec toutes les armes : zoom (FOV 45–60° selon l'arme), arme recentrée à l'écran, réticule resserré et dispersion réduite (~42 % de précision en plus), déplacement ralenti et sensibilité ajustée au zoom.
- **AWP** : la visée affiche la lunette complète (FOV 22°) et masque l'arme.
- Tirer, recharger ou changer d'arme interrompt la visée ; elle reprend si le bouton est toujours maintenu après le rechargement.

## Santé & armure (style Warzone)
- La vie remonte lentement (10 PV/s) après 5 s sans subir de dégâts.
- L'armure absorbe les dégâts en premier, tant qu'elle n'est pas à 0 : la vie ne baisse que lorsque l'armure est vide.
- L'armure ne se régénère jamais (elle est perdue à la mort).

## Lancer le jeu
Double-cliquez sur `LANCER_LE_JEU.bat` (nécessite Python 3), ou lancez manuellement :

```bash
python serve.py 8080
```

Puis ouvrez `http://localhost:8080` dans votre navigateur (Chrome, Edge ou Firefox).

> **Note :** Les modules ES et l'audio Web Audio API nécessitent un serveur HTTP local (ne pas ouvrir `index.html` directement en `file://`).

## Contrôles
| Touche | Action |
|---|---|
| `ZQSD` / `WASD` / `Flèches` | Déplacement — course normale (support automatique AZERTY & QWERTY) |
| `Shift` (maintenir) | Sprint |
| `Shift` (double appui) | Sprint tactique (plus rapide, ~5 s, se recharge quand il n'est pas utilisé) |
| `Alt` (maintenir) | Marche tactique silencieuse (aucun bruit de pas, précision accrue) |
| `Souris` | Viser |
| `Clic gauche` | Tirer / Lancer grenade / Coup de couteau |
| `Clic droit` | Viser (ADS, maintenir) — pour toutes les armes ; lunette complète pour l'AWP |
| `Ctrl` / `C` | S'accroupir (silencieux) |
| `Espace` | Sauter — ou, en plein largage (Battle Royale) : ouvrir / larguer le parachute |
| `R` | Recharger |
| `V` | Poser une plaque d'armure (restaure 50 d'armure, en réserve jusqu'à 3) |
| `1` - `5` / `Molette` / `F` | Changer d'arme |
| `Tab` | Tableau des scores |
| `M` | Carte tactique plein écran (ouvrir / fermer) |
| `N` | Couper / Activer la musique |
| `Échap` | Pause |

## Contrôles Manette (Xbox / PlayStation / Standard)
Branchez votre manette (USB ou Bluetooth) et appuyez sur un bouton dans le navigateur pour l’activer automatiquement :

| Bouton (Xbox / PS) | Action |
|---|---|
| `Stick gauche` | Déplacement analogique (inclinaison douce : marche silencieuse ; à fond : course/sprint) |
| `Stick droit` | Visée (sensibilité et aide à la visée réglables) |
| `RT` / `R2` | Tirer / Lancer grenade / Couteau |
| `LT` / `L2` | Maintenir pour viser (ADS, toutes les armes ; lunette complète pour l'AWP) |
| `LB` / `RB` (`L1` / `R1`) | Arme précédente / suivante |
| `Croix directionnelle` | Haut: Principale • Droite: Pistolet • Bas: Couteau • Gauche: Grenades |
| `X` / `Carré` | Recharger (ou ramasser caisse/arme, ou maintenir sur site / C4 pour planter / désamorcer) |
| `A` / `Croix` | Sauter (ou valider dans les menus) — en plein largage : ouvrir / larguer le parachute |
| `B` / `Rond` | S’accroupir (bascule) / Fermer un menu |
| `L3` | Sprint tactique (style Warzone) |
| `R3` | Carte tactique plein écran (ouvrir / fermer) |
| `Y` / `Triangle` | Ouvrir / fermer le menu d’achat (navigable au D-Pad) |
| `Select` / `Share` | Maintenir pour le tableau des scores |
| `Start` / `Options` | Pause / Reprendre |

La manette prend aussi en charge les **vibrations haptiques** (tirs, headshots, dégâts, explosions) si le modèle est compatible.

## Menu principal (manette)
- `D-Pad Gauche/Droite` : difficulté des bots
- `D-Pad Haut/Bas` : mode de jeu (Battle Royale FFA / Battle Royale Duo)
- `Start` / `A` : lancer le match
