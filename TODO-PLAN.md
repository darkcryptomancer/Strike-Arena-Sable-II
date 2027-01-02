# TODO — Plan de travail Godot (portage de DUSKDROP — LAST OPS PROTOCOL)

Fichier reformulé le 31/12/2026 à partir de `ZZZZ-TODO`, pour le **portage Godot 4.8**
(`godot/`). Il ne contient **que les items à faire**, triés par faisabilité, reformulés
et dédoublonnés. L'historique détaillé (références de fichiers web, captures,
compte-rendus de tests) reste dans `ZZZZ-TODO` — voir l'annexe « Historique détaillé ».

> **Portage Godot.** Le jeu web (Three.js / `index.html` / `serve.py`) est **gelé** :
> il ne sert plus que de **référence** (gameplay, valeurs, assets). Seul `godot/`
> évolue désormais. Tous les items ci-dessous sont donc formulés en termes Godot :
> GDScript, scènes `.tscn` construites en code, `res://` pour les ressources,
> `user://` pour les données joueur, autoload `Game`, `CharacterBody3D`,
> `AudioStreamPlayer3D`, `InputMap`, `TranslationServer`, `SubViewport`, etc.
> Aucun item ne demande de modifier `js/`, `css/`, `vendor/`, `index.html`,
> `serve.py` ni `LANCER_LE_JEU.bat`.

## Périmètre et conventions Godot

- **Projet actif** : `godot/` — Godot 4.8, renderer `gl_compatibility`, 1280×720
  (`canvas_items` / `expand`), 60 Hz physique, autoload `Game`
  (`godot/scripts/autoload/game.gd`), scène principale `scenes/main_menu.tscn`.
- **Langue par défaut** : **l'anglais (EN)** est la langue par défaut du jeu ; le français
  (FR) reste disponible en second (item 8 : `TranslationServer.set_locale("en")` au boot,
  choix de langue dans les Paramètres, FR sélectionnable).
- **Version** (ajout utilisateur) : `godot/VERSION` (SemVer, source de vérité, synchronisé
  avec `application/config/version` de `project.godot`) est affiché sur la première page
  avec le copyright XYNTARO ARCADE. **Incrémenter à chaque update selon le travail fait**
  avec `python godot/tools/bump_version.py [patch|minor|major] "note"` (patch =
  correctifs/ajustements, minor = nouveau bloc de fonctionnalités, major = refonte/jalon) ;
  l'outil met à jour `VERSION`, `project.godot` et `godot/CHANGELOG.md`.
- **Plan chronologique de référence** : `godot/PLAN_MIGRATION.md`
  (Phases 0 et 1 terminées : socle, terrain d'entraînement Sable 96 × 96 m, joueur FPS,
  HUD/radar/tacmap, boutique d'entraînement 41 armes, page de chargement, menu minimal).
  Ce fichier-ci est la **liste des tâches** ; `PLAN_MIGRATION.md` donne l'ordre des phases.
- **Cible de jeu (31/12/2026)** : BR solo à **60 bots** (Duo : 25 binômes), cartes denses
  de **1 000–1 200 m** avec décor lointain non jouable, action garantie par un directeur
  de combat et une IA à 3 paliers (items 38, 46, 48) ; l'arène d'entraînement 96 × 96
  reste le banc d'essai FPS.
- **Banque GLB externe** : pour le décor, les props et les véhicules des cartes, piocher
  dans la banque CC0 Innerscene (`godot/GLB_LIBRARY_INNERSCENE.md`,
  https://www.innerscene.com/tools/library/3d-parts/format/glb), recompresser via
  `godot/tools/compress_glb.py` et ajouter colliders/placement (items 37/46).
**Correspondance blocs → phases :**

| Bloc TODO | Items | Phase(s) `godot/PLAN_MIGRATION.md` |
|---|---|---|
| N0 — Fondations | 1–10 | Phase 2, transverse |
| N1 — Gameplay bloquant | 11–18, 48 | Phases 3–4 |
| N2 — Boucle de combat | 19–27, 45 | Phases 4–5 |
| N3 — Économie & progression | 28–33 | Phase 6 |
| N4 — Contenu & modes | 35–40, 46 | Phases 3, 4, 5, 6 |
| N5 — Polish & confort | 41–44, 47 | Transverse, après phase 5 |

- **Chemins** : `godot/data/` = données JSON, `godot/assets/` = assets (copie de la
  référence web), `godot/scripts/` = code, `godot/tests/` = tests headless (`-s`),
  `godot/tools/` = outils de build/conversion. Dans le code Godot, écrire `res://...`.
- **Référence web** : quand un item cite un comportement du web (constante, formule,
  enchaînement), la source reste `js/...` mais **la cible est Godot** ; on ne modifie
  jamais le fichier web.
- **Validation** : chaque incrément doit laisser verts les tests Godot existants
  (`arena.tscn -- --smoke`, `tests/smoke_menu.gd`, `tests/smoke_loading.gd`) et ajouter
  un test headless dédié dans `godot/tests/` quand c'est possible.

## Légende
- **[x]** — déjà fait et validé (voir l'historique dans `ZZZZ-TODO`)
- **[ ]** — à faire
- **[~]** — en cours / à valider avant de commiter

## Niveaux de faisabilité
| Niveau | Désignation | Critère |
|---|---|---|
| **N0** | Fondations | Petit code GDScript, impact global, débloque tout le reste |
| **N1** | Gameplay bloquant | Le jeu est injouable sans ça |
| **N2** | Boucle de combat | Améliore le match, pas bloquant |
| **N3** | Économie & progression | Gros volume d'UI/scènes, valeur visible |
| **N4** | Contenu & modes | Dépend de N0/N1, gros volume d'assets et de code de carte |
| **N5** | Polish & confort | À faire avec les ressources restantes |

## Règle de tri utilisée
1. d'abord ce qui débloque le reste (données JSON, décision de bake, audio, import) ;
2. ensuite ce qui rend le jeu jouable sans bug (collisions, échelles, largage, bots) ;
3. ensuite la boucle de combat (HUD combat, armes, animations, gadgets) ;
4. ensuite l'économie et la progression (lobby, boutique, profil, passe) ;
5. enfin le contenu, les autres cartes et le polish.

---

# N0 — Fondations (à faire en premier)

## [~] 1. Unifier les données du jeu en JSON par catégorie
**Godot (transverse, dès la phase 2).** Sortir les données aujourd'hui codées en dur en
GDScript (`GameSettings.GAME`, `DROP_CONFIG`, `ZONE_CONFIG`, `TRAINING_CATALOG`,
`SABLE_ARENA`, `KEY_BINDINGS` dans `godot/scripts/core/game_settings.gd`) vers des
fichiers JSON par catégorie dans `godot/data/` : `weapons.json`, `attachments.json`,
`skins.json` (skins/camos/réticules/cartes de visite), `audio.json` (registre SFX),
`maps.json`, `loot.json`, `gameplay.json`. Un autoload/loader (ex. `GameData`) lit et
valide ces fichiers au boot, puis `GameSettings` et les écrans s'y abonnent. Leur format
de référence est déjà `godot/assets/sfx/VOICES/manifest.json`. Chemins de modèles
(`res://assets/models/weapons/*.glb`) et de sons (`res://assets/sfx/...ogg`) stockés
dans les JSON. Chaque écran, la boutique, les tests et les bots ne dépendent plus des
constantes GDScript. `maps.json` porte le budget de carte (dimensions, zone utile, POI
avec rayon, poids de butin et références des props GLB — banque Innerscene/Quaternius —,
trajectoires d'avion, phases de zone, chunks) et
`gameplay.json` les réglages de rythme (60 bots solo, 25 binômes Duo, courbe de
survivants, plafond de kills hors écran, paliers de simulation — item 48).
**État (31/12/2026) :** étape 1 faite — `godot/data/{weapons,audio,gameplay}.json` +
`GameData` (`scripts/core/game_data.gd`, cache statique, schémas dans `data/README.md`) ;
`GameSettings` garde son API (`GAME`, `DROP_CONFIG`, `ZONE_CONFIG`, `PLAYER_MAX_HEALTH`,
`VIEW_FOV`, `weapons()`, `weapon_ids()`, `silenced_sound_for()`) ; `WEAPON_M4A1` (doublon)
et constantes 4v4 de `GAME` supprimés ; appelants (joueur, arène, boutique, menu, warmup)
migrés ; tests `test_data.gd` et `test_audio_registry.gd` verts. Reste : `attachments.json`,
`skins.json`, `loot.json`, `maps.json` (budget de carte/POI/trajectoires/phases),
`SABLE_ARENA`, `KEY_BINDINGS` (items 7 / phase 3), et compléter `gameplay.json` avec les
réglages du directeur de combat (60 bots, courbe des vivants, paliers — item 48).

## [x] 2. Décider du bake (ou pas) en Godot, puis le rendre simple
**Godot (phase 2/3).** `ArenaBuilder` construit la carte en code à chaque chargement et
fusionne déjà les maillages statiques par matériau (`_merge_static_meshes`) derrière la
page de chargement. Trancher entre : **(A)** génération à l'exécution comme aujourd'hui
(simple, aucun cache, coût au chargement) ; **(B)** pré-cuisson par un outil headless
(`godot/tools/bake_map.gd`, `PackedScene.pack()` + `ResourceSaver.save()`) produisant
scène/mesh fusionnés, colliders, `NavigationMesh`/graphe AStar et matériaux dans
`res://maps/baked/` (livré avec l'export, en lecture seule) ou `user://cache/maps/`
(inscriptible, indexé par hash du source de la carte), rechargé via
`ResourceLoader.load_threaded_request` avec progression dans la page de chargement.
Décider aussi quand rebaker (à chaque modif de carte) et comment invalider le cache.
Décision à prendre avant d'investir dans les items 11, 12, 14, 36, 37 et 42.
**Fait (31/12/2026) — option B retenue (pré-cuit par outil headless) :** le générateur
GDScript reste la source de vérité ; `tools/bake_map.gd` construit l'arène Sable 96 × 96,
fige `res://maps/baked/sable_training.scn` (1,16 Mo ; sous-scènes GLB conservées en
instances pour éviter les fuites de sous-ressources) et sérialise les liaisons
d'exécution (portes, vitres, cibles, destructibles, affiches, lampes, coffres, méta) en
chemins de nœuds. Hash `BAKE_VERSION` + sources (`ArenaBuilder.compute_bake_source_hash`)
vérifié au chargement ; en cas de bake absent/obsolète, repli automatique sur la
génération à la volée. `loading_screen.gd` charge le bake en thread
(`ResourceLoader.load_threaded_request`) avec progression, transmet la scène à
`arena.gd` (`using_baked_scene`). Rebranchement complet de l'API (`build_sable`,
surfaces de colliders via méta par forme, coffres `LootChest.rebind_tree`, matériaux de
cible/affiches réutilisés depuis les nœuds). Recyclage étendu (zéro allocation par
événement) : trous de cibles pré-créés, pools de 36 douilles / 64 impacts / 6 chiffres de
dégâts en plus des débris (120), éclats (16), poussière (72) ; sorties propres sans
fuite (flux OGG libérés + délai audio dans les tests). Test dédié :
`godot/tests/test_bake.gd` (bake valide, parité générateur, pools recyclés sans nouveau
nœud) ; `arena.tscn -- --smoke` passe sur la carte pré-cuite (`pré-cuite=true`) et
`smoke_loading.gd` vérifie le chargement threadé. Export : le `.scn` est une ressource
(incluse automatiquement) ; les `.json` restent soumis au filtre `*.json`. Pour les
grandes cartes (item 46), étendre le bake en chunks de 128–200 m
(`res://maps/baked/<carte>/chunk_x_y.scn`) chargés en 3×3 autour du joueur ; l'arène
96 × 96 reste un `.scn` unique.

## [x] 3. Migrer les sons : tout en OGG, rangés par sous-dossier
**Godot (phase 2).** `godot/assets/` est déjà presque intégralement en `.ogg`
(163 fichiers). Reste à convertir le dernier WAV, `godot/assets/music/military_training_ground_ambient.wav`
→ `.ogg` (boucle activée sur `AudioStreamOggVorbis.loop` ou boucle d'import, référence
`ARENA_MUSIC` dans `godot/scripts/game/arena.gd` mise à jour), puis vérifier qu'aucun
`.wav`/`.mp3` ne subsiste sous `res://`. Ranger `godot/assets/sfx/` en sous-dossiers par
catégorie (`weapons/`, `objects/`, `voices/`/`VOICES/`, `ambience/`, `ui/`, `pickups/`),
mettre à jour le registre `audio.json` (item 1) et les chemins codés en dur
(`player.gd`, `arena.gd`, `game_settings.gd`). Les fichiers obsolètes sortent de
`godot/` (archivage hors `res://`, car Godot importe tout ce qui est sous `res://`) —
jamais de suppression définitive sans validation. Définir les bus audio Godot
(`Master`, `Music`, `SFX`, `UI`, `Voice`, `Ambient`) dans un `default_bus_layout.tres`.
**Fait (31/12/2026) :** `military_training_ground_ambient.wav` → `.ogg` (30 s, boucle via
`audio.json`), WAV supprimé ; 97 SFX déplacés dans `assets/sfx/{weapons,impacts,movement,
characters,objects,ambience,ui}/` (noms ASCII, ids `snake_case`), `VOICES/{FR,EN}/` conservé ;
`data/audio.json` (178 entrées : chemins, bus, catégorie, boucle) ; bus dans
`default_bus_layout.tres` et affectés via `GameData.apply_bus()` (joueur, arène, menu) ;
plus aucun `.wav`/`.mp3` sous `res://assets` (vérifié par `test_audio_registry.gd`).

## [ ] 4. Images : tout en WebP + presets d'import Godot
**Godot (phase 2).** Godot 4 lit nativement WebP, PNG et JPG. `godot/assets/` contient
déjà 108 `.webp`, mais aussi 43 `.jpg`, 42 `.png`, 3 `.jpeg` et 1 `.gif` : convertir en
`.webp` les textures lourdes (sols, façades, skins, aperçus, fonds, vignettes), garder
PNG (ou WebP sans perte) pour l'UI avec alpha, les icônes (`icon.png`/`icon.ico`) et les
petites textures pixel. Le GIF de mort Manga (`godot/assets/video/bot_death_manga_skin.gif`)
n'est pas exploitable tel quel par Godot : le convertir en planche `SpriteFrames`
(`AnimatedSprite3D`/`TextureRect`) ou en `.ogv` (voir items 23 et check M4). Régler les
presets d'import Godot par dossier (sans éditer les `.import` à la main) : sans perte
pour l'UI, compression VRAM pour la 3D, mipmaps + filtrage anisotrope pour les textures
3D, `loop` pour les fonds animés. Script de conversion batch possible dans `godot/tools/`.

## [ ] 5. Trouver des SFX libres et corrélés aux armes / objets
**Godot (phase 2/4).** Recherche de sons gratuits/libres (CC0 ou licence compatible),
catégorisés par arme / objet / action, déposés dans `godot/assets/sfx/<catégorie>/`,
déclarés dans `audio.json` (item 1) avec leur source et crédit dans `ASSETS_CREDITS.md`.
Remplacer les sons actuels qui ne correspondent pas assez (voir aussi item 10). Si les
sons libres ne conviennent pas, conserver les sons fournis (décision item 43).

## [~] 6. Qualité de rendu et fluidité générale (Godot)
**Godot (phase 2/6).** Écran Paramètres Godot (navigable manette, `ui_*`) : mode
fenêtré/plein écran (`DisplayServer.window_set_mode`), échelle de rendu 3D
(`get_viewport().scaling_3d_scale`, sans flouter l'UI), MSAA 3D (`msaa_3d`), filtrage
anisotrope, taille/qualité des ombres directionnelles, distance d'ombre, qualité des
textures ; persistance dans `user://settings.cfg` (`ConfigFile`). Hors menu / lobby,
plafonner le rendu : `get_viewport().disable_3d = true` ou monde de jeu non monté quand
un menu plein écran est affiché ; aperçu 3D du lobby dans un `SubViewport` limité à
~30 i/s et arrêté hors lobby. Rester dans les limites du renderer `gl_compatibility`.
**État (31/12/2026) :** `SettingsPanel` organisé en 3 onglets navigables manette
(ui_* / A / B) dans la pause du terrain d'entraînement — **CONTRÔLES** (sensibilité souris,
sensibilité manette, zones mortes des sticks gauche/droit, appliqués en direct au joueur),
**AFFICHAGE** (fenêtré/plein écran, échelle de rendu 3D, MSAA 3D, filtrage anisotrope,
taille/qualité/distance des ombres directionnelles, qualité des textures, compatibles
`gl_compatibility`) et **AUDIO** (volumes par bus Music/SFX/UI/Voice/Ambient via
`AudioServer`, coupure générale). `UserSettings` étendu aux sections `[display]` et `[audio]`
de `user://settings.cfg` (bornes/défauts, `apply_display()` / `apply_audio()` au chargement
via l'autoload `Game` et à l'ouverture de l'arène) ; `test_settings.gd` et le smoke arène
(onglets, navigation manette complète, application en direct, persistance après
rechargement) validés. Reste à faire dans cet item : plafonner le rendu hors partie / aperçu
3D du lobby limité (à traiter avec le menu/lobby).

## [x] 7. Reconfiguration clavier / manette (Godot InputMap)
**Godot (phase 6, base déjà posée).** Les entrées sont déjà enregistrées en code par
`GameSettings.register_inputs()` (touches physiques AZERTY/QWERTY, manette `device = -1`).
Ajouter un écran de remap : liste des actions (déplacement, sprint, course tactique,
accroupi/glissade, saut, tir, visée, rechargement, interaction, changement d'arme,
score/menu, tableau des scores, carte tactique, pause), capture d'un événement
(`InputEventKey` avec `physical_keycode`, `InputEventMouseButton`,
`InputEventJoypadButton`, `InputEventJoypadMotion`), réécriture via
`InputMap.action_erase_events()` / `add_event()`, détection de conflits, bouton
« réinitialiser », sauvegarde dans `user://settings.cfg` (ou `keybinds.json`), réapplication
au boot après `register_inputs()`. Les actions `ui_*` de navigation des menus restent fixes.
**Fait (31/12/2026) :** `KeybindSettings` (`godot/scripts/core/keybind_settings.gd`) — 21 actions remappables
(déplacement, sprint, course tactique, marche tactique, accroupi/glissade clavier + bascule manette, saut,
tir, visée, rechargement, interaction, armes 1/2/suivante/précédente, tableau des scores, carte tactique,
pause), emplacements `kb` (touche `physical_keycode` / `InputEventMouseButton`) et `pad`
(`InputEventJoypadButton` / `InputEventJoypadMotion`, `device = -1`) ; capture dans l'onglet **TOUCHES** de
`SettingsPanel` (A/clic → événement suivant, B / Échap annule, conflits refusés avec message, emplacement
non supporté signalé, réécriture `InputMap.action_erase_events()` / `action_add_event()`, bouton
RÉINITIALISER, sauvegarde section `[keybinds]` de `user://settings.cfg`, réapplication au boot après
`register_inputs()` dans l'autoload `Game` et les scènes ; `ui_*` inchangées ; double-tap Sprint suit
l'action `sprint`). Tests : `godot/tests/test_keybinds.gd` + smoke arène (navigation manette onglet TOUCHES,
capture, annulation B).

## [~] 8. Traductions FR / EN des panneaux de bâtiments (Godot)
**Godot (phase 2/6).** Mettre en place la localisation Godot : `godot/localization/strings.csv`
(ou `.po`) importé en ressources `Translation` et déclaré dans
`project.godot` (`internationalization/locale/translations`), bascule
`TranslationServer.set_locale("fr" / "en")`. Remplacer les textes en dur par `tr("CLE")` :
panneaux de bâtiments (si texte 3D `Label3D`, utiliser `tr()` ; si texture générée,
la régénérer au changement de langue), HUD, noms/descriptions d'objets et d'armes
(clés de traduction dans `weapons.json`), menus. **EN (anglais) par défaut**, FR en second :
la langue par défaut du jeu est l'anglais, appliquée au boot (`TranslationServer.set_locale("en")`),
le français restant sélectionnable dans les Paramètres et mémorisé dans `user://settings.cfg`.
`TRADUCTIONS.md` reste la référence des libellés.
**État (31/12/2026) :** socle en place — `godot/localization/strings.csv` importé en
`strings.en.translation` / `strings.fr.translation` (project.godot, fallback `en`),
langue section `[general]` de `user://settings.cfg` (EN par défaut, FR sélectionnable dans
l'onglet LANGUE des Paramètres, appliquée au boot par `Game` et en direct via
`UserSettings.apply_language()` + `language_changed`). Écrans traduits et retraduits en
direct : menu principal, chargement, pause, Paramètres, HUD, boutique d'entraînement, carte
tactique. Reste : textes 3D des panneaux de bâtiments (déjà en anglais dans le décor),
champs `desc`/`weapon_class` de `weapons.json` et autres données JSON à passer par des clés
`tr()`, autres écrans (fin de mission, lobby) à venir.

## [ ] 9. Sons des bots : proximité et spatialisation (AudioStreamPlayer3D)
**Godot (phase 4).** Remplacer la spatialisation manuelle web (`_computeSpatial`,
`StereoPannerNode`) par des `AudioStreamPlayer3D` (poolés, positionnés sur le bot ou
l'événement) : audit du joueur = caméra active, `unit_size`/`max_distance`/
`attenuation_model` réglés pour approcher la courbe web (gain `(1 - dist/maxDist)^1.55`,
coupure sous 0,03), `panning_strength` pour un panoramique stéréo marqué (±0,95), bus
`SFX`/`Ambient`. Portées de référence : pas 22 m, rechargement/plaque/réanimation 24 m,
échelle/glissade/caisse 28 m, cri de mort 42 m, parachute 55 m, impact balle 70 m, tirs
75 m (95 m sniper). Les sons du joueur restent centrés à plein volume
(`AudioStreamPlayer` non spatialisé). Vérifier aussi que les joueurs/bots ne créent pas
de son quand ils sont hors portée.

## [~] 10. Vérifier que tous les SFX sont bien affectés (audit Godot)
**Godot (phase 2/4).** Test headless `godot/tests/test_audio_registry.gd` : chaque clé de
`godot/data/audio.json` pointe vers un fichier existant (`ResourceLoader.exists` et
chargement en `AudioStream`), aucun doublon d'identifiant ; chaque arme de `weapons.json`
résout un son de tir (+ version silencieuse) et un modèle `.glb` existant ; les armes à
sample dédié (6 fusils à pompe → `shotgun_pump.ogg` à 0,32 s, 6 snipers → `bolt_cock.ogg`
à 0,55 s) l'utilisent une seule fois ; les objets (portes, caisses, C4, changement
d'arme, ramassage) ont leur son ; rechargement revolver classé avec `reload_pistol`.
C'est le portage de l'audit web (item 34 de `ZZZZ-TODO`) côté Godot.
**État (31/12/2026) :** `tests/test_audio_registry.gd` en place et vert (178 sons déclarés,
aucun orphelin, aucun `.wav`/`.mp3`, 41 armes auditées tir + rechargement + silencieux +
modèle, 6 pompes → `shotgun_pump`, 6 snipers → `bolt_cock`, objets/impacts/déplacements
présents, 78 voix dont les annonces FR/EN des 4 cartes). Reste : sons dédiés « changement d'arme », « ramassage » et C4 à créer
et brancher quand ces systèmes arrivent (items 5, 25).

---

# N1 — Gameplay bloquant

## [ ] 11. Collisions : murs, toits, plafonds, objets (CharacterBody3D + layers)
**Godot (phase 3/4).** Le joueur et les bots sont des `CharacterBody3D` avec capsule et
`move_and_slide()` : les plafonds/linteaux doivent bloquer la montée (`is_on_ceiling()`,
remise à zéro de `velocity.y`, pas de téléport latéral). Définir dans `project.godot` les
couches physiques nommées (`layer_names/3d_physics/layer_N`) : monde, joueur, bots,
objets/portes, verre/destructibles, pickup/interactifs, hitbox, zones — et les masks
correspondants. Ajouter les `StaticBody3D` + `CollisionShape3D` manquants pour les objets
du décor : clims de toit, bancs (orientés), auvents, étals, parasols, troncs, châteaux
d'eau, toits de tour, avions (ailes/réacteurs/stabilisateur), rambardes, barreaux de
cellule. Dalles/plafonds/linteaux des bâtiments multi-étages. Pour la chute libre et le
parachute (vitesse élevée), sous-pas ou `move_and_collide` balayé pour éviter le
tunneling. Recaler les cartes concernées (bunker, rampes, lampadaire, spawn BR) lors du
portage des maps.
**Balles et murs (ajout utilisateur)** : les balles ne doivent pas passer à travers les murs
ni les obstacles — tirs hitscan et projectiles vérifient l'impact sur la couche monde avant
d'appliquer des dégâts (raycast / `move_and_collide` contre murs, cloisons, toits et props
solides, arrêt au premier obstacle, pas de pénétration à travers un mur même fin) ; test dédié
(mur épais + cloison fine + obstacle entre tireur et cible).

## [ ] 12. Montée / descente aux échelles et bâtiments multi-étages
**Godot (phase 3).** Étendre l'escalade déjà portée dans `player.gd` (4 échelles du
terrain d'entraînement) aux bâtiments visitables : RDC + 2 étages + toit (dalles à 0 /
4,45 / 8,9 m, toit 13,4 m, hauteur d'étage 4,2 m), trémies percées dans les dalles/toits
(colliders en plusieurs boîtes autour de l'ouverture), garde-corps, portes par niveau,
mobilier, butin aux étages. Escaliers intérieurs praticables : rampes collision
(`StaticBody3D` incliné) + marches visuelles, `floor_max_angle` et `floor_snap_length`
adaptés, ou logique de rampe explicite si nécessaire. Échelle extérieure montant au vrai
`roofY`, collée à la façade mesurée par raycast Godot
(`PhysicsRayQueryParameters3D` / `space_state.intersect_ray`). Navigation : maillage
`NavigationRegion3D`/`NavigationMesh` par étage ou graphe `AStar3D` avec liens entre
niveaux (`NavigationLink3D` ou état échelle manuel comme les bots web).

## [ ] 13. Chute, parachute et largage (Godot)
**Godot (phase 5).** State machine `avion → chute libre → voile → au sol`
(`DROP_CONFIG` déjà dans `GameSettings`) : altitude 190 m, vitesse avion 42 m/s, chute
libre 21–58 m/s, ouverture auto à 38 m ou manuelle dès 4 m, voile (chute 7,5, avant 13,
strafe 6). Altitude du sol sous **toute l'empreinte** du joueur par raycasts verticaux
(`intersect_ray` sur la couche monde) pour atterrir sur les toits sans les traverser ;
`is_on_floor()` recalculé à chaque tick pour que quitter un rebord/toit le repasse bien
à `false` ; dégâts de chute progressifs/létaux unifiés (`fall_safe_speed` 12,
`fall_lethal_speed` 25, `fall_damage_per_speed` 5,5, mort au-delà de 25 m/s) ; largage
sans latence (entrées traitées dans `_unhandled_input`/`_physics_process` avec
`Input.is_action_just_pressed`, pas de file d'entrées périmée) ; carte tactique
accessible dans l'avion et pendant le saut, avec la ligne de direction de l'avion
(`tacmap.gd`). Modèle d'avion `military-cargo-plane.glb` et hélices animées. Répartition
des 60 bots sur la trajectoire : 7 à 9 POI survolés, 3–4 bots par POI au largage, au
moins un POI contesté voisin du joueur pour un premier contact en 20–40 s ; orientation
en vol (rotation du modèle pendant chute/voile) — voir items 38 et 48.

## [ ] 14. Anti-blocage des bots (Godot)
**Godot (phase 4).** Bots en `CharacterBody3D` + navigation (`NavigationAgent3D` ou
`AStar3D`). En cas de collision, utiliser `get_slide_collision_count()` /
`get_slide_collision(i).get_normal()` pour glisser le long des faces, mémoriser le côté
tenu (anti-oscillation), sauter les murets bas (`test_move`/`ShapeCast3D`). Départ de
chemin toujours accessible (`NavigationServer3D.map_get_closest_point` ou test
d'accessibilité du nœud AStar), recalcul du chemin si la cible est injoignable, minuteur
anti-blocage qui inverse le côté puis vide le chemin. Validation headless : 60 bots
pendant 60 s sans bot figé (paliers chaud/tiède/froid de l'item 48).

## [ ] 15. Anti-blocage du joueur (Godot)
**Godot (phase 3/4).** Le joueur rebondit quand il est sur un toit et ne peut pas
avancer : `move_and_slide()` + `floor_snap_length` court et `floor_max_angle` 45° pour
quitter proprement un rebord. Détachement volontaire (Espace / A manette), mantle fluide
(réutiliser `_start_mantle` de `player.gd`), descente réparée depuis le vrai toit, aucun
cycle involontaire montée/descente (cooldown de ré-accrochage d'échelle).

## [ ] 16. Glissade crédible (bots + joueur)
**Godot (phase 3/4).** La glissade joueur existe déjà dans `player.gd` (durée 0,9 s,
cooldown, `Fast_tactical_slide.ogg`) : vérifier le cooldown anti-spam, le visuel penché
(roulis caméra/viewmodel), et que la fin de course ne ralentit pas excessivement.
Côté bots : déclenchement seulement sous le feu ou en retraite blessée, cooldown long
(6,5 s + aléa 0–3 s), même courbe de décélération, collision avec capsule accroupie
(hauteur ~1,26 m), pose penchée/abaissée, son de glissade en `AudioStreamPlayer3D`.

## [ ] 17. Course tactique temporaire (joueur + bots)
**Godot (phase 1/4).** La partie joueur est déjà portée (`player.gd` : 5 s, recharge
0,6/s, épuisement, relance manuelle, jauge HUD). Reste à faire côté Godot : les bots
(`tac_sprint_stamina`, `tac_sprint_exhausted`, `tac_sprint_active` — 5 s, recharge
0,6/s, redémarrage 2,5 s, ×1,34, uniquement navigation/fuite/poursuite/objectif),
l'arme relevée pendant la course (canon vers le haut, équilibre) via animation/Tween du
viewmodel, et les libellés de jauge HUD localisés via `tr()`.

## [ ] 18. IA des bots (Godot)
**Godot (phase 4).** Porter la logique `BotAI.js` en GDScript sur le framework de
l'item 14 : détection/LOS par raycast limitée à la portée de vue (pas d'agro global),
perception par bus d'événements sonores (item 48), priorité butin au largage, couverture,
fuite quand PV < 40 %, repli dans les bâtiments via la navigation, recherche d'arme,
visée avec animation de tir visible, et comportement qui évite de rester face à face
sans bouger (repositionnement, couverture, strafe). États animés par `AnimationTree`
(repos/marche/course/accroupi/tir/rechargement/glissade/mort, échelle), avec variantes
selon le palier de simulation (chaud/tiède/froid, item 48).
**Vision (ajout utilisateur)** : les bots ne voient pas derrière les obstacles, murs, véhicules,
caisses ou bâtiments — la détection d'une cible exige une ligne de vue dégagée (raycast LOS
sur la couche monde depuis les yeux jusqu'à la cible, aucun dégât/alerte si un mur ou un
obstacle coupe la ligne) ; seule la perception sonore (coups de feu, pas) peut donner une
position approximative, sans tir à travers les murs.

## [ ] 48. Directeur de combat et simulation à paliers (60 bots, action garantie)
**Godot (phase 4, avec les items 14/18/38/42/46).** Garantir une partie à 60 bots
rythmée et des cibles pour le joueur : premier contact 20–40 s après le largage, un
combat toutes les 45–75 s, aucun temps mort > 30–45 s, 8–12 kills joueur par partie.
- **3 paliers de simulation** : chaud < 120 m (vrais `CharacterBody3D` +
  `NavigationAgent3D`, tirs réels, 20–30 Hz, **8–12 bots chauds max** simultanément),
  tiède 120–300 m (déplacement simplifié sur maillage/POI, 5–10 Hz, combats abstraits
  sans balles réelles), froid > 300 m (jetons de données sur graphe `AStar3D` de POI,
  résolution toutes les 1–2 s). Passage de palier avec persistance d'état (PV, arme,
  butin, position) via pool de nœuds pré-créés réutilisés.
- **Directeur de combat** : courbe de survivants cible (60 → ~42 à 3 min, ~22 à 6 min,
  ~8 à 9 min, 2–3 en final) ; plafond de kills hors écran (0–1/min en début de partie,
  montée progressive en fin de zone) ; quota d'engagement (2–3 attaquants max sur le
  joueur, les autres en couverture/flanc) ; envoi de « chercheurs » vers les coups de feu
  ou la position du joueur après délai de grâce ; au largage, priorité butin pendant
  ~20–30 s et les bots n'ouvrent le feu entre eux que si le joueur est à portée
  (≤ 120 m) ou si le directeur autorise un duel hors écran ; kill feed contrôlé.
- **Perception** : LOS par raycast + bus d'événements sonores (position, rayon : tirs
  75–95 m) ; aucun bot ne « sait » où sont les autres au-delà de sa portée ni derrière un
  obstacle/mur (ajout utilisateur : pas de vision à travers les murs/obstacles) ; pas de
  réaction en chaîne à travers la carte.
- **Réglages JSON** (`gameplay.json`) : nombre de bots (60 solo / 25 binômes Duo), seuils
  et fréquences des paliers, courbe des vivants, plafonds hors écran, budget
  d'engagement, délais de grâce.
- **Validation** : simulation headless accélérée (ex. 10 parties) mesurant temps jusqu'au
  1er kill joueur, temps mort maximal, % de morts bots↔bots hors écran, courbe des
  vivants, temps CPU/FPS ; test dédié `godot/tests/test_pacing.gd` (check C9).

---

# N2 — Boucle de combat

## [ ] 19. Minimap : bots proches, direction, bulles
**Godot (phase 5).** Le radar 2D existe (`godot/scripts/ui/radar.gd`, dessin `_draw()`,
API `set_radar_bots` de `hud.gd`). Ajouter : points plus gros pour les bots proches
(distance horizontale, rayon quadratique 32 m + halo), flèche indiquant la direction de
l'ennemi le plus proche, et bulles/texte au-dessus des bots sans spammer (projection
`Camera3D.unproject_position` vers un `Label` HUD, ou `Label3D` billboard, avec cooldown
par bot). Même logique sur la carte tactique (`tacmap.gd`).

## [ ] 20. Indicateur de kill plus visuel
**Godot (phase 5).** La confirmation d'élimination existe (`show_kill_confirm` dans
`hud.gd`) : la rendre plus lisible au centre de l'écran (icône crâne/tête, variante tir
à la tête, `Tween` d'échelle/alpha, éventuellement son dédié sur le bus `UI`).

## [ ] 21. Mode visé et composants
**Godot (phase 4).** Réticule par arme (styles `default`/`dot`/`cross`/`circle`/`chevron`/
`holo` dessinés dans `crosshair.gd`, surcouche lunette `set_scoped` déjà dans `hud.gd`),
composants achetables dans `attachments.json` (silencieux, viseur laser, lunettes…)
attachés à des marqueurs `Node3D` des modèles d'armes (`godot/assets/models/weapons/*.glb`),
placement contrôlé et effets sonores/visuels (voir item 26).

## [ ] 22. Rechargement : animation et son par arme
**Godot (phase 4).** Animation de rechargement par famille (pistolet, revolver, SMG,
fusil, bullpup, pompe, sniper) via `AnimationPlayer` ou `Tween` sur le viewmodel
(bascule de l'arme, sortie/entrée du chargeur, culasse/pompe), son par famille depuis
`audio.json` (le M4A1 a déjà `reload_rifle.ogg`), visée à la manette conservée, et arme
relevée pendant la course tactique (item 17).

## [ ] 23. Animations crédibles (mort, élimination, couteau, réanimation)
**Godot (phase 4).** Personnages `godot/assets/models/characters/*.gltf` animés par
`AnimationPlayer`/`AnimationTree` : réanimation propre, réanimation mutuelle, coups de
couteau plus convaincants, séquence d'élimination (enchaînement, tir dans la tête…).
Effets de skin associés : mort Manga jouée une seule fois (planche `SpriteFrames` ou
`.ogv`, pas de boucle, nœud libéré après), faisceau/désintégration Cyberpunk, animation
Rétro Gaming, écran Élite Sniper — équivalents des effets web à recréer avec
`MeshInstance3D`/`CPUParticles3D`/`Tween`.

## [ ] 24. Bot / joueur à l'agonie
**Godot (phase 4).** État d'agonie de 10 s avec possibilité de suicide pour le joueur
(maintien G / B manette), correction de la position mi-corps (capsule et point au sol
corrects), réanimation crédible ; widget HUD `set_downed` déjà prêt. Prévoir la
réanimation mutuelle Duo (item 35).

## [ ] 25. Grenades et mines
**Godot (phase 4).** Grenade fumigène, grenade flash (modèle GLB), mines : projectiles
`RigidBody3D` ou balistique manuelle avec `move_and_collide`, minuteur, `Area3D`/raycast
de dégâts ; fumée via `CPUParticles3D` (ou `GPUParticles3D` selon le support
`gl_compatibility`) + voile/volume, flash via le voile HUD (`hud.gd`) et impulsion
lumineuse ; données et sons dans `weapons.json`/`loot.json`/`audio.json`.

## [ ] 26. Effets des composants
**Godot (phase 4).** Son et effet visuel des composants : silencieux (son atténué via
`SILENCED_SOUNDS` existant, éclair de bouche réduit — voir item 45), lampe (`SpotLight3D`
sur l'arme), viseur laser (faisceau fin `MeshInstance3D`/`ImmediateMesh` + point),
lunettes (FOV/surcouche), avec leur son. **Modificateurs de stats** : chaque composant modifiera les stats effectives de l'arme (recul `recoil_pitch`/`recoil_yaw`, dispersion, cadence, chargeur, temps de rechargement, portée, ADS, stabilité, etc.) via un bloc `modifiers` dans `attachments.json` ; calcul centralisé à partir des stats de base de `weapons.json` sans modifier le cache (formule, ops et bornage documentés dans `godot/data/README.md`, section « Évolution future : composants et stats dérivées »).

## [ ] 27. Carte de visite
**Godot (phase 6).** Faire de vraies images pour les cartes de visite (WebP), les ranger
dans `godot/assets/images/calling_cards/`, les déclarer dans `skins.json` et les afficher
dans le lobby/profil via `TextureRect`.

## [ ] 45. Refonte premium du muzzle des armes
**Godot (phase 4/5).** Remplacer l'éclair de bouche actuel, encore sommaire (`player.gd` :
deux quads additifs billboard « étoile » + « cœur » à textures procédurales
`ViewmodelExtras.make_flash_texture`, une `OmniLight3D` de 0,06 s, position calculée par
`_find_muzzle_local`), par un effet de bouche crédible et « premium » :
- flash multi-couches par famille d'arme (pistolet, revolver, SMG, fusil, bullpup, pompe,
  sniper) : cœur chaud, pétales/flamme orientés le long du canon, cône avant, halo additif,
  variation aléatoire de rotation/échelle/durée (0,04–0,08 s) ;
- position exacte au bout du canon : marqueur `Muzzle` du `.glb` quand il existe, sinon
  `_find_muzzle_local` ; taille du flash et du cône adaptée à l'arme ;
- lumière dynamique brève (`OmniLight3D` teintée, sans ombre, énergie réglée pour
  `gl_compatibility`), fumée/étincelles réutilisant les pools recyclés existants
  (poussière/impacts) — zéro allocation de nœud ou de matériau par tir ;
- variantes : flash réduit avec silencieux (item 26), flash des bots visible à distance
  (items 9/18), son `shoot_sfx` conservé et synchronisé ;
- vérifier en vue hanche et ADS sur toutes les armes, 60 fps, aucun pic de nœuds
  (`test_bake.gd`/test dédié) et rendu identique en 720p→1440p.

---

# N3 — Économie & progression

## [~] 28. Loadout façon Warzone
**État (31/12/2026) :** onglet ARMES & LOADOUTS du lobby fonctionnel — 5 loadouts persistés dans
`ProfileStore` (`PROFILE_VERSION` 2, `get_loadout`/`set_loadout_weapon`/`update_loadout`/
`set_active_loadout`, déblocage par niveau, snipers en secondaire), cartes principale/secondaire/
létal/tactique/plaques/perk, sélecteur en grille, carte LOADOUT ACTIF du lobby et application au
joueur au lancement de l'entraînement. Reste : aperçu 3D de l'arme (`SubViewport`), onglets
COMPOSANTS/CAMOS et skins, coût de changement de loadout/fusée.
**Godot (phase 6).** UI Godot du loadout : 5 slots, collection d'armes à pimper, choix
des armes, aperçu 3D interactif dans un `SubViewportContainer`/`SubViewport` (monde
dédié, caméra, lumières, modèle `godot/assets/models/weapons/*.glb`, rotation/zoom
souris et stick droit, double-clic reset), onglets COMPOSANTS / CAMOS, bouton CHANGER
ou emplacement vide, switcher de loadout avec débit de 2 500 $ et lancement de la fusée
(Échap/B/Retour ferme sans débiter). Données dans `weapons.json`/`attachments.json`/
`skins.json`.

## [ ] 29. Écran de fin de mission dynamique
**Godot (phase 5/6).** Écran de fin en `Control` : stats par mode, barre d'XP animée par
`Tween` (avec paliers de niveau et spinner), argent gagné, arme utilisée, composants
débloqués ; scène de victoire Top 1 (solo et Duo) : personnage jouant le clip `Victory`
(`AnimationPlayer`), caméra anti-occlusion par raycast (`intersect_ray`), confettis
`CPUParticles3D`, musique `menu_theme.ogg` et foule `victory_crowd.ogg` sur le bus
`Music`.

## [ ] 30. Boutique et profils
**Godot (phase 6).** Opérateurs à acheter (sauf celui de base), cartes de visite, HUD
Duo en bas à droite (pseudo, vie, plaques), profil détaillé. Persistance
`user://profile.json` (`FileAccess` + `JSON`) avec numéro de version et migration ;
équivalent de `profile.js` (crédits, XP, inventaire, loadouts, camos, réglages). Profils
admin/code d'accès : outil de test uniquement (item 44).
**Plusieurs profils sauvegardés en dur** (ajout utilisateur) : gérer une collection de
profils persistants plutôt qu'un seul (ex. `user://profiles.json` index des profils +
`user://profiles/<id>.json` par profil, ou un fichier unique versionné), avec profil
actif mémorisé et rechargé au boot via l'autoload `Game`, création / sélection /
renommage / suppression (sans écraser les autres profils), chaque profil gardant son
propre état (crédits, XP, inventaire, loadouts, camos, réglages). Test headless dédié
(sauvegarde/relecture de plusieurs profils isolés dans `user://`, changement de profil
actif, migration de version).
**État (31/12/2026) — multi-profils (ajout utilisateur) fait :** `ProfileStore`
(`godot/scripts/core/profile_store.gd`) gère `user://profiles.json` (index + profil actif)
et `user://profiles/<id>.json` (document versionné par profil, données par défaut
crédits/XP/niveau/inventaire/loadouts/camos/skins/stats/réglages). API : création,
sélection (`switch_profile`), renommage, suppression sans écraser les autres (si l'actif
est supprimé → suivant ; si c'est le dernier → profil par défaut recréé), `get_value`/
`set_value`/`save_active`, import de l'ancien `user://profile.json`, migration v0 → v1,
récupération d'index/fichier corrompu ; profil actif rechargé au boot par l'autoload
`Game`. Test `tests/test_profiles.gd` vert. Reste : UI de sélection des profils (lobby),
et le reste de l'item 30 (boutique, opérateurs, loadout, cartes de visite).

## [ ] 31. Boosts (2X XP, seconde vie)
**Godot (phase 6).** Achat d'un boost 2X XP et d'une seconde vie, consommation depuis le
profil, bannières en fin de partie et effet en match (seconde vie) côté Godot.

## [ ] 32. Pass de combat / contrats
**Godot (phase 6).** Un seul pass de combat, assez grand, basé sur l'expérience, avec
contrats ; données JSON (`progression.json`/`contracts.json`), UI Godot dans le lobby,
progression sauvegardée dans `user://profile.json`.

## [ ] 33. Système d'atouts (perks)
**Godot (phase 6).** Perks de base dans l'esprit Warzone (équivalents web : vitalité,
munitions, discrétion), données dans `weapons.json`/`perks.json`, effets appliqués aux
stats du joueur, sélection dans le loadout.

---

# N4 — Contenu & modes

## [ ] 35. Coéquipier Duo
**Godot (phase 4/5).** Bot coéquipier qui suit en formation et reste visible (marqueur
chevron via HUD projeté ou `Label3D` billboard, visible à travers les murs), largage de
loadout personnel (fusée + caisse), caisse partagée, plaques d'armure, rappel en
boutique (2 000 $), réanimation mutuelle. Réutiliser le framework bots (items 14/18) et
la spatialisation 3D (item 9) ; comportement de référence : voir le détail Duo de
`0.PROJECT_MAP.md` (formation, laisse de butin, parachute Duo).

## [ ] 36. Bâtiments visitables
**Godot (phase 3).** Bâtiments avec look caserne / police / banque / poste, portes
interactives ouvertes à la touche (F / Y) qui restent ouvertes et peuvent être
refermées : `Area3D` de détection + prompt HUD + `Tween` de rotation, porte condamnée
(verrouillée, voyant rouge) bloquant le passage. Intérieurs meublés, lumières, butin aux
étages (voir item 12). Les GLB Innerscene (souvent des vignettes extérieures sur socle,
non modulaires) servent de façade/décor ; les intérieurs visitables et les dalles
praticables restent générés en code, avec colliders et mobilier pioché dans la banque.

## [ ] 37. Cartes
**Godot (phase 6).** Ajouter les 3 autres cartes (Alpes de Givre, Métropole, Atoll Perdu)
et éventuellement une petite carte « Resurgence » (format Warzone). Chaque carte :
générateur GDScript ou scène pré-cuite (selon décision item 2), ambiance `Environment`/
brume/lumières, POI, bâtiments multi-étages, échelles, rampes, butin, navigation ;
chargement via `ResourceLoader.load_threaded_request` avec progression dans
`loading_screen.gd`. Les dimensions, la densité de POI et l'agrandissement de toutes les
cartes sont traités à l'item 46 (1 000–1 200 m, 14–16 POI, chunks de 128–200 m).
**Ambiance par carte** : Alpes de Givre (jour froid/enneigé), Atoll Perdu (jour tropical),
**Métropole de nuit** (ciel nocturne, éclairage urbain et enseignes, brume/lumières
adaptées, visibilité et ombres réglées en conséquence, fond de chargement `thumb_map_metropole`).
**Voix d'accueil par carte (ajout utilisateur)** : pour les messages VOICES de bienvenue de
chaque carte (FR/EN), ajouter la mission « Éliminez tous les hostiles de la zone » (annonce
d'accueil + rappel de mission) — mise à jour des répliques TTSMP3 / `.ogg` de
`godot/assets/sfx/VOICES/{FR,EN}/`, `manifest.json` et `godot/data/audio.json`, annonce par
carte dans le flux de chargement de match, audit `test_audio_registry.gd` (78 voix → nouvelles
entrées).
**Décor et props** : piocher dans la banque GLB CC0 Innerscene
(`godot/GLB_LIBRARY_INNERSCENE.md`, https://www.innerscene.com/tools/library/3d-parts/format/glb :
architecture/villas, mobilier, éclairage, hardware, véhicules, nature et chemins) pour
habiller rapidement les POI sans tout modéliser : télécharger le `.glb`, compresser ses
textures (`python godot/tools/compress_glb.py godot/assets/models/props/<fichier>.glb --backup`),
le déclarer dans `PROP_PATHS`/`_spawn_prop` (`arena_builder.gd`) et lui ajouter un
collider. Limites connues : beaucoup de vignettes sur socle, géométrie approximative,
peu de PBR/LOD, pas de personnages riggés ni de style sable/souk ; réserver la banque
au décor, aux props et véhicules, garder les bâtiments visitables générés en code et
vérifier le budget par chunk (items 42/46).

## [ ] 46. Agrandir les cartes (1 000–1 200 m) et densifier l'action
**Godot (phase 3/6, avec les items 37, 38, 42 et 48).** Passer Sable II de 520 × 520 m à
**~1 000–1 200 m de côté** (même échelle pour Alpes de Givre, Métropole et Atoll Perdu ;
agrandir aussi l'arène d'entraînement si elle reste la carte de test FPS), avec une carte
« perçue » plus grande que la zone utile : décor lointain non jouable (reliefs, océan,
skyline, brume) autour d'une **zone utile dense**. Budget figé dans `maps.json` (item 1).
- **Densité** : 14–16 POI (18 max) de 100–140 m, 8–12 bâtiments chacun, espacés de
  60–120 m bord à bord, reliés par des couloirs avec couverture et repères ; 3–4 bots par
  POI au largage. Verticalité (étages, toits, sous-sols) prioritaire sur l'étalement.
- **Flux et traversée** : 1–2 POI chauds (butin riche, boutique, caisse d'armure) qui
  attirent bots et joueur ; tout POI à POI en ≤ 20–25 s à pied, sinon tyroliennes,
  véhicules légers ou redéploiement ; trajectoire d'avion qui survole 7–9 POI.
- **Assets de décor** : banque GLB CC0 Innerscene (architecture, nature, mobilier,
  éclairage, véhicules ; `godot/GLB_LIBRARY_INNERSCENE.md`) pour varier les 14–16 POI
  sans tout modéliser ; chaque modèle passe par `tools/compress_glb.py` et reçoit un
  collider, avec un budget de nœuds/triangles par chunk (item 42).
- **Zone de gaz** (`gameplay.json`) : première zone couvrant 60–70 % de la zone utile
  (coupe les bords vides), centre biaisé vers les POI riches, 4–5 phases, vitesse de
  fermeture et dégâts suffisants pour forcer la rotation sans tuer instantanément ; les
  bots hors zone rotationnent tôt (pas de morts au gaz hors écran).
- **Chunks et bake** (items 2/42) : générateurs par chunks de 128–200 m (fusion statique
  par chunk, `MultiMeshInstance3D` pour les props répétés), bake
  `res://maps/baked/<carte>/chunk_x_y.scn`, chargement threadé du 3×3 autour du joueur et
  déchargement du reste ; collisions et navigation (`NavigationRegion3D`/AStar) par chunk.
- **Gameplay à recalibrer** : `DROP_CONFIG` (vitesse/altitude avion, durée de vol,
  parachute), dispersion des 60 bots (item 38), radar/tacmap (zoom, échelle), portées
  audio spatialisées (item 9).
- **Performance et validation** : mesurer temps de bake/chargement, nœuds, mémoire, draw
  calls et FPS (moniteur Godot) ; viser 60 fps avec 60 bots ; adapter `test_bake.gd` et
  `test_maps.gd` (C5) aux nouvelles dimensions/comptages et au chargement par chunks.
**État (01/01/2027) — première tranche livrée (données + générateur + bake + streaming + intégration lobby).**
- `godot/data/maps.json` : Sable II 1200 m / zone utile ±500 / chunks 200 m (6 × 6), 15 POI de 124–136 m
  (2 chauds : aérodrome, vieille ville ; poids 1,0–1,6 ; 9–12 bâtiments), écart bord à bord voisins 64–76 m,
  zone initiale r=455 centrée (20, −10) = 65 % de la zone utile (5 phases 50/32/280/2 → 18/14/10/20),
  2 trajectoires d'avion couvrant 8 POI vérifiées, 15 spawns, 5 stations d'achat, 13 GLB Innerscene
  (`glb_props`), `chunk_budget` {nodes 160, triangles 120 000, glb_props 10, lights 10}.
- `godot/data/gameplay.json` : 60 bots / 25 binômes, largage (altitude 260, vitesse 46, demi-portée 600,
  offset max 240, déploiement auto 42), zone 5 phases identique à `maps.json`.
- `godot/scripts/map/sable2_generator.gd` + `sable2_builder.gd` : layout déterministe, bâtiments
  visitables multi-étages générés en code (escaliers, échelles, portes automatiques/condamnées, vitres,
  coffres aux étages, mobilier, lampes), fusion `SurfaceTool` par matériau, collisions trimesh
  concrete/metal/wood, `NavigationRegion3D` connexe par POI, `MultiMeshInstance3D` rochers, GLB
  Innerscene (véhicules/façades, colliders, `compress_glb.py --backup`), décor lointain non jouable,
  streaming threadé 3 × 3 + déchargement, repli génération à la volée.
- `godot/tools/bake_map.gd` : bake entraînement conservé + 36 chunks `res://maps/baked/sable/chunk_x_z.scn`
  + `manifest.json` (hash sources, stats/budget ; 0 chunk hors budget, pire chunk 111 532 tris / 133 nœuds /
  6 GLB / 10 lampes). Lobby : carte « SABLE II » sous ENTRAÎNEMENT (focus initial inchangé),
  `loading.tscn` → `arena.gd` (`map_id = "sable"`, `Sable2Builder`, spawn hôtel, streaming en jeu).
- Validation : `tests/test_maps.gd` (C5) OK, `tests/smoke_loading.gd` (entraînement + Sable II) OK,
  `tests/test_data.gd` (60/25 + maps.json) OK, `arena.tscn -- --smoke`, `test_bake.gd`, `smoke_menu.gd`,
  `test_audio_registry.gd` OK.
- **Reste** : boucle Battle Royale runtime (avion/parachute, 60 bots, zone de gaz, butin au sol),
  mesure FPS/draw calls en vue de jeu, portage des 3 autres cartes à 1000–1200 m, ajustement éventuel
  des colliders/densités après essais visuels.

**État (01/01/2027, 2e passe — refonte visuelle, fluidité, hors zone).**
- **Fluidité** : GLB aplatis/fusionnés par matériau (1–2 MeshInstance multi-surfaces par chunk),
  palette canonique (alias), ombres limitées aux murs/toits, 6 lampes/chunk (5 plus proches),
  chunks diagonaux du 3×3 chargés mais masqués au-delà de 238 m, instanciation étalée (1 chunk/60 ms),
  streaming sans reconstruction complète des tableaux. Mesures fenêtrées (`tests/bench_sable.gd`) :
  60 fps stables, **698 draw calls / 406 k primitives** (avant : 1657 / 966 k), 5 chunks rendus sur 9.
  Budgets chunks : max 98 050 tris, 100 nœuds, 80 surfaces, 1 GLB lourd, 6 lampes ; 36 chunks ≈ 73 Mo,
  0 hors budget.
- **Graphismes** : UV métriques + textures CC0 Poly Haven (`godot/assets/textures/sable/`), fenêtres
  larges vitrées avec cadres/meneaux/volets, portes à hublot, escaliers en vraies marches (11 marches,
  limons, main courante, collision lisse) dégagés des murs, trémie avec rebords, plafonds intérieurs,
  toits en pente en tuiles ou terrasses garnies (édicule, château d'eau, AC, antenne, solaire), mobilier
  procédural cohérent par pièce, éclairage ; **routes Innerscene** (`road_two_lane` 12 m avec trottoirs
  et marquages sur 10 axes + 25 carrefours procéduraux + passages piétons), passerelle piétonne et pont
  en arche Innerscene, feux/panneaux de rue, décor lointain en anneaux de dunes/mesas/montagnes ;
  vocabulaire de POI dédié (piste/tour/avion à l'aérodrome, lagune/plage/ponton au village côtier,
  conteneurs/grue au port, piscine à l'hôtel, étals de souk au marché, dôme/solaire à l'observatoire,
  tour de guet/drapeau à la caserne, ambulances à l'hôpital, quais/bus à la gare, conteneurs/fûts/pneus
  aux ateliers, etc.) ; station d'achat militaire procédurale (comptoir, auvent rayé, caisses, sacs de
  sable, enseigne $).
- **Eau** : shader animé temps réel (rides procédurales défilantes, couleurs profondeur/surface, écume,
  spéculaire) pour la lagune, la piscine et l'oasis (plus de z-fighting).
- **Hors zone** : alerte rouge pulsante + message « RETOURNEZ DANS LA ZONE DE COMBAT ! » / "RETURN TO
  THE COMBAT ZONE!" + voix TTSMP3 FR/EN (`fr_retournez_dans_la_zone_de_combat.ogg`,
  `en_return_to_the_combat_zone.ogg`) répétée tant qu'on est hors du cercle sûr.
- **Corrections** : artefact noir dans le ciel (disque solaire de la lumière de contre-jour) supprimé via
  `sky_mode = LIGHT_ONLY` ; nuages sans mipmaps incomplets ; fenêtres élargies ; échelles dégagées des
  fenêtres ; toits garnis ; zones vides comblées (végétation, mobilier urbain, campements/ruines/
  checkpoints dans les chunks hors POI).
- **Validation** : `tools/bake_map.gd`, `tests/test_maps.gd` (C5), `test_data.gd`, `test_bake.gd`,
  `smoke_loading.gd` (entraînement + Sable II), `smoke_menu.gd`, `test_audio_registry.gd`,
  `arena.tscn -- --smoke` OK ; `tests/bench_sable.gd` (60 fps) et `tests/capture_sable.gd` (captures
  visuelles) ajoutés.
- **4e passe qualité + outils de création (01/01/2027)** :
  - **Vitres** : toutes les fenêtres sont cassables (un seul `MultiMeshInstance3D`
    `Glass/WindowGlass` par chunk, entrées OBB data-only ; contact joueur OBB dans
    `_check_glass_collision`, rayons des balles via `_raycast_sable_glass` ; `break_glass` masque
    l'instance MultiMesh et émet les éclats/son) — fini le passage à travers certaines fenêtres
    sans casse.
  - **Végétation texturée** : herbe en quads croisés alpha-scissor avec texture procédurale
    `assets/textures/sable/grass_blades.png` (plus de triangles verts), vrais buissons
    `bush_2.glb` et rochers `rock_4.glb` en MultiMesh, quantités plafonnées par budget triangles
    du chunk (`TRI_CAP` 117 400 ; max bake 117 398 tris, 0 hors budget).
  - **Disparitions d'objets** : suppression du masquage à 238 m des chunks diagonaux (tous les
    chunks chargés du 3 × 3 restent visibles) et `stream_to` ne relance plus un chunk en cours de
    préchargement. Mesures : 60 fps, 843 draw calls, 579 k primitives, 9 chunks visibles/9,
    36 chunks ≈ 120 Mo (static ~725 Mo / vidéo ~1 Go).
  - **Frontière de zone** : anneau de 420 pointillés rouges émissifs (rayon 455, épouse le relief)
    façon Warzone (`Sable2Builder._build_zone_boundary`).
  - **Localisation** : identifiants de bâtiments (`HOT-03`, `ECO-12`…) en Label3D billboard
    au-dessus des toits, coordonnées `X / Z · CH x_z · POI` en permanence dans le HUD Sable II,
    grille au sol F9 (50 m + coordonnées 100 m).
  - **Anti-pop** : suppression de `visibility_range_end` (250 m chunks statiques/GLB, 280 m
    feux/panneaux) et `custom_aabb` des MultiMesh centrée sur le chunk (corrige vitres/herbe/
    buissons/rochers qui disparaissaient en tournant ou en avançant) ; `F8` traité directement
    par l'éditeur pour ressortir du mode Création (souris capturée ou champ focus), bouton
    « Quitter » et `Échap` (quand rien n'est en main/sélectionné) ; vérifs `test_maps`.
  - **Mode Création (F8)** : `scripts/game/sable_editor.gd` — vol libre, palette (dont les 31 GLB
    Innerscene intégrés), **objet en main façon Icarus** (souris capturée = viser, WASD/Q/E =
    voler avec l'objet, clic gauche poser, clic droit/Échap reposer), **taille** normalisée par
    défaut (maisons classic ~8,5 m, table ×2,4, bus ×1,65…), molette = taille, curseur Taille
    0,1–8× dans le panneau, T/G ±10 %, modèles recentrés/pied à y=0, sélection/glisser-déposer/
    rotation/copie/suppression/annulation, collisions automatiques, sauvegarde auto
    `user://sable_editor_layout.json` ;
    panneau **Bibliothèque GLB** : téléchargement par URL `.glb`, import local, stockage
    `user://sable_library/` + index, chargement à la volée par `GLTFDocument`.
  - **Validation** : bake 36 chunks 0 hors budget (hash `10ed79af47af0e9103`), `test_maps`,
    `test_data`, `test_bake`, `smoke_loading`, `smoke_menu`, `test_audio_registry`,
    `arena -- --smoke` OK ; `bench_sable.gd` 60 fps ; `capture_sable.gd` (+ vues 18_zone_boundary,
    19_editor_mode) ; test éditeur headless (31 GLB Innerscene, GLB user:// via
    `GLTFDocument`, création/sérialisation/toggle).
- **Migration 3D Vinish.dev — Lot 1 étape 1 (01/01/2027)** : plan godot/PLAN_MIGRATION_VINISH.md (commit 08f5dcf) ; 58 GLB Vinish vendorisés dans godot/assets/models/vinish/ (~16,2 Mo : weapons 10, handguns 12, shotguns-and-submachine-guns 12, ammo-scopes-and-attachments 12, rifles 12), LICENSE/CREDITS par pack + CREDITS_ALL.txt + manifeste data/vinish_assets.json, crédits ASSETS_CREDITS.md, 5 catégories « Vinish — … » ajoutées au mode Création F8 (58 items testés). Anciens GLB (Guns50/Innerscene/Quaternius) supprimés au fur et à mesure des remplacements validés ; Quaternius CC0 documenté comme secours ponctuel.
- **Migration 3D Vinish.dev — Lot 1 étapes 2-4 (01/01/2027, v0.12.0)** : 5 armes pilotes Vinish en first-person (M4A1 assault-rifle, AWP sniper-rifle, Mossberg 590 tactical-pump-shotgun, MP9 compact-smg, Makarov/compact-pistol) avec orientation +Z, bouche +Z et textures d'origine ; pack grenades-and-mines vendorisé (68 GLB au total) et `ExplosivesData` migré (frag/pineapple/stick/flashbang/smoke/anti-tank/directional/flare-gun ; molotov/C4/pipe bomb restent CC0) ; suppression progressive des anciens GLB remplacés (5 Guns50 + 8 explosifs) ; lien de soutien Vinish dans le lobby et le mode Création F8 ; veille personnages documentée (base-bodies 12 corps 65 os 94–104k tris, animation-library 143 clips, vêtements possibles sur le même squelette, pas encore de pack habillé). Tests : `arena -- --smoke`, `test_data`, `test_audio_registry`, `smoke_loading`, `smoke_menu`, `test_bake`, `test_maps` OK ; captures viewmodel training validées.
- **Migration 3D Vinish.dev — Lot 2 clôture armes (01/01/2027, v0.13.0)** : les 41 armes utilisent toutes des modèles Vinish (37 uniques + variantes) ; renommages Derringer/Pistolet à silex/fusils/MP5SD/Micro SMG ; 50 anciens GLB Guns50 supprimés (toutes les armes + 14 accessoires) ; accessoires Vinish vendorisés (système « bientôt ») ; docs/plan mis à jour (drones `premium-drones` documentés pour plus tard). Tests : test_data, test_audio_registry, test_bake, test_maps, test_keybinds, test_profiles, test_settings, smoke_loading, smoke_menu, arena -- --smoke OK ; captures viewmodel training validées.
- **3e passe qualité (01/01/2027, corrections après test utilisateur)** :
  - **Voirie** : réseau routier refait en procédural fusionné (chaussée asphalte sombre texturée
    8 m, trottoirs pavés clairs, bordures, marquages blancs/jaunes surélevés sans z-fighting,
    25 carrefours + passages piétons, coins trottoir ajustés) ; `roadAsphalt`/`roadPavement`
    définis dans `METRIC_MATS` ; terrain creusé sous chaussée ; fini les modules routiers et
    dalles blanches.
  - **Relief & densité** : `Sable2Generator.terrain_h` (dunes/collines jouables jusqu'à ~8 m,
    heightfield + `HeightMapShape3D`, à 0 sur routes/POI/oasis/bords), objets posés sur le
    relief ; parvis sable clair + petite place centrale pavée au lieu des grandes dalles sombres ;
    couvert végétal MultiMesh densifié (500 touffes, 90 buissons, 32 rochers/chunk — transforms
    sérialisées en métadonnées et réappliquées par `Sable2Builder._apply_chunk_multimeshes`,
    car le bake headless ne conserve pas les buffers MultiMesh), palmiers/buissons/cactus
    renforcés autour des POI ; grue portuaire contreventée + conteneur suspendu ; rochers
    lointains teintés grès.
  - **Bâtiments** : fenêtres **franchissables** partout (allège 0,5 m / linteau 2,95 m, saut
    possible), pignons de toit fermés (`_prism_gable`, vrais triangles de mur), escaliers
    remontés **et descendus** (trémie en fente au-dessus de la volée haute, rampe collision
    affleurante aux deux planchers), tuyaux industriels posés au sol (plus d'objets en l'air).
  - **Véhicules** : SUV/taxi/fourgon/pick-up/police/bus/ambulance Quaternius détaillés à la
    place des boîtes procédurales (repli procédural conservé).
  - **Rendu & fluidité** : mipmaps + anisotropie activés sur les 59 textures 3D (fin du
    scintillement du sable), préchargement des 36 chunks en tâche de fond pendant l'écran de
    chargement (`prefetch_around` rayon 3 + `prefetch_wait`), streaming threadé réparé
    (instanciation depuis `_preloaded`), visibilité recalculée tous les 2 m.
  - **Mesures** : bake 36 chunks, 0 hors budget (max 116 318 tris, 102 nœuds, 97 surfaces, 1 GLB
    lourd, 6 lampes ; ≈ 121 Mo) ; `tests/bench_sable.gd` : 60 fps, 735 draw calls, 535 k
    primitives ; tests headless (`test_maps`, `test_data`, `test_bake`, `smoke_loading`,
    `smoke_menu`, `test_audio_registry`, `arena --smoke`) et captures (`capture_sable.gd`,
    nouvelles vues 16_relief / 17_road_east) OK.
- **Reste** : boucle Battle Royale runtime (avion/parachute, 60 bots, zone de gaz runtime avec
  dégâts, butin/armes au sol), portage des 3 autres cartes à 1000–1200 m, autres cartes à équiper
  des mêmes assets.

## [ ] 38. Bots : 60 en solo, 25 binômes en Duo
**Godot (phase 4/5).** Cible : **60 bots en BR solo** (au lieu de 30–40) et **25 binômes
en Duo** (au lieu de 15 ; 50 bots + joueur et coéquipier), valeurs paramétrables dans
`gameplay.json` (item 48). Niveaux selon la difficulté (`DIFFICULTY_PRESETS`), largage
réparti sur 7–9 POI le long de l'avion (3–4 bots par POI, au moins un POI contesté près
du joueur) avec orientation en vol (rotation du modèle pendant chute/voile). IA et
perception limitées par les paliers et le directeur de combat (item 48) : priorité butin
au largage, pas d'hécatombe hors écran, 8–12 kills joueur par partie. Vérifier la tenue
des performances avec 60 bots et les cartes de 1 000–1 200 m (items 42 et 46) ; si la
version Web est conservée, la plafonner plus bas (~30–40 bots).

## [ ] 39. Traductions
**Godot (phase 6).** Corriger les traductions mal faites dans les ressources de
localisation Godot (item 8) ; tester qu'aucune clé `tr()` n'est absente en FR/EN et
qu'aucune chaîne en dur ne reste dans l'UI ; vérifier que le jeu démarre bien en anglais
par défaut (EN) et que FR reste sélectionnable ; vérifier la mise en page EN (retours à la
ligne, `Label` extensibles).

## [~] 40. Menu, about et intro
**Godot (phase 6).** Menu hub unifié (thème sombre + orange, même police que le web —
`SystemFont` « Segoe UI » ou police embarquée), complétant le menu actuel
(`scenes/main_menu.tscn` : Jouer / Quitter) avec À propos, Comment jouer, Paramètres,
Profil, quitter ; navigation clavier/manette. Intro éventuelle faite avec les assets et
sauvegardée en `.ogv` (Ogg Theora) car `VideoStreamPlayer` Godot ne lit pas le MP4 —
convertir avec ffmpeg si besoin ; à faire très tard (item 44).
**État (31/12/2026) :** première page (splash) en place (`scenes/splash.tscn`, scène
principale) — cover plein écran assombri comme `#splash-screen` du web, carte centrale
(kicker, DUSKDROP, sous-titre, crédit créateur, bouton COMMENCER/START → menu principal),
et en bas à droite le copyright **XYNTARO ARCADE** + le numéro de version (`GameVersion`,
`VERSION`, outil `tools/bump_version.py`, `CHANGELOG.md`).
**Lobby (style Warzone) en place** (`scenes/main_menu.tscn` / `scripts/ui/main_menu.gd`,
après le splash) : barre supérieure (marque, 9 onglets LOBBY/ARMES/OPÉRATEURS/PERSONNALISER/
PASSE/ÉVÉNEMENT/BOUTIQUE/PROFIL/RÉGLAGES, portefeuille + joueur/niveau/XP via `ProfileStore`),
onglet LOBBY (bandeau carte en cours + rotation 5 min, DAILY avec stats du profil, quête du
champion, carte en rotation, loadout actif M4A1/USP, opérations, **carte ENTRAÎNEMENT avec
vignette → loading.tscn**, 4 vignettes `thumb_map_*` en aperçu « BIENTÔT », cartes d'équipe
SOLOS/DUOS + TRIOS/QUADS verrouillées), sous-menus PROFIL (sélection/création de profils) et
RÉGLAGES (`SettingsPanel` réutilisé), autres onglets en panneaux « bientôt » ; cartes pas
encore jouables (item 37). Test `tests/smoke_menu.gd` (lobby → réglages/profil → A entraînement
→ chargement → arène). Reste : À propos / Comment jouer, intro `.ogv` plus tard, contenus des
sous-menus (armes, opérateurs, boutique, passe, événements) avec les items 28/30/31/32/37.

---

# N5 — Polish & confort (ressources restantes)

## [ ] 41. Refonte du HUD et des animations des bots
**Godot (phase 5/6).** Améliorer le HUD (`hud.gd`, `radar.gd`, `tacmap.gd`,
`crosshair.gd`) dans le style Warzone via un `Theme` Godot (couleurs, typographie,
espacements, adaptation 720p→1440p) et refaire les animations des bots pour qu'elles
soient plus naturelles (`AnimationTree` : transitions fondues, vitesses synchronisées
au déplacement, états cohérents).

## [ ] 42. Performance des grandes cartes et des 60 bots
**Godot (transverse, dès la phase 3).** Tenir **60 fps** avec 60 bots sur des cartes de
1 000–1 200 m (items 38 et 46) :
- rendu : scènes pré-cuites par chunks (items 2/46), `MultiMeshInstance3D` pour les props
  répétés, fusion statique (déjà présente dans `ArenaBuilder`), `visibility_range`/LOD,
  occlusion (`OccluderInstance3D`), réglages d'ombres et de distance d'affichage,
  limitation des lumières dynamiques (`gl_compatibility`), `AnimationMixer` désactivé et
  modèles skinnés masqués hors palier chaud ;
- bots : simulation à paliers et pool de nœuds (item 48), **8–12 bots chauds max**,
  ticks étalés (20–30 Hz chaud / 5–10 Hz tiède / 1–2 s froid), pathfinding par chunk
  limité aux bots tièdes/chauds, `monitoring` et couches de collision réduits au strict
  nécessaire ;
- moteur : chargement threadé, streaming/déchargement des chunks, pas d'allocations par
  frame dans `_process`, `queue_redraw()` du radar limité ;
- mesure : moniteur de performances Godot (temps process/physics, nœuds, mémoire, draw
  calls) + simulation headless de rythme (item 48) ; documenter les budgets (nœuds,
  lumières, bots chauds, mémoire) et les vérifier dans `test_bake.gd`/tests dédiés.

## [ ] 43. Décisions à trancher avant de commencer
- **Bake ou pas ?** (item 2) — pré-cuire les cartes en `.scn`/`.res` (éditeur/outil
  headless, cache `res://maps/baked/` ou `user://cache/maps/`) ou garder la génération
  à l'exécution dans `ArenaBuilder` ? Ça change l'ordre du reste.
- **Fichiers WAV/MP3 obsolètes ?** — dernier WAV d'ambiance à convertir en OGG ; le
  reste archivé hors `godot/` (jamais de suppression définitive sans validation).
- **Sons libres vs sons fournis ?** — si les SFX gratuits ne correspondent pas, garder
  les sons fournis.
- **Export Web Godot ?** — `PLAN_MIGRATION.md` (phase 7) prévoit Windows + Web ; décider
  si la build Web Godot est conservée (démo) ou si la cible est Windows uniquement.
- **Décisions (31/12/2026)** : **60 bots en solo** et 25 binômes en Duo (item 38) ;
  cartes agrandies à **1 000–1 200 m** avec 14–16 POI denses et décor lointain non jouable
  (item 46) ; **directeur de combat et IA à 3 paliers** pour garantir l'action et
  plafonner les morts hors écran (item 48) ; bake par chunks pour les grandes cartes ;
  décor des cartes puisé dans la banque GLB CC0 Innerscene (items 37/46) ; l'arène
  96 × 96 reste le banc d'essai FPS.
- **État (31/12/2026)** : WAV converti en OGG et supprimé (item 3) ; sons fournis conservés
  pour l'instant (recherche de SFX libres reportée, ciblée sur les sons ratés) ; bake
  tranché : pré-cuit par outil headless (option B, item 2), validé sur l'arène 96 × 96,
  générateur GDScript conservé comme source de vérité, invalidation par hash des sources,
  rechargement threadé ; recyclage généralisé des effets par événement (pools pré-créés) ;
  export Web encore à trancher (Windows d'abord, export testé dès la fin de la phase 3).

## [ ] 47. Pointeur de souris en mode souris + clavier
**Godot (phase 5/6).** En mode souris + clavier, remplacer le curseur système par un
pointeur de souris cohérent avec l'identité du jeu (thème sombre/orange, style
réticule/chevron) dans les menus et écrans interactifs : menu principal, paramètres,
boutique, loadout, pause, fin de mission, carte tactique cliquable. En jeu, la souris
reste capturée et la visée utilise le réticule existant (`crosshair.gd`).
- Rendu : `Input.set_custom_mouse_cursor()` (textures 32×32/48×48 avec hotspot, WebP/PNG)
  ou overlay `Control` en `CanvasLayer` (curseur OS masqué, position souris suivie),
  états normal / survol / clic / indisponible, lisible sur fond clair comme sombre,
  net à l'échelle 720p→1440p ; option dans les paramètres (item 6) pour revenir au
  curseur système.
- Périphérique : n'afficher le pointeur que si le dernier événement vient de la souris ou
  du clavier (masqué en navigation manette, réapparaît au premier mouvement souris) ;
  le check M6 (partie 100 % manette) doit rester vert.

## [ ] 44. À ne pas faire (ou à faire très tard)
- Les profils admin et code d'accès (outil de test uniquement, à désactiver/exclure de
  l'export final).
- L'intro en `.ogv` tant que les autres items ne sont pas validés.
- Tout ce qui touche à l'ancienne version web Three.js : ne pas modifier `js/`, `css/`,
  `vendor/`, `tools/` web, `index.html`, `serve.py`, `LANCER_LE_JEU.bat` ; ils restent
  la référence gelée. Ne pas réintroduire d'API web / de déploiement web dans Godot.
- Les modes 4v4 (tac / dm / ctf) et leurs arènes : abandonnés, cible BR solo & Duo.

---

# Annexe — Checks Godot à faire

## Checks automatiques (headless, à intégrer au pipeline)

| # | Check | Où | Type |
|---|---|---|---|
| C1 | Import + parse GDScript sans erreur (`godot --headless --path godot --import`, puis `--check-only -s` sur les scripts modifiés) | `godot/` | Lint |
| C2 | Test de chargement des données JSON → GDScript (`weapons.json`, `maps.json`, `audio.json`…) | `godot/tests/test_data.gd` | Unité |
| C3 | Assertions sur les données : chaque arme a son entrée audio existante et son modèle `.glb` existant dans `res://assets/models/weapons/` | `godot/data/*` | Unité |
| C4 | Assertions sur les données : pas de doublon d'identifiants (armes, skins, camos, réticules, cartes, SFX, opérateurs, perks) | `godot/data/*` | Unité |
| C5 | Assertions sur les cartes : chaque carte a ses colliders et sa navigation (graphe AStar/NavigationMesh connexe, POI reliés) | `godot/tests/test_maps.gd` | Unité |
| C6 | Registre audio : chaque clé d'`audio.json` existe et se charge en `AudioStream`, aucun fichier orphelin | `godot/tests/test_audio_registry.gd` | Unité |
| C7 | Traductions : toutes les clés utilisées existent en FR et EN, aucune chaîne d'UI en dur | `godot/tests/test_i18n.gd` | Unité |
| C8 | Profil : sauvegarde/relecture `user://profile.json` (chemin de test isolé) et migration de version | `godot/tests/test_profile.gd` | Unité |
| C9 | Rythme BR : simulation headless 60 bots (1er contact 20–40 s, temps mort max, % de morts hors écran, courbe des vivants, 60 fps) | `godot/tests/test_pacing.gd` | Unité/Perf |

## Checks manuels (avant chaque commit / release)

| # | Check | Commentaire |
|---|---|---|
| M1 | Tests headless avant commit : `arena.tscn -- --smoke`, `tests/smoke_menu.gd`, `tests/smoke_loading.gd`, `tests/test_bake.gd` + test de la zone modifiée | code de sortie 0 attendu, sinon arrêt du commit |
| M2 | Godot : aucune erreur dans la console de sortie à l'ouverture de la scène/du jeu | `ERROR`/`SCRIPT ERROR`/`WARNING` de script à zéro |
| M3 | Godot : le kill (Manga, Cyberpunk, Rétro Gaming, Élite Sniper) ne laisse ni nœud ni écran parasite | inspecter l'arbre de scène à distance après l'effet, `queue_free()` effectif |
| M4 | Godot : l'animation de mort Manga ne bouge qu'une fois et ne boucle pas | `AnimatedSprite3D`/`SpriteFrames` ou `VideoStreamPlayer` en lecture unique, nœud libéré après |
| M5 | Godot : aucun effet temporaire ni ressource orpheline sur l'arme après un kill | équivalent `_clear_temp_fx` : nombre de nœuds (`Performance.OBJECT_NODE_COUNT`) stable sur des kills répétés |
| M6 | Godot : partie 100 % manette (menu → partie → pause → fin) sans souris ni clavier | navigation `ui_*` et prompt F/Y |

## Historique détaillé

- Les items **[x]** sont détaillés dans `ZZZZ-TODO` : 26 items numérotés
  (`Item N`) puis les entrées « Demande utilisateur » (menu principal Warzone,
  fond de lobby, collisions, animation de victoire, course tactique, pas,
  audit des sons, bâtiments multi-étages, skins Retro Gaming / Manga), la
  décision pendante de distribution itch.io, et l'item 36+ (skin Manga).
- **Numérotation** : les numéros d'items de ce fichier sont conservés depuis
  `ZZZZ-TODO` (le n° 34 correspond à l'audit audio web, reversé dans l'item 10 Godot) ;
  chaque item correspond à un bloc de `ZZZZ-TODO`, les doublons ont été fusionnés.
- **Portage Godot** : les Phases 0 et 1 de `godot/PLAN_MIGRATION.md` sont faites
  (projet Godot, terrain d'entraînement, joueur, HUD/radar/tacmap, boutique
  d'entraînement, page de chargement, menu minimal). Les items de ce fichier couvrent
  les Phases 2 à 7 et sont formulés pour Godot 4.8 ; le jeu web Three.js n'est plus
  développé et sert uniquement de référence. Les anciens checks navigateur du web
  (GIF kill, `index.html`, `serve.py`) sont remplacés par les checks M1–M6 ci-dessus.

# Ajout Utilisateur
- Implémenter des succès
- Cartes de visites aux couleurs des drapeaux des pays à ajouter en plus des cartes de visites avec image
- Pour le terrain d'entrainement ajouter un texte des voix EN/FR avec TTSMP3 qui dit à peu près Bienvenue au terrain d'entrainement (et tu expliques en gros ce que peut faire le joueur mais pas trop long le texte)
- Page de loading lobby quand on quitte les maps
- les snipers en mode ads se balance comme dans warzone et on peut retenir son souffle pour bloquer le balancement
- Refaire la page de chargement de la map sable II car ça parle encore du terrain d'entrainement
- Épurer tous les objets/assets non utilisés (modèles, textures, sons, etc.) pour gagner en données
- Bot et joueur pour avoir la pose couché