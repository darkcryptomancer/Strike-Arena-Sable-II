# DUSKDROP — LAST OPS PROTOCOL · portage Godot 4.8

Projet Godot **autonome** dans `godot/`, portage fidèle du jeu web Three.js situé à la racine du dépôt.
État actuel : **terrain d'entraînement Sable (base FPS jouable) + M4A1 + support manette**.
Cap du portage : **Battle Royale solo (60 bots) & Duo (25 binômes, coéquipier bot)** ; le **terrain
d'entraînement Sable II (Operation Sand II en anglais) 96 × 96 m reste conservé** comme terrain de jeu/test principal du projet ; les modes 4v4
sont abandonnés.
Seul le portage Godot évolue désormais : le jeu web reste la référence (gameplay, assets) et les points de
`ZZZZ-TODO` encore ouverts seront traités via Godot. La suite est planifiée dans [`PLAN_MIGRATION.md`](PLAN_MIGRATION.md).

---

## Lancer le jeu

Depuis la **racine du dépôt** (rien à installer, assets déjà copiés) :

| Action | Fichier à double-cliquer |
| :--- | :--- |
| Jouer | `LANCER_GODOT.bat` |
| Ouvrir dans l'éditeur Godot | `EDITEUR_GODOT.bat` |

Les deux scripts utilisent `D:\Godot_v4.8-stable_win64.exe` (variable `GODOT` en tête de fichier à modifier si besoin).
Au premier lancement, si `godot/.godot/imported` est absent, le lanceur exécute automatiquement l'import headless
(~1 min la première fois, instantané ensuite : `.godot/` est ignoré par Git).

### Ligne de commande (validation)

```powershell
# Import des ressources
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot --import

# Test de fumée automatisé (terrain, déplacement, tir, rechargement, porte, saut, manette) -> "[SMOKE] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot res://scenes/arena.tscn -- --smoke

# Test de fumée navigation manette du menu principal -> "[SMOKE MENU] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tests/smoke_menu.gd

# Test de fumée de la page de chargement -> "[SMOKE LOADING] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tests/smoke_loading.gd

# Données JSON (weapons/audio/gameplay + GameData) -> "[TEST DATA] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tests/test_data.gd

# Audit du registre audio et des SFX (item 10) -> "[TEST AUDIO] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tests/test_audio_registry.gd

# Réglages utilisateur (sensibilité souris/manette, zones mortes, panneau pause) -> "[TEST SETTINGS] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tests/test_settings.gd

# Bake des cartes (génère res://maps/baked/sable_training.scn et les 36 chunks Sable II
# res://maps/baked/sable/chunk_x_z.scn + manifest.json) -> "[BAKE] ...", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tools/bake_map.gd

# Test du bake + pools recyclés (item 2) -> "[TEST BAKE] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tests/test_bake.gd

# Carte Sable II (item 46, check C5) : données POI/zone/trajectoires, budgets des
# 36 chunks, navigation connexe, streaming 3×3 et spawn au sol -> "[TEST MAPS] OK", code 0
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot -s res://tests/test_maps.gd

# Mesure de performance Sable II (fenêtré, FPS/draw calls/primitives) -> "[BENCH] ..."
& 'D:\Godot_v4.8-stable_win64.exe' --path godot --resolution 1280x720 -s res://tests/bench_sable.gd

# Captures visuelles Sable II (fenêtré) -> user://sable_shots/*.png
& 'D:\Godot_v4.8-stable_win64.exe' --path godot --resolution 1280x720 -s res://tests/capture_sable.gd

# Menu principal sans affichage (20 images puis sortie)
& 'D:\Godot_v4.8-stable_win64.exe' --headless --path godot --quit-after 20
```

## Contrôles

Touches **physiques** : ZQSD (AZERTY) et WASD (QWERTY) fonctionnent sans réglage.
Manette : mapping standard Xbox / PlayStation (Godot, `JOY_BUTTON_*` / `JOY_AXIS_*`), reprise de `js/core/gamepad.js`.

En jeu, **Échap / Start → PARAMÈTRES** ouvre les réglages de contrôles : **sensibilité souris**
(×0,20 à ×4,00), **sensibilité manette** (×0,30 à ×3,00), **zones mortes** des sticks droit
(0,02–0,40) et gauche (0,02–0,40). Chaque modification est appliquée immédiatement et enregistrée
dans `user://settings.cfg` (section `[controls]`), puis rechargée au démarrage par l'autoload `Game`.
Le panneau (`SettingsPanel`) est réutilisable pour le futur écran Paramètres du menu principal.

| Action | Clavier / souris | Manette |
| :--- | :--- | :--- |
| Se déplacer | ZQSD / WASD / flèches | Stick gauche analogique |
| Sprint | Maj maintenu + avant (9,6 m/s) | Pousser le stick gauche à fond (≥ 0,72) |
| Course tactique (endurance 5 s, recharge auto) | Double appui sur Maj + avant (11,8 m/s) | L3 + avant |
| Marche tactique silencieuse | Alt maintenu (3,6 m/s) | Stick gauche légèrement poussé (< 0,48) |
| Accroupi | C ou Ctrl maintenu (3,1 m/s) | B (bascule) |
| Glissade | Accroupi pendant un sprint | B pendant un sprint |
| Saut | Espace | A |
| Tirer (automatique) | Clic gauche | RT (gâchette droite) |
| Viser (ADS, FOV 45) | Clic droit maintenu | LT (gâchette gauche) |
| Viser à la caméra | Souris | Stick droit |
| Recharger | R | X (hors comptoir/coffre) ou Croix bas |
| Interaction / coffre / boutique | F | X |
| Tableau des scores (maintenu) | Tab | Back (Select) |
| Carte tactique plein écran | M (bascule) | R3 (clic stick droit) ; B ou Start ferme aussi |
| Changer d'arme du loadout | 1 (principale) / 2 (secondaire) | Y (suivante) / LB (précédente), ou croix haut / droite |
| Boutique d'entraînement (près d'un comptoir) | F | X |
| Grenade létale / tactique | G / H | RB / Croix gauche |
| Pause | Échap | Start |
| Paramètres (sensibilité souris/manette, zones mortes) | Pause → PARAMÈTRES ; souris pour les curseurs | Pause → PARAMÈTRES ; croix pour choisir, gauche/droite pour régler, A valider, B/Échap retour |
| Tous les menus (principal, pause, paramètres) | Souris / Entrée / Échap | Croix ou stick gauche pour naviguer, A pour valider, B pour reprendre/fermer |

## Contenu de la tranche

- **Menu principal** : fond `lobby_background.webp`, vignette carte Sable II, musique `menu_theme.ogg` en boucle,
  boutons *Jouer* (→ page de chargement puis terrain d'entraînement) et *Quitter*, navigation clavier/manette.
- **Paramètres (contrôles)** (`scripts/ui/settings_panel.gd`, `scripts/core/user_settings.gd`) : accessibles depuis
  la pause du terrain d'entraînement (bouton **PARAMÈTRES**), ils règlent la sensibilité souris, la sensibilité
  manette et les zones mortes des sticks (curseurs `HSlider` + valeur, boutons *Réinitialiser* et *Retour*),
  appliqués en direct au joueur (`Player.mouse_look_scale` / `pad_look_speed`) et persistés dans `user://settings.cfg`.
- **Boutique d'entraînement** (`scripts/ui/shop_menu.gd`, `TrainingShop`) : s'ouvre avec F / X près d'un des deux comptoirs
  (invite « [F] / [X] — BOUTIQUE D'ENTRAÎNEMENT »). Listes défilantes (molette / focus manette) : **21 armes principales** (fusils d'assaut, bullpup,
  PM, fusils à pompe, snipers) et **10 secondaires** (pistolets + revolvers, dont le **Pistolet automatique**) ; sélection = équipement immédiat avec munitions pleines pour essayer ; bouton **MUNITIONS INFINIES**
  (activé par défaut : réserve ∞ affichée en vert, rechargement toujours possible, désactivable) et bouton
  **SILENCIEUX : OUI / NON** (remplace le son de tir par la version silencieuse de la famille : assaut, PM, sniper,
  pistolet, fusil à pompe — volume réduit de 4 dB). Navigation souris, clavier et manette (croix/stick + A,
  Échap/B/F/X ferme, pause du jeu pendant le menu).
- **Arsenal de 31 armes** : modèles GLB Vinish uniques (descriptions détaillées dans `desc`,
  correspondance dans `data/weapons.json`) — 21 principales (fusils, bullpup, PM, fusils à pompe,
  snipers dont le **Fusil à verrou** à visée mire) et 10 secondaires (pistolets + revolvers, dont le
  **Pistolet automatique**). Noms génériques alignés sur l'apparence (31 armes). Réticule 3D
  procédural retiré : la visée ADS s'aligne sur la mire ou l'optique du modèle ; les optiques
  point rouge/holographiques (Fusil d'assaut, Bullpup, PDW compact, PM à crosse pliante,
  Pistolet de compétition) affichent un réticule rouge HUD et du verre translucide ; les lunettes
  (Fusil de précision, Fusil de chasse à lunette, Fusil de tireur d'élite, Fusil de tir, Revolver
  de chasse à lunette) utilisent le masque scope + un réticule parmi 12 styles ; les mires fer
  gardent le réticule HUD. Modes de tir : Fusil de bataille, Carabine en bois et Fusil de survie
  en semi-auto ; Fusil d'assaut et Bullpup automatiques. Chargeurs, cadence, dégâts, dispersion, recul, FOV ADS par arme, finitions/palettes
  par famille, éclairage dédié du viewmodel, douilles éjectées près de la carcasse, **sons de
  tir normalisés** (OGG à crête −1 dBFS, RMS homogène par famille, `shot_db` par arme) + pompe
  (`shotgun_pump.ogg` à 0,32 s) et culasse sniper (`bolt_cock.ogg` à 0,55 s), rechargement
  rifle/pistolet.
- **Page de chargement** (`scenes/loading.tscn`, `scripts/ui/loading_screen.gd`) : style `#match-loading` du web
  (fond sombre + halo orange, carte centrale « PRÉPARATION DE LA PARTIE / DUSKDROP », barre de progression animée,
  spinner, pourcentage, étapes réelles : environnement → arène → HUD → son → précompilation → prêt). L'arène se
  construit progressivement (`arena.gd` appelle `set_progress` entre chaque étape), puis la page s'efface en fondu
  quand la partie est réellement prête (plus de menu figé avec la musique).
- **Terrain d'entraînement Sable II** (`96 × 96 m`, seed 11) porté de `js/world/map/arenas.js` (`ARENA_CONFIGS.sable`) :
  ruelles de 3,6 m (`x/z = ±10, ±30`), rue périphérique de 6 m, 25 cellules (23 blocs + 2 salles de site),
  murs texturés `wall_sandstone / wall_plaster / wall_accent` (tuilage par boîte identique au web),
  fenêtres vitrées, plafonds, toits et acrotères, 22 portes automatiques (11 blocs traversants + 2 × 2 salles),
  sites A (Souk, 20 ; 0) et B (Atelier, −20 ; 0) de rayon 4,8 m, caisses de couverture, barils,
  voitures (`car_taxi`, `car_suv`), palmiers et caisses d'angle, 2 boutiques en jeu (`BuyStation` : comptoir bois,
  cadre + écran vert, auvent bleu, panneau `SHOP`, colliders comptoir/auvent), comptoirs **shop-service.glb** repeints style militaire (olive/vert armée/terminal vert, sans enseigne ni texte sur le comptoir), à côté de chaque comptoir : la **caisse de largage de loadout**
  (`supply-crate.glb`, texte pochoir blanc « LOADOUT DROP / SUPPLY · MIL-SPEC », décorative) et un **coffre à loot**
  (`storage-chest.glb`, marquage « FIELD SUPPLY / MILITARY CHEST », couvercle animé à l'interaction F / Y avec le son
  `open_military_chest.ogg`), modèles GLB recompressés (textures 512 px JPEG). 49 vitres cassables (tir ou contact :
  disparition, 16 éclats, son `window_glass_broken.ogg`), 4 échelles grimpables vers les toits, 37 caisses/barils
  destructibles (bris au tir : débris en pool recyclé de 120 morceaux, son caisse/baril métal), impact métal avec
  étincelles + `bullet_loud_metal_impact.ogg` (barils, voitures, cadres métal) et impacts bois/poussière selon la
  surface, son de porte automatique synthétisé (servo + glissière), 6 affiches murales
  décoratives (alternance `wall_target.jpeg` / `wall_target_2.jpeg`, sans collider : tirer dessus ne fait rien) +
  1 grand panneau unique `training_room_poster.jpeg` « TRAINING GROUND » encadré sur la façade sud du bloc (2,0),
  face au point de spawn (visible dès le lancement, début de l'entraînement),
  12 cibles d'entraînement `target.png` dans les pièces (4 dans les salles de site, 8 dans des blocs avec portes :
  grande silhouette ennemie 1,28 × 1,71 m sur socle bois, collision dédiée aux balles, trou d'impact, chute en
  arrière avec rebond amorti, son `bullet_hit_on_body.ogg` + hitmarker, **effet d'impact dynamique façon Warzone** :
  éclair additif au point d'impact, gerbe d'étincelles/éclats, chiffre de dégâts flottant (jaune, enfle puis s'efface)
  et à-coup de la cible ; une seule chute par cible). **Tremblement d'arme** en tir automatique soutenu (micro-vibrations
  position/rotation du viewmodel + caméra, atténuées en ADS, style Warzone).
- **Joueur FPS** (`scripts/player/player.gd`, compléments `scripts/player/viewmodel_extras.gd`) : constantes de
  `GAME_CONFIG`, vitesses/sprint/course tactique, glissade, accroupi, saut, ADS, **armes de main pré-Vinish restaurées** (GLB Guns50 `assets/models/weapons/q-guns50-*.glb`, données pré-Vinish : noms, descriptions, stats et sons restaurés ; palette d'origine styleGun50 bois brun sombre / acier noir mat ; canon +X, rot Y 90°, échelle = longueur / maxDim, bouche du canon calculée ; les GLB Vinish restent pour les grenades, accessoires et le décor), **viseur holographique `holographic-sight.glb` monté sur toutes les armes sans lunette** (réticule rouge émissif, ADS alignée sur le centre du réticule ; lunettes HUD conservées pour les armes à lunette), **arme seule sans mains ni bras** (plus de `ViewmodelArms` ni de réglages de placement des mains/bras), **ADS centrée style
  CoD** (FOV ADS de l'arme, masque lunette + réticule rouge pour les scopes, réticule HUD conservé pour les mires fer), sans découpe géométrique de l'arme, éclair de bouche additif texturé
  (étoile 0,36 m + cœur 0,16 m face caméra, fondu 60 ms, lumière), douilles en laiton éjectées (gravité, rebond au sol,
  pool 36), impacts de balles crédibles (trou irrégulier + éclat + fissures procéduraux, poussière/éclats au point
  d'impact), **warmup anti-freeze** au chargement (matériaux des effets précompilés une fois, éclair de bouche réel et lumière
  affichés 3 images, chiffres de dégâts Label3D pré-rendus avec leur atlas de glyphes, pools recyclés pour la
  poussière d'impact et les 16 éclats de verre, matériaux d'impact/éclats partagés, sons tir/vitre/cible/pompe/culasse
  pré-décodés : plus de blocage de 0,5-1 s au premier tir, au premier impact sur cible ni à la première vitre brisée), blocage d'arme contre les murs (rayon
  court devant la caméra : l'arme se relève au lieu de traverser),
  échelles grimpables automatiques (4 sur les façades extérieures des blocs donnant sur la rue périphérique, montée
  3,4 m/s, bascule sur le toit, descente, saut pour quitter, son métallique), sons `player_jump.ogg` (saut) et
  `Fast_tactical_slide.ogg` (glissade), sway/bob/recul/rechargement multi-phases, pas sand/stone.
- **Manette** : stick gauche (déplacement analogique, marche silencieuse/sprint selon l'amplitude), stick droit
  (visée avec zone morte radiale, courbe et point de repos appris contre la dérive), RT/LT, A/B/X/Y/L3/Start,
  accroupi par bascule B, glissade en sprint, course tactique L3, pause au Start avec bouton *Reprendre* focalisé
  pour la navigation à la manette. **Tous les menus** (principal, pause) sont contrôlables à la manette :
  croix directionnelle ou stick gauche pour déplacer le focus, A pour valider, B pour reprendre/fermer ;
  les actions `ui_accept/ui_cancel/ui_up/ui_down/ui_left/ui_right` reçoivent des liaisons « toutes manettes »
  (`device = -1`), car Godot ne mappe A/B que dans les actions de jeu et les directions que sur la manette 0.
- **Fusil d'assaut (`ar_m4a1`)** : hitscan 170 m, cadence 0,088 s, chargeur 30 / réserve 90, rechargement 2,1 s,
  dispersion 0,005 + 0,044 × vitesse (réduite accroupi/ADS), recul 0,026 / 0,015 récupéré,
  multiplicateur de vitesse 0,93, sons `M4A1_shot.ogg` et `reload_rifle.ogg`.
- **HUD** (`scripts/ui/hud.gd`, `scripts/ui/crosshair.gd`, `scripts/ui/radar.gd`) : portage du HUD web —
  voiles plein écran (dégâts, flash, gaz, lunette de visée), réticule dynamique vert `#55ff7a` lié à la dispersion réelle,
  hitmarker 4 segments (rouge tête), radar 2D 168 px (murs/caisses/portes via `radar_walls`, sites A/B, boutiques `$`,
  largages, C4, zone de gaz, bots clampaient au bord, flèche joueur rotative), nom de zone, score mini BR
  (VOUS / ÉLIMINÉS / `N VIVANT` / phase / gaz / `⚠ C4 AMORCÉE`), badge manette, killfeed, direction des dégâts
  (demi-cercle + flèche), bannière de round, confirmation d'élimination (variante tête), état à terre, prompt d'action
  avec barre de progression, largage (altitude/vitesse), vitals (vie, bouclier, `×plaques`, `$`), barre d'armes, panneau
  munitions (nom, type coloré, mag/réserve, badge C4 porté), jauge de course tactique, aides clavier, compteur FPS
  (haut droite), tableau des scores BR (Tab / Back manette) et carte tactique plein écran (M / R3 : murs, sites,
  boutiques, largages, C4, zone de gaz, bots, flèche joueur). Les widgets BR (zone, bot, largage, agonie, C4) sont prêts et pilotables par API
  (`set_br_state`, `set_zone`, `set_gas_intensity`, `set_scoped`, `set_radar_bots`, `set_loadout_drops`,
  `set_bomb_state`, `set_bomb_planted`, `set_carry_c4`, `show_kill_confirm`, `show_banner`, `show_action_prompt`,
  `set_downed`, `set_drop_hud`) ; en entraînement ils restent masqués tant que la boucle BR ne les alimente pas.
- **Pause** : Échap ou Start → Reprendre / Retour au menu / Quitter (ambiance d'entraînement en boucle
  `military_training_ground_ambient.ogg`).
- **Environnement** : ciel procédural + **18 nuages procéduraux dérivants** et **3 volées de 6 oiseaux** en V
  (`scripts/game/sky_life.gd`, `SkyLife`), brume sableuse, soleil à ombres (4 cascades), contre-jour bleuté,
  lampes intérieures dans les blocs traversants et les sites (culling automatique au-delà de 24 m).
- **Détails souk** (`_add_souk_details`) : 5 étals de marché (comptoir, poteaux, auvent rayé, cageots d'épices,
  jarres), 9 auvents colorés sur les façades des ruelles, tapis (étals + salles de site), groupes de jarres en terre
  cuite, piles de sacs, 4 guirlandes de lanternes entre les façades, caisses et barils supplémentaires.
- **Sols CC0 Poly Haven** (`assets/textures/`) : sable `aerial_sand`, rues `clean_asphalt`, trottoirs
  `concrete_pavers`, sols intérieurs `brown_floor_tiles`, toits `concrete_floor_01` — albédo + normales, tuilage
  par dimensions (`_box_material`).
- **Destruction & impacts** : 37 caisses/barils destructibles (bris au tir, pool recyclé de 120 débris, sons caisse
  et métal), impacts métal avec étincelles + `bullet_loud_metal_impact.ogg` et impacts bois/poussière selon la
  surface, son de porte automatique synthétisé.
- **Optimisation 60 fps** : fusion des maillages statiques par matériau (`_merge_static_meshes`, ~1 060 → ~310
  nœuds), culling des lampes, HUD sans réécriture inutile, pools/matériaux partagés et warmup au chargement.

### Non porté dans cette tranche (phases suivantes)

Grande carte Battle Royale Sable II 520 × 520 m et 3 autres cartes (Alpes de Givre, Métropole, Atoll Perdu),
avion de largage / chute libre / parachute, zone de gaz, caisses de largage, 30 bots BR et coéquipier Duo,
armurerie complète, butin, plaques, dégâts/agonie/réanimation, combat multi-entités, destructibilité des
caisses/barils (les vitres sont cassables ; menu de boutique et achat à brancher), façades Quaternius
(`_addEnvBuildingShell`) et mobilier (`_envFurnishRoom`),
audio spatialisé des bots, lobby complet / boutique / skins / profil, réglages avancés, export Windows/Web.
Voir `PLAN_MIGRATION.md`.

## Arborescence `godot/`

```text
godot/
├── project.godot              # Godot 4.8, gl_compatibility, 1280×720, scène principale splash.tscn, autoload Game
├── VERSION                    # version SemVer du jeu (source de vérité, ex. 0.2.0), synchronisée avec config/version
├── CHANGELOG.md               # historique des versions (mis à jour par tools/bump_version.py)
├── icon.png / icon.ico         # icône du jeu (fenêtre + exe Windows)
├── README.md                  # ce fichier
├── PLAN_MIGRATION.md          # plan ordonné complet (phases 0 à 7)
├── RESSOURCES_VINISH.md       # veille ressources Vinish.dev pour les cartes (textures sol, tuiles, arbres, véhicules, bâtiments, shaders) — non intégré
├── default_bus_layout.tres    # bus audio : Master, Music, SFX, UI, Voice, Ambient
├── localization/
│   ├── strings.csv            # traductions EN (défaut) / FR de l'interface
│   └── strings.{en,fr}.translation  # générées à l'import (project.godot > internationalization)
├── data/                      # données JSON (source de vérité, voir data/README.md)
│   ├── audio.json             # registre des 178 sons (chemins, bus, catégorie, boucle)
│   ├── weapons.json           # 7 bases + 31 armes + loadout + sons silencieux
│   ├── gameplay.json          # GAME (BR/Duo), DROP_CONFIG, ZONE_CONFIG, vie/FOV
│   └── README.md              # schémas, conventions, rappel export *.json
├── assets/                    # assets du jeu (sfx rangés par catégorie, .ogg uniquement) + .import générés
├── tests/
│   ├── smoke_splash.gd        # test headless première page : cover, copyright XYNTARO ARCADE, version, A → menu
│   ├── smoke_menu.gd          # test headless du lobby (onglets, vignettes, entraînement, réglages, profils)
│   ├── smoke_loading.gd       # test headless page de chargement -> arène prête
│   ├── test_data.gd           # test headless des JSON (lecture, types, doublons, cohérence) — C2/C3/C4
│   ├── test_audio_registry.gd # audit du registre audio et des affectations SFX — C6 / item 10
│   ├── test_settings.gd       # réglages utilisateur : contrôles/affichage/audio/langue, settings.cfg, SettingsPanel, Player
│   ├── test_keybinds.gd       # reconfiguration clavier/souris/manette : capture, conflits, cfg, boot, reset, panneau — item 7
│   ├── test_profiles.gd       # profils multiples (ProfileStore) : CRUD, état isolé, persistance, migrations — item 30
│   ├── test_bake.gd           # bake pré-cuit valide, parité générateur, pools recyclés — item 2
│   └── capture_shots.gd       # captures 1280×720 (hanche, ADS, rechargement, tir, douille, scoreboard, HUD, cibles, menu)
├── maps/baked/
│   └── sable_training.scn     # arène Sable pré-cuite (générée par tools/bake_map.gd, livrée avec l'export)
├── tools/
│   ├── bake_map.gd            # outil headless de pré-cuisson (générateur GDScript = source de vérité)
│   └── bump_version.py        # incrémente VERSION (patch/minor/major), project.godot et CHANGELOG.md
├── scenes/
│   ├── splash.tscn            # première page (cover, copyright XYNTARO ARCADE + version) — scène principale
│   ├── main_menu.tscn         # racine Control + script
│   ├── loading.tscn           # page de chargement (CanvasLayer + script)
│   └── arena.tscn             # racine Node3D + script
└── scripts/
    ├── autoload/game.gd       # autoload « Game » : version, réglages, profils, langue, inputs, libération des caches
    ├── autoload/screen_fade.gd # autoload « ScreenFade » : fondus subtils entre écrans (voile sombre, changement de scène)
    ├── autoload/color_filter.gd # autoload « ColorFilter » : filtre daltonien plein écran (shader matrice 3×3, couche 127)
    ├── core/game_version.gd   # GameVersion : lecture de res://VERSION (SemVer), libellé « vX.Y.Z »
    ├── core/game_data.gd      # GameData : lecture/validation/cache de data/*.json (armes, audio, gameplay)
    ├── core/game_settings.gd  # GameSettings : API données (JSON), terrain Sable + bindings clavier/souris/manette
    ├── core/user_settings.gd  # UserSettings : réglages persistants (user://settings.cfg : contrôles, affichage, audio, langue, keybinds)
    ├── core/keybind_settings.gd # KeybindSettings : remap clavier/souris/manette (InputMap, capture, conflits, [keybinds])
    ├── core/profile_store.gd  # ProfileStore : profils joueur multiples persistants (user://profiles.json + user://profiles/*.json)
    ├── map/map_materials.gd   # MapMaterials : palette et matériaux texturés (materials.js)
    ├── map/arena_builder.gd   # ArenaBuilder : construction du terrain Sable + portes (arenas.js/structures.js/props.js)
    ├── player/player.gd       # Player : contrôleur FPS clavier/manette, M4A1, viewmodel, audio
    ├── player/viewmodel_extras.gd # ViewmodelExtras : finitions d'armes, éclair, impacts, douilles
    ├── game/arena.gd          # scène d'arène : environnement, HUD, pause, musique, tests, warmup, boutique
    ├── game/sky_life.gd       # SkyLife : nuages dérivants + volées d'oiseaux
    └── ui/
        ├── splash_screen.gd   # première page : cover, carte DUSKDROP, copyright XYNTARO ARCADE + version bas droite
        ├── main_menu.gd       # lobby (menu principal style Warzone : onglets, DAILY, quête, carte, équipes, carte entraînement)
        ├── loading_screen.gd  # page de chargement (progression réelle, fond par carte via thumb_map_*)
        ├── shop_menu.gd       # TrainingShop : boutique d'entraînement (loadout + munitions infinies)
        ├── hud.gd             # GameHud : HUD complet porté du web + scoreboard + FPS
        ├── radar.gd           # HudRadar : radar 2D (murs, sites, boutiques, zone, bots)
        ├── tacmap.gd          # HudTacMap : carte tactique plein écran (M / R3)
        ├── settings_panel.gd  # SettingsPanel : onglets CONTRÔLES / AFFICHAGE / AUDIO / LANGUE (dropdown) / TOUCHES (remap)
        └── crosshair.gd       # Crosshair
```

Les scènes `.tscn` sont volontairement minimales : toute la scène est construite en code par les scripts,
comme le jeu web. `MapMaterials` et `ArenaBuilder` sont des classes globales (`class_name`).

## Notes d'architecture

- **Rendu** : `gl_compatibility` (OpenGL 3.3 / WebGL 2), choisi pour rester exportable en Web et portable ;
  ombres directionnelles, brume et MSAA 4× y fonctionnent.
- **Entrées** : enregistrées en code par `GameSettings.register_inputs()` (autoload `Game`), avec
  `physical_keycode` pour être indépendant de la disposition clavier et événements manette `device = -1`
  (toutes les manettes). Aucune action à saisir dans l'éditeur.
- **Manette** : sticks lus par `Input.get_joy_axis` (déplacement/visée analogiques), boutons et gâchettes RT/LT
  par actions `InputMap` (`jump`, `crouch_pad`, `reload`, `interact`, `tactical_sprint`, `pause`, `shoot`, `aim`).
  Menus : `ui_accept` (A), `ui_cancel` (B), `ui_up/down/left/right` (croix + stick gauche) liés sur `device = -1`.
  Convention pour tout nouveau menu (lobby, boutique, réglages…) : focaliser son premier bouton à l'ouverture,
  libérer le focus à la fermeture, et utiliser uniquement les actions `ui_*`. Test dédié : `tests/smoke_menu.gd`.
- **Réglages utilisateur (contrôles)** : `UserSettings` (classe globale, `scripts/core/user_settings.gd`) porte
  les valeurs courantes (`mouse_sensitivity`, `pad_look_sensitivity`, `pad_look_deadzone`, `pad_move_deadzone`),
  leurs bornes/défauts/pas (`CONTROLS`) et la persistance `ConfigFile` dans `user://settings.cfg` (section
  `[controls]`) ; l'autoload `Game` charge le fichier au démarrage. `Player` lit ces valeurs à chaque calcul de
  visée (souris : `MOUSE_SENS_BASE × mouse_sensitivity × facteur ADS` ; manette : `GP_LOOK_SENS ×
  pad_look_sensitivity × facteur zoom`, zones mortes des sticks). `SettingsPanel` (classe globale) expose les
  curseurs, applique et enregistre à chaque changement, et émet `closed` au retour ; l'arène l'affiche dans le
  menu pause (Échap / Start → PARAMÈTRES). Le futur écran Paramètres du menu principal (items 6/7) réutilisera
  le même panneau. Test dédié : `tests/test_settings.gd`.
- **Version et première page (ajout utilisateur)** : la version SemVer vit dans `godot/VERSION` (source de
  vérité, dupliquée dans `project.godot` → `application/config/version`) et est lue par `GameVersion`
  (`scripts/core/game_version.gd`, `Game.VERSION` au boot). **À chaque update, l'incrémenter selon le travail
  fait** : `patch` = correctifs/ajustements, `minor` = nouveau bloc de fonctionnalités, `major` =
  refonte/jalon — commande : `python godot/tools/bump_version.py [patch|minor|major] "note"` (met à jour
  `VERSION`, `project.godot` et `CHANGELOG.md` ; `--dry-run` pour prévisualiser). La scène principale
  `scenes/splash.tscn` (`scripts/ui/splash_screen.gd`) affiche le cover plein écran assombri (comme
  `#splash-screen` du web), la carte DUSKDROP (kicker, titre, sous-titre, crédit créateur, bouton
  COMMENCER/START → `main_menu.tscn`), et **en bas à droite le copyright `© XYNTARO ARCADE 2026` et la
  version `vX.Y.Z`**. Test dédié : `tests/smoke_splash.gd`.
- **Réglages utilisateur (suite)** : `UserSettings` couvre aussi `[display]` (fenêtré/plein écran,
  **résolution fenêtrée de 1280×720 à 3840×2160 (4K UHD)** — 1366×768, 1600×900, 1920×1080, 2560×1440, 4K —
  appliquée par `DisplayServer.window_set_size` centrée en mode fenêtré, échelle de
  rendu 3D, MSAA, anisotrope, ombres, textures, **accélération matérielle** ON/OFF — OFF = repli léger sans
  MSAA/anisotrope/ombres, échelle 3D ≤ 0.5 et textures basse qualité, les préférences fines étant conservées
  pour le retour ON — **VSync** ON/OFF via `DisplayServer.window_set_vsync_mode` + ProjectSettings, et
  **filtre daltonien** : Désactivé / Deutéranopie / Protanopie / Tritanopie / Achromatopsie via l'autoload
  `ColorFilter` (CanvasLayer 127, shader de correction matrice 3×3 sur la texture d'écran avec BackBufferCopy),
  **champ de vision FOV** 60–110° par défaut 72° appliqué en direct à la caméra du joueur `Player`
  (`UserSettings.fov`, remplace `GameSettings.VIEW_FOV` dans la visée/ADS/glissade)),
  `[audio]` (volumes Music/SFX/UI/Voice/Ambient + mute) et
  `[general]` (`language`, **EN par défaut**, FR en second) ; `apply_display()` / `apply_audio()` /
  `apply_language()` sont appelés au boot par `Game` et en direct par `SettingsPanel` (onglets CONTRÔLES /
  AFFICHAGE / AUDIO / LANGUE, choix de langue en liste déroulante). **Curseurs uniquement pour les réglages
  continus/fins** (sensibilités, zones mortes, volumes, échelle de rendu 3D, distance des ombres, FOV) ;
  **tous les choix discrets sont des listes déroulantes** (mode fenêtre, résolution jusqu'au 4K, MSAA,
  anisotrope, taille/qualité des ombres, qualité des textures, accélération matérielle, VSync, filtre
  daltonien, mute, langue).
- **Transitions en fondu (tous les écrans)** : autoload `ScreenFade` (`scripts/autoload/screen_fade.gd`,
  déclaré dans `project.godot`) — voile sombre plein écran (CanvasLayer 128) : `change_scene(path)` enchaîne un
  fondu sortant (0.22 s) → changement de scène → fondu entrant (0.30 s), utilisé par splash → lobby, lobby →
  page de chargement, arène → lobby ; `fade_in()` / `fade_out()` ; au démarrage le jeu apparaît en fondu
  (0.35 s) ; la page de chargement garde en plus son fondu de sortie vers l'arène. Les apparitions de panneaux
  et d'onglets (lobby, Paramètres, pause/retour de pause) utilisent un fondu doux de 0.16 s
  (`ScreenFade.fade_in_control` / tweens `modulate:a`) : **tout écran apparaît et disparaît en fondu subtil**.
- **Lobby (menu principal, style Warzone — référence `js/game/lobby.js`)** : `scenes/main_menu.tscn`
  (`scripts/ui/main_menu.gd`, scène après le splash) — fond `lobby_background.webp` assombri, barre supérieure
  (marque DUSKDROP, 9 onglets LOBBY / ARMES / OPÉRATEURS / PERSONNALISER / PASSE / ÉVÉNEMENT / BOUTIQUE /
  PROFIL / RÉGLAGES, portefeuille + joueur/niveau/XP lus dans `ProfileStore`), onglet LOBBY façon web :
  **opérateur 3D** centré (**Vinish Casual Man** `man-casual.glb`, 65 os, tenue de base, clips Idle/Walk/Run/Wave/Talk, dans un `SubViewport` transparent + disque orange, léger
  balancement), bandeau carte en cours + compte à rebours de rotation 5 min, panneau DAILY, quête du
  champion, carte en rotation avec pastilles, **LOADOUT ACTIF en grille 2×2** (principale / secondaire /
  équipement / perk) + bouton orange MODIFIER LE LOADOUT, opérations (modes sélectionnables + description,
  niveau Rookie/Veteran/Elite surligné selon le niveau du profil, badge manette), **carte GAME MODE
  (BATTLE ROYALE / SOLO — LAST SURVIVOR + pastille orange START)** avec vignette
  `duskdrop_training_ground_background.webp` → `scenes/loading.tscn`, 4 vignettes de cartes `thumb_map_*`
  sélectionnables en aperçu, cartes d'équipe SOLOS/DUOS actives + TRIOS/QUADS verrouillées.
  Sous-menus : **ARMES & LOADOUTS** fonctionnel (5 loadouts façon Warzone persistés dans `ProfileStore` —
  version de profil 2, migration automatique des anciens profils : arme principale/secondaire, équipement
  létal (HE/mine), tactique (flashbang), 0–3 plaques d'armure, perk ; déblocage des armes par niveau joueur,
  snipers autorisés en secondaire). L'onglet ARMES utilise **trois pages distinctes** : vue d'ensemble
  (6 cartes sur une rangée avec vignettes 3D des armes équipées, ligne CHANGER / VOIR EN 3D / MODIFIER),
  sélecteur en grille 4 colonnes (vignettes 3D, nom, catégorie, stats compactes, description JSON
  `weapons.json`, état verrouillé/débloqué), et **fiche arme** (aperçu 3D interactif : glisser pour pivoter,
  molette pour zoomer, double-clic pour réinitialiser ; description complète, barres de caractéristiques
  dégâts/cadence/chargeur/réserve/mobilité/portée, chips munitions/mode/tir à la tête, panneau
  COMPOSANTS/CAMOS à venir). Le loadout actif est appliqué au joueur au lancement de l'entraînement.
  PROFIL fonctionnel (liste/sélection/création via `ProfileStore`), RÉGLAGES = `SettingsPanel` réutilisé
  (retour au lobby par RETOUR), autres onglets = panneaux « bientôt ».
  **Chip joueur cliquable** (pseudo/niveau/XP en haut à droite) : ouvre un menu Profil en surimpression
  (liste des profils locaux pour basculer, `+ NEW PROFILE`, séparateur, bouton **QUIT GAME** qui joue le fondu
  sortant puis quitte proprement) ; clic sur le voile ou B/Échap referme, navigation croix dans le menu,
  Gauche/Droite depuis le dernier onglet atteint le chip et y revient.
  Musique `menu_theme` sur le bus Music. Manette : **LT / RT changent d'onglet** (actions `menu_tab_prev` /
  `menu_tab_next` : LT/RT parcourent les 9 onglets dans l'ordre du lobby web — LOBBY → ARMES → OPÉRATEURS →
  PERSONNALISER → PASSE → ÉVÉNEMENT → BOUTIQUE → PROFIL → **RÉGLAGES** (RT depuis PROFIL, soit RT×8 depuis
  LOBBY) ; le bouclage arrière LT depuis LOBBY saute RÉGLAGES pour ne pas rouvrir le panneau juste après B.
  La barre d'onglets reste utilisable au focus : Haut jusqu'à la barre, Gauche/Droite pour déplacer le focus
  sur les 9 onglets (sans changer d'onglet), A pour ouvrir l'onglet focalisé — comme le web. **Dans le panneau
  Paramètres, LT/RT changent ses onglets internes** (CONTRÔLES / AFFICHAGE / AUDIO / LANGUE / TOUCHES, seuil
  analogique 0.2, hors capture de touche ; alternative : Haut → barre d'onglets du panneau, Gauche/Droite, A) ;
  B ferme le panneau et revient au LOBBY, puis LT/RT reprennent le cycle (LT → PROFIL, RT → ARMES).
  Le badge Opérations affiche l'état et le
  nom de la manette connectée (`Input.get_joy_name`, mise à jour via `joy_connection_changed`), et le focus
  souris est libéré au **relâchement** du clic (pas de cadre collé, sans annuler l'activation du bouton
  cliqué) puis repris au premier input clavier/manette. Retour arrière :
  **B manette (Xbox ; action `ui_cancel`, aussi Échap clavier)** ferme les Paramètres ou revient d'un sous-menu
  au lobby (`main_menu._unhandled_input`). Les cartes ne
  sont pas encore jouables (item 37) ; seul le terrain d'entraînement se lance. Test dédié : `tests/smoke_menu.gd`.
- **Reconfiguration clavier / manette (item 7)** : `KeybindSettings` (`scripts/core/keybind_settings.gd`) gère
  21 actions remappables (déplacement, sprint, course tactique, marche tactique, accroupi/glissade clavier +
  bascule manette, saut, tir, visée, rechargement, interaction, armes 1/2/suivante/précédente, tableau des
  scores, carte tactique, pause) avec un emplacement `kb` (touche `physical_keycode` ou bouton souris) et/ou
  `pad` (`InputEventJoypadButton` / `InputEventJoypadMotion`, `device = -1`). Capture dans l'onglet **TOUCHES**
  des Paramètres : A/clic sur une liaison → l'événement suivant remplace l'emplacement de sa famille (B / Échap
  annule), conflit avec une autre action refusé avec message (`Already used by: …`), emplacement non supporté
  signalé, réécriture `InputMap.action_erase_events()` / `action_add_event()`, réinitialisation (bouton
  RÉINITIALISER), persistance section `[keybinds]` de `user://settings.cfg`, réapplication au boot après
  `GameSettings.register_inputs()` (autoload `Game` + scènes) ; les actions `ui_*` restent fixes. Le double-tap
  Sprint du joueur suit l'action `sprint` remappée. Test dédié : `tests/test_keybinds.gd` (+ smoke arène :
  navigation manette de l'onglet TOUCHES, capture et annulation B).
- **Localisation** : `localization/strings.csv` (colonnes `keys,en,fr`) importé en `strings.{en,fr}.translation`
  et déclaré dans `project.godot` (`internationalization/locale/translations`, fallback `en`). Le jeu démarre
  en anglais (`TranslationServer.set_locale("en")`) ; changer la langue dans les Paramètres retraduit en direct
  panneau, pause, HUD, boutique et carte tactique (`language_changed`). Textes via `tr("CLE")`.
- **Profils multiples (ajout utilisateur)** : `ProfileStore` (`scripts/core/profile_store.gd`) gère
  `user://profiles.json` (index + `active_id`) et `user://profiles/<id>.json` (un document versionné par
  profil : crédits, XP, niveau, inventaire, loadouts, camos, skins, stats, réglages). API : `create_profile`,
  `switch_profile`, `rename_profile`, `delete_profile` (sans toucher aux autres ; dernier supprimé → profil
  par défaut recréé), `get_value`/`set_value`/`save_active`, `reload_profiles`. Le profil actif est rechargé au
  boot par `Game` (`ProfileStore.ensure_loaded()`). Migration : ancien `user://profile.json` importé comme
  premier profil, documents v0 → v1, index/fichier corrompu récupéré depuis le dossier. Test dédié :
  `tests/test_profiles.gd`.
- **Chemins** : toujours en `res://` ; les lanceurs pointent vers `godot/` depuis la racine.
- **Données (item 1)** : `gameplay.json`, `weapons.json` et `audio.json` (dossier `data/`) sont la
  source de vérité ; `GameData` les charge et les met en cache, `GameSettings` expose toujours la même API
  (`GAME`, `DROP_CONFIG`, `ZONE_CONFIG`, `weapons()`, `silenced_sound_for()`). Sons rangés par catégorie
  sous `assets/sfx/` (`weapons/`, `impacts/`, `movement/`, `characters/`, `objects/`, `ambience/`, `ui/`,
  `VOICES/{FR,EN}/`) et bus `Music`/`SFX`/`UI`/`Voice`/`Ambient` dans `default_bus_layout.tres`.
  Les fichiers `data/*.json` devront être ajoutés aux filtres d'export non-ressources (voir `data/README.md`).
- **Bake de carte (item 2)** : `ArenaBuilder` reste le générateur de référence ; `tools/bake_map.gd`
  fige l'arène Sable dans `maps/baked/sable_training.scn` (scène + colliders + méta + chemins de nœuds
  pour portes, vitres, cibles, destructibles, affiches, lampes et coffres). Le bake est invalidé par
  `ArenaBuilder.compute_bake_source_hash()` (version + scripts générateur/matériaux/coffre/depuis
  `SABLE_ARENA`) ; s'il est absent ou obsolète, l'arène est régénérée à la volée. `loading_screen.gd`
  charge le `.scn` en thread (`ResourceLoader.load_threaded_request`) avec progression puis le passe à
  `arena.gd` (`using_baked_scene`). Rebaker après toute modification du générateur ou des constantes
  de carte. Les sous-scènes GLB restent des instances dans le `.scn` (pas d'aplatissement) pour éviter
  de retenir leurs sous-ressources au chargement. Côté export, le `.scn` est une ressource Godot
  incluse automatiquement (pas de filtre non-ressource requis).
- **Recyclage (item 2/43)** : tous les effets par événement utilisent des pools pré-créés et des
  matériaux/maillages partagés, sans allocation de nœud pendant le jeu — débris (120), éclats de verre
  (16), poussière/étincelles d'impact (72), douilles (36), impacts muraux (64), trous de cibles
  (1 par cible, maillage/matériau partagés), flash et chiffres de dégâts (6). `test_bake.gd` vérifie
  que le nombre de nœuds reste stable après des centaines de tirs/casses/impacts.

## Carte Battle Royale Sable II (item 46)

Grande carte 1200 × 1200 m (±600), **zone utile 1000 × 1000 m** (±500), **15 POI** de
124–136 m (grille 4 × 4 moins une case, oasis en (−300, 300)) + **36 chunks de 200 m**
(grille 6 × 6). Budget figé dans `godot/data/maps.json` (`dimensions`, `chunk_budget`,
`zone`, `flight_paths`, `pois`, `landmarks`, `spawns`, `buy_stations`, `glb_props`) ;
`godot/data/gameplay.json` porte 60 bots / 25 binômes, le largage et les 5 phases de zone.

- **Rendu & contenu (refonte du 01/01/2027)** : textures UV métriques et jeu de textures CC0
  Poly Haven (`assets/textures/sable/` : tuiles terre cuite, bardage/planches, plâtre, pierre,
  métal rouillé, pavés) en plus des textures existantes ; façades détaillées (fenêtres larges
  vitrées, cadres + meneaux + volets, appuis/linteaux, encadrements de portes, pilastres,
  corniches, bandes d'étage, descentes d'eau, climatiseurs, auvents rayés, enseignes) ;
  toits en pente en tuiles (pignons, faîtage, cheminée) ou toits-terrasses garnis (acrotère,
  édicule d'accès, château d'eau, climatiseurs, conduits, antenne, panneaux solaires, caisses) ;
  escaliers **en marches** (11 marches + limons + main courante, collision lisse invisible) et
  dégagés des murs, trémie en fente au-dessus de la volée haute pour une montée **et une descente**
  fluides, plafonds intérieurs ; **fenêtres franchissables** dans tous les bâtiments (allège
  0,5 m / linteau 2,95 m : saut par la fenêtre ou passage depuis l'extérieur), toits à pignon
  fermés par de vrais pignons de mur (plus de jour sous les pans), véhicules Quaternius détaillés
  (SUV, taxi, fourgon, police, bus, ambulance, pick-up), mobilier intérieur procédural disposé
  par pièce (lit, armoire, table, chaises, canapé, TV, cuisine, comptoir, rayonnages, frigo,
  plantes, tapis, bureau) sans chevauchement ; vitres interactives (cassables) + vitrage fusionné.
- **Identité des POI** : aérodrome (piste balisée + aire béton + tour de contrôle + avion cargo
  `military-cargo-plane` + tentes/sacs de sable/citernes/manche à air), port (grue procédurale,
  quais, conteneurs empilés, bus/fourgons), village côtier (lagune animée, plage, ponton,
  barques, parasols, palmiers), hôtel (piscine, terrasse, transats, parasols), marché/vieille
  ville (étals de souk : auvents rayés, tapis, jarres, épices), centre-ville (monument, bus,
  taxis, abribus), caserne (tour de guet, tentes, drapeau, sacs de sable), hôpital (ambulances,
  auvent croix rouge), gare (quais/auvents, bus), ateliers (conteneurs, pneus, fûts, palettes,
  tuyaux), observatoire (dôme + télescope, panneaux solaires, antennes), quartiers résidentiels
  (maisons à toit de tuiles, jardins, haies, palmiers, voitures). Oasis : bassin, roseaux,
  ruines, colonnes, campement.
- **Monde, voirie procédurale & relief** : réseau routier **entièrement procédural fusionné**
  (1 MeshInstance, 5 surfaces : chaussée asphalte texturée 8 m, trottoirs pavés clairs 1,95 m,
  bordures, lignes de rive blanches, pointillés jaunes, 25 carrefours avec passages piétons)
  sur 5 axes N-S et 5 axes E-O (x/z = ±432, ±216, 0) — plus de modules routiers mal raccordés ;
  le terrain sous chaussée est creusé pour éviter tout z-fighting. **Relief jouable renforcé
  (02/01/2027)** : heightfield 121 × 121 (pas 10 m) + `HeightMapShape3D` conservés, `terrain_h`
  avec dunes/collines jusqu'à ~14 m (amplitude ~4,6 ± 3,8 + crêtes de dunes, + bordure +7 m),
  pads plats dans les POI (rayon + 26 m + emprises piste/quai/lagune), corridors routiers
  (±9 m, fondu 17 m) et oasis ; objets (végétation, rochers, campements, véhicules, socles)
  posés sur `terrain_h`. **Matériau PBR splat par pente** (`Sable2Builder.TERRAIN_SHADER_CODE`,
  inspire du tutoriel GameDev Academy) : 6 sets Vinish.dev (`desert-sand-ripples`,
  `red-canyon-rock`, `grey-gravel`, `cracked-dry-mud`, `old-cobblestone`, `beach-sand-shells`,
  albedo/normal/ORM dans `assets/textures/vinish/sable/`) melanges par pente, altitude, bruit
  et distance aux routes (roche sur pentes/hauts, pavage pres des routes, gravier/boue en
  plaques, sable clair en point bas). Deux passerelles piétonnes **procédurales** franchissables
  (tablier + garde-corps + rampes + piliers + colliders) au-dessus des avenues centrales,
  feux `traffic-light-set` et signaux `pedestrian-crossing-signal` premium Vinish. Décor
  lointain : anneaux de dunes, mesas et montagnes procéduraux + affleurements `rock-a` premium.
  Couvert végétal en MultiMesh (herbe texturée, buissons `lavender-bush` et rochers `rock-a`
  premium ; transformations sérialisées en métadonnées et réappliquées au chargement car le
  bake headless ne conserve pas les buffers MultiMesh), palmiers `coconut-palm`, baobabs,
  hibiscus/lavande/roses, cactus/agaves/graminées du `desert-garden`, rochers et falaises
  `rockslide-cliff` autour des POI et le long des routes, poteaux et câbles électriques,
  campements/ruines/checkpoints/hameaux dans les chunks sauvages.
- **Eau animée** : shader `Sable2Generator.WATER_SHADER_CODE` (ShaderMaterial temps réel :
  deux textures de rides procédurales `water_ripple.png` / `water_normal.png` défilant en
  UV monde, couleurs profond→surface, écume, spéculaire) pour la lagune du village, la piscine
  de l'hôtel et le bassin de l'oasis.
- **Hors zone** : dès que le joueur quitte le cercle sûr (`zone` de `maps.json`, rayon 455
  centré (20, −10)), bord d'écran rouge pulsant + message **« RETOURNEZ DANS LA ZONE DE
  COMBAT ! » / "RETURN TO THE COMBAT ZONE!"** et annonce vocale TTSMP3 FR/EN
  (`fr_retournez_dans_la_zone_de_combat.ogg` / `en_return_to_the_combat_zone.ogg`,
  `audio.json`), répétée toutes les ~5 s tant qu'on reste dehors.
- **Performance** : modèles GLB aplatis et fusionnés par matériau dans 1–2 `MeshInstance3D`
  multi-surfaces par chunk (plus de sous-scènes à dizaines de maillages), palette canonique
  (alias de matériaux), ombres limitées aux murs/toits, 6 lampes par chunk (5 plus proches
  actives), chunks diagonaux du 3 × 3 chargés mais masqués (rayon de rendu 238 m), une
  instanciation de chunk par image lissée, **préchargement des 36 chunks en tâche de fond
  pendant l'écran de chargement** (`prefetch_enabled`, cache `_preloaded`, plus d'E/S disque en
  jeu), visibilité recalculée uniquement tous les 2 m, mipmaps + filtrage anisotrope activés sur
  toutes les textures 3D (corrige le scintillement du sable en marchant), caméra à 1500 m,
  brume adaptée. **4e passe** : les 9 chunks du 3 × 3 restent rendus (fini les objets qui
  disparaissent près des coins de chunk), herbe **texturée** (planches alpha `grass_blades.png`
  en quads croisés, fini les triangles verts), buissons `lavender-bush.glb` premium et rochers `rock-a.glb`
  premium en MultiMesh, toutes les fenêtres dotées de vitres cassables (MultiMesh + données OBB,
  contact joueur et balles), frontière de zone en **pointillés rouges** (420 tirets épousant le
  relief), repères de localisation : identifiants `HOT-03` / `ECO-12`… au-dessus de chaque
  bâtiment, coordonnées X/Z + chunk + POI en haut à droite du HUD, grille au sol F9. Mesures
  (`tests/bench_sable.gd`, 02/01/2027) : 60 fps stables (médian/min/max 60), 1183 draw calls et
  631 k primitives (9 chunks visibles), budgets par chunk respectés (max 116 728 tris, 97 nœuds,
  127 surfaces, 2 GLB de thème, 6 lampes ; 0 chunk hors budget, 36 chunks ≈ 130 Mo, static
  ~730 Mo / vidéo ~1,3 Go).
  **Anti-pop (0.11.2)** : suppression des `visibility_range_end = 250 m` sur les meshes de chunk
  (statique + GLB) et des 280 m sur les feux/panneaux, et `custom_aabb` des MultiMesh
  (vitres/herbe/buissons/rochers) recentrée sur le chunk en coordonnées monde (elle était centrée
  sur l'origine) — vitres, plantes et objets ne disparaissent plus en tournant ou en avançant.
- **Modules** : `scripts/map/sable2_generator.gd` (`Sable2Generator`, layout déterministe +
  `build_chunk` + dictionnaire `PM` des 60 modèles premium Vinish), `scripts/map/sable2_builder.gd`
  (`Sable2Builder extends ArenaBuilder` : relief + sol PBR splat, voirie procédurale, passerelles,
  décor lointain, préchargement/streaming threadé 3 × 3, visibilité, tableaux runtime),
  `scripts/map/sable_layout.gd` (format layout éditeur v1 + collisions), `scripts/tools/map_editor.gd`
  + `scenes/map_editor.tscn` (éditeur de carte autonome, `LANCER_EDITEUR_CARTE.bat`),
  `data/sable_layout.json` (layout sauvegarde), `tools/bake_map.gd` (bake entraînement + 36 chunks
  `res://maps/baked/sable/chunk_x_z.scn` + `manifest.json`), `tests/test_maps.gd` (C5),
  `tests/bench_sable.gd`, `tests/capture_sable.gd`.
- **Éditeur de carte autonome (02/01/2027)** : application Godot séparée `scenes/map_editor.tscn`
  (`scripts/tools/map_editor.gd`), lancée par `LANCER_EDITEUR_CARTE.bat` (sans HUD ni bots).
  Monde Sable II complet via `Sable2Builder` (streaming 3 × 3), caméra libre clavier/souris
  (clic droit = viser), palette des 60 modèles premium Vinish répartis en 20 catégories +
  recherche par catégorie, import GLB local (copie dans `assets/models/vinish/uploads/`,
  index `data/sable_uploads.json`, catégorie réassignable), placement façon Icarus (fantôme
  multi-surface : terrain, monde, objets du layout ; snap grille/arêtes, attachement parent-enfant,
  chaînage), gizmo 3D + panneau numérique, multi-sélection, copier/coller/dupliquer, undo/redo
  (60 étapes), suppression, outliner hiérarchique, calques (verrouiller/masquer), mode marche (F5),
  glisser-déposer viewport (Maj = rotation, Alt = vertical), sauvegarde versionnée dans
  `res://data/sable_layout.json` (relue par `Sable2Builder` au chargement, collisions et radar
  automatiques). Selftest headless : `map_editor.tscn -- --selftest`.
- **Mode Création / construction kit (F8, Sable II)** : `scripts/game/sable_editor.gd` (`SableEditor`)
  — caméra vol libre (WASD + Q/E, clic droit pour regarder, molette = vitesse), curseur visible,
  panneau palette à gauche alimenté par le manifeste Vinish (`data/vinish_assets.json` : packs
  personnages/armes + 20 packs premium Sable II) et la **Bibliothèque GLB** (téléchargement URL /
  import local). **Objet en main façon Icarus** : dès
  qu'un objet de la palette est choisi, la souris est capturée et pivote la caméra, l'objet fantôme
  reste devant soi au centre de l'écran pendant qu'on vole avec WASD/Q/E ; clic gauche pose,
  clic droit/Échap repose l'objet et rend le curseur. **Taille** : échelle par défaut normalisée
  par type (maisons `classic_*` ~8,5 m, arbres/palmiers ~6,5–8 m, table ×2,4, bus ×1,65, herbe
  ×1,3, etc.), molette = taille (±10 %), T/G ±10 %, curseur « Taille » 0,1–8× dans le panneau
  (objet en main ou sélectionné) ; modèles recentrés sur leur empreinte avec le pied à y=0
  (corrige les bus/ambulances enterrés). Sélection/glisser-déposer, R pivoter 15°, C ou Ctrl+D
  copier, Suppr supprimer, flèches décaler 1 m, PgUp/PgDn ±0,5 m, Ctrl+Z annuler.
  **Sortie** : `F8` (ou bouton « Quitter », ou `Échap` quand rien n'est en main/sélectionné)
  rend la souris et relance le jeu.
  Les objets placés sont des scènes GLB indépendantes (collision boîte
  automatique) ajoutées à la couche `EditedObjects` et **sauvegardées automatiquement** dans
  `user://sable_editor_layout.json` (rechargées au démarrage ; réutilisables pour intégrer les
  retouches au générateur/bake). Panneau **Bibliothèque GLB** à droite : téléchargement direct par
  URL `.glb` (HTTPRequest, vérification magie `glTF`, stockage `user://sable_library/` + index
  `library.json`), import d'un chemin local, ouverture du dossier, actualisation ; les GLB externes
  sont chargés à la volée via `GLTFDocument` (sans réimport éditeur) et apparaissent dans la
  catégorie « Bibliothèque GLB (téléchargés) ». Les bâtiments/POI générés restent la base non
  destructive ; l'éditeur agit par-dessus (ajout/déplacement/suppression/copie d'objets de la couche).
- **Repères de localisation** : chaque bâtiment porte une étiquette billboard au-dessus du toit
  (`HOT-03`, `ECO-12`…), le HUD affiche en permanence `X / Z · CH x_z · POI proche` (visible sur
  les captures pour cibler les corrections) et **F9** affiche une grille au sol tous les 50 m avec
  coordonnées X,Z tous les 100 m. La frontière de la zone de combat (rayon 455) est matérialisée
  par un anneau de pointillés rouges émissifs qui épouse le relief.
- **Lancement** : lobby → carte **SABLE II** (sous la carte ENTRAÎNEMENT, focus initial
  inchangé) → `loading.tscn` (`GameSettings.pending_map_id`) → `arena.gd` (`map_id = "sable"`,
  `Sable2Builder`, spawn hôtel, streaming dans `_physics_process`, alerte hors zone,
  stations/coffres interactifs). Le terrain d'entraînement 96 × 96 reste le banc d'essai FPS
  (`arena.tscn -- --smoke` inchangé).
- **Reste à raccorder (items 38/42/46)** : boucle Battle Royale complète (avion/parachute,
  60 bots, zone de gaz runtime, butin/armes au sol).

## Modèles 3D Vinish.dev (CC BY 4.0)

Toute la bibliothèque 3D tierce du jeu utilise désormais **Vinish.dev** (CC BY 4.0, crédit
obligatoire — voir `ASSETS_CREDITS.md`, `CREDITS_ALL.txt`, `PLAN_MIGRATION_VINISH.md` et
`data/vinish_assets.json`). Lien de soutien à l'auteur : https://vinish.dev/free-3d-models/
(bouton « Soutenir Vinish.dev » dans le lobby et le mode Création F8). Quaternius (CC0) n'est
plus conservé dans le dépôt (documenté comme bibliothèque CC0 de secours seulement).
Les anciens GLB Quaternius/Innerscene (`assets/models/env/`) et les 12 packs low-poly Sable II
ont été supprimés le 02/01/2027. Sable II utilise 60 modèles **premium** Vinish
(`assets/models/vinish/premium-*` : scene LOD2 extraite, decor/particules retires, palette +
decimation gltfpack, credit `, modifie`) — arbres/plantes/rochers, vehicules, mobilier urbain,
campement, village/boutiques, tech/industrie — et 6 sets PBR de sol (`assets/textures/vinish/sable/`).

Ressources Vinish.dev : la veille est dans [`RESSOURCES_VINISH.md`](RESSOURCES_VINISH.md) ; les
packs **premium** retenus pour Sable II sont vendorisés dans `assets/models/vinish/premium-*`
(voir ci-dessus).

## Viewmodel hybride (passe dédiée, arme seule, placement simple)

Le viewmodel est rendu dans une **passe dédiée** : un `SubViewport` transparent avec sa propre caméra (calque 2, FOV 64° en hip / 44° en ADS), superposé au monde (calque 1) et sous le HUD. Le monde peut donc zoomer en ADS sans déformer l'arme.

**Pas de mains ni de bras visibles** : l'arme seule est placée avec les gabarits historiques par famille (`_view_preset(cat)` : rifle, smg, shotgun, sniper, pistol) et le FOV viewmodel 72° en hip / FOV ADS de l'arme en visée. **Aucune découpe géométrique en ADS** : les armes ne sont plus coupées (fini le bois « transparent »). Les armes de main utilisent les modèles pré-Vinish restaurés (`assets/models/weapons/q-guns50-*.glb`) avec leur rendu d'origine (`styleGun50` : bois brun sombre, aciers noirs mats, éclairage dédié clé + contre-jour dans un **monde isolé** de SubViewport — plus de lumière plate ni de fuite sur le décor) et les **données pré-Vinish** (noms, descriptions FR/EN, stats et sons par arme de `weapons.json`) ; les GLB Vinish restent utilisés pour les grenades, accessoires et le décor. **Viseur holographique** (`holographic-sight.glb`) monté automatiquement sur les 26 armes sans lunette (placement par lancer vertical sur les triangles du dessus de l'arme, verre translucide, réticule rouge) ; l'ADS s'aligne sur le centre exact du réticule ; les armes à lunette gardent le scope HUD. Le **lobby** (aperçu d'arme, fiches loadout/boutique et armes posées sur le plateau du casier) affiche aussi le viseur et conserve les matériaux d'origine des armes.

**Placement simple de l'arme (tuner F6 en arène)** : `H` bascule hip/ADS ; clic gauche + glisser déplace l'arme (gauche/droite + haut/bas), molette ou `PgUp/PgDn` avance/recule (z), flèches = gauche/droite + haut/bas, clic droit + glisser = rotation (`Ctrl` = roulis), `[` `]` = échelle, `R` = réinitialiser, `F7` sauvegarde, `F5` recharge. Chaque mode (hip / ADS) a son propre réglage par arme dans `data/viewmodel_tuning.json` (`weapon_offset`, `weapon_pitch/yaw/roll_deg`, `weapon_scale` ; `sight_offset`, `ads_sight_z`, `ads_fov` restent acceptés en ADS pour le placement auto de la visée). Aucun réglage de placement des mains/bras n'existe plus.

Le **DevLab** a été supprimé : le splash ouvre de nouveau le menu principal (`scenes/main_menu.tscn`), puis le lobby/terrain d'entraînement normal.

## Banque de modèles GLB CC0 — Innerscene (supprimée)

La documentation [`GLB_LIBRARY_INNERSCENE.md`](GLB_LIBRARY_INNERSCENE.md) est conservée comme
archive, mais les 32 modèles Innerscene et les 229 modèles Quaternius de `assets/models/env/`
ont été supprimés le 02/01/2027 (remplacés par les modèles premium Vinish.dev ; voir
`ASSETS_CREDITS.md`). Outil de compression des textures GLB : `godot/tools/compress_glb.py`.
