# Plan de migration 3D → Vinish.dev

> **Statut** : document de cadrage (étape 1 validée le 01/01/2027, base projet v0.11.2).
> **Décision utilisateur** : source principale unique pour les modèles 3D = **Vinish.dev**
> (CC BY 4.0, un seul crédit à gérer). **Les anciens GLB (Guns50, Innerscene, Quaternius…)
> sont supprimés au fur et à mesure qu'ils sont remplacés et validés** ; **Quaternius (CC0)
> n'est plus conservé dans le dépôt** mais reste documenté comme bibliothèque CC0 mobilisable
> ponctuellement pour un besoin spécifique (fallback documentaire, pas de stock local).
> Nos géométries procédurales maison restent notre propre code (bâtiments visitables,
> terrain heightfield, routes, mobilier).
> Les modèles sont récupérés **au compte-gouttes** : l'agent liste ce dont il a besoin, et
> l'utilisateur fournit l'URL de la page / du ZIP / du GLB à « pêcher ».

---

## 0. Etat au 02/01/2027 — migration Sable II terminee

- **Sable II 100 % premium Vinish** : 60 GLB dans `godot/assets/models/vinish/premium-*` (20 packs
  `premium-*` : `living-trees`, `blooming-flowers`, `gardens` [plantes extraites du Desert Garden],
  `natural-wonders` [rockslide-cliff + rochers extraits], `vehicles`, `work-vehicles`, `buses`,
  `aircraft`, `boats`, `farm-machines`, `street-machines`, `survival-camp`, `medieval-village`,
  `sci-fi-base-machines`, `lab-machines`, `mining-giants`, `garage-and-fuel`, `pirate-island`,
  `trains`, `factory-machines`). Chaque GLB = scene `LOD2` extraite (decor/particules/creatures
  retires), palette `gltf-transform palette` (fusion des materiaux couleur unie), decimation
  `gltfpack` (`-sp/-sa`, `-noq`), credit `, modifie`.
- **Supprimes** : `godot/assets/models/env/` (Quaternius + Innerscene, ~229+31 GLB),
  `godot/assets/models/props/plane/` (avion de transport), les 12 packs low-poly Sable II
  (`desert-town`, `desert-kit`, `kiosks-and-newsstands`, `market-stalls`, `arabian-nights`,
  `street-props`, `game-props`, `war-zone`, `low-poly-cars`, `military-trucks-and-4x4s`, `palms`,
  `rocks`) et les GLB sources `ground-textures/` (textures PBR extraites dans
  `godot/assets/textures/vinish/sable/`).
- **Terrain** : heightfield analytique + `HeightMapShape3D` conserves ; relief renforce (jusqu'a
  ~14 m) ; materiau PBR splat par pente (6 sets Vinish) dans `Sable2Builder.TERRAIN_SHADER_CODE`.
- **Editeur** : editeur de carte autonome `godot/scenes/map_editor.tscn`
  (`LANCER_EDITEUR_CARTE.bat`) + layout `godot/data/sable_layout.json`.
- **Validation** : bake 36 chunks (0 hors budget, max 116 728 tris / 97 noeuds / 127 surfaces),
  `tests/test_maps.gd` OK, selftest editeur OK (60 modeles, 20 categories), bench 60 fps
  (1183 draw calls, 631 k primitives), captures verifiees.

## 1. Principes et règles

1. **Une seule provenance tierce pour le 3D : Vinish.dev** (CC BY 4.0). Tous les GLB importés
   sont vendorisés localement dans le dépôt — **jamais de hotlink runtime**.
2. **Suppression progressive des anciens GLB** : chaque pack/objet remplacé par Vinish est
   supprimé du dépôt dès que le remplaçant est validé (captures + tests + bench). **Quaternius
   (CC0)** suit la même règle : ses fichiers sont supprimés après remplacement, mais la
   ressource reste **documentée** (`ASSETS_CREDITS.md` / ce plan) comme bibliothèque CC0 de
   secours mobilisable ponctuellement pour un besoin spécifique (source : quaternius.com).
3. **Licence CC BY 4.0** : crédit obligatoire par modèle utilisé, dans
   `ASSETS_CREDITS.md`, dans le manifeste d'assets et dans l'écran de crédits du jeu :
   `"Titre du modèle" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0`.
   Si le modèle est modifié (décimation, recoloration, fusion…), ajouter `, modifié`.
   Conserver `LICENSE.txt` / `CREDITS.txt` de chaque pack dans le dossier vendorisé.
4. **Aucune régression gameplay / perf** : chaque lot est validé par bake, tests headless,
   bench 60 fps, captures et test F8 avant de passer au lot suivant. Un ancien asset n'est
   supprimé qu'après validation du remplaçant (y compris les fichiers Quaternius remplacés).
5. **Budget Sable II à respecter** : ≤ 160 nœuds, ≤ 120 000 tris, ≤ 10 GLB lourds,
   ≤ 10 lampes par chunk ; 36 chunks ; 60 fps en vue de jeu (~950 draw calls /
   ~620 k primitives actuellement, static ~725 Mo / vidéo ~1 Go).
6. **Pas de scraping massif** : téléchargement manuel/ZIP d'un pack à la fois, à la demande,
   après URL fournie par l'utilisateur.

### Workflow « demande d'URL »
1. L'agent écrit dans le lot en cours : *« Il me faut le pack X (ou le modèle Y) »*.
2. L'utilisateur répond avec l'URL de la page Vinish (ou du ZIP / GLB direct).
3. L'agent télécharge dans un dossier temporaire, inspecte (tris, matériaux, textures,
   dimensions, orientation, pièces séparées, animations), vendorise le pack, met à jour le
   manifeste + crédits, intègre, teste et rend compte.
4. Si un pack n'existe pas encore chez Vinish, l'agent le signale et propose soit d'attendre,
   soit d'utiliser un modèle existant, soit de garder le Quaternius/notre procédural en attendant.

---

## 2. État des lieux (base v0.11.2)

### 2.1 Assets 3D actuels (426 GLB, ≈ 89,9 Mo)
| Dossier | GLB | Taille | Origine / usage |
| :--- | ---: | ---: | :--- |
| `env/buildings` | 103 | 23,6 Mo | Quaternius/classiques (décor, `_add_classic_building`, `THEME_GLBS`) |
| `props/kit` | 59 | 6,0 Mo | Quaternius |
| `env/nature` | 56 | 3,7 Mo | Quaternius (palmiers, buissons, rochers, cactus) |
| `env/interior` | 48 | 0,7 Mo | Quaternius (mobilier intérieur) |
| `env/innerscene` | 31 | 10,6 Mo | Innerscene (kit ville/route/ponts, façades, `maps.json glb_props`) |
| `env/vehicles` | 19 | 1,9 Mo | Quaternius (voitures, bus, ambulance, avion) |
| `props/quat` | 19 | 25,4 Mo | Quaternius (gros props) |
| `weapons` | 41 | 3,2 Mo | Guns50 (41 armes de `data/weapons.json`) |
| `weapons/attachments` | 14 | 0,4 Mo | Guns50 (accessoires) |
| `props/explosives` | 10 | 1,6 Mo | explosifs |
| `props` + racine + autres | 26 | 12,8 Mo | Quaternius / divers |
| Textures | — | — | Poly Haven CC0 (`assets/textures/sable/`, mipmaps) |

### 2.2 Armes actuelles (`data/weapons.json`)
- **41 armes** : 9 fusils, 3 bullpups, 5 PM, 6 fusils à pompe, 6 snipers, 7 pistolets,
  5 revolvers ; chacune avec `id`, `name`, `base`, `model`, `shot_audio`, `stats`, `desc`.
- 14 accessoires Guns50 (lunettes ×3, silencieux ×5, lampe, poignée, bipode, trépied,
  crosse, baïonnette).
- Système lié : loadout/starting_loadout, boutique, skins (recherche par noms de matériaux),
  audio par arme, tests (`test_data`, `test_audio_registry` attendent 188 sons / 41 armes).

### 2.3 Contraintes techniques
- `Sable2Builder` : chunks de 200 m en 3×3, 9 visibles, terrain `HeightMapShape3D`
  121×121 + `terrain_h` analytique, streaming threadé + préchargement 36 chunks.
- `Sable2Generator` : GLB aplatis/fusionnés par matériau (`add_scene_model`), alias de
  matériaux, collisions trimesh par surface, `MultiMesh` vitres/herbe/buissons/rochers avec
  `mm_xf` en métadonnées (bake headless).
- `SableEditor` (F8) : bibliothèque GLB runtime via `GLTFDocument`, catalogue Innerscene
  intégré + bibliothèque `user://sable_library/`, sauvegarde `sable_editor_layout.json`.

---

## 3. Inventaire Vinish.dev (packs ciblés)

### 3.1 Vague 1 — Armes & accessoires (priorité jeu)
| Pack | Modèles | Poids | Tris / modèle | Remarques |
| :--- | ---: | :--- | :--- | :--- |
| `weapons` | 10 | 1,5 Mo (ZIP) | 1 094–13 447 | pistolet, revolver, fusil d'assaut, PM, pompe, sniper, lance-roquettes, grenade, couteau, blaster sci-fi ; pièces mobiles (`Slide`, `Magazine`, `Bolt`, `Pump`, `Rocket`…) |
| `handguns` | 12 | ≈ 3,0 Mo | 2 190–14 250 | 5 pistolets, 3 revolvers, derringer, silex, flare gun, holster ; `Slide/Hammer/Cylinder/Bolt…` |
| `shotguns-and-submachine-guns` | 12 | ≈ 4,2 Mo | 3 534–21 262 | 6 fusils (pump, side-by-side, over-under, coach gun, semi-auto, à chargeur) + 6 PM/PDW ; `Fore_End/Barrels/Hammer/Magazine/Stock…` |
| `ammo-scopes-and-attachments` | 12 | ≈ 2,3 Mo | 3 494–17 844 | 4 viseurs, 3 chargeurs, silencieux, poignée avant, bipied, lampe, bandoulière ; pinces rail compatibles |
| **Total** | **46** | **≈ 11 Mo** | 1 094–21 262 | **29 armes uniques** (doublons entre packs écartés) + 12 accessoires + 1 holster |

- Tous : GLB 2.0 standard sans extension, textures JPEG/PNG embarquées, **canon vers +Z**,
  taille réelle, **sans marque**, **CC BY 4.0**, crédit dans `asset.copyright`.
- Doublons à ne pas compter deux fois : `weapons` fournit pistolet, revolver, PM et fusil à
  pompe également présents dans `handguns` / `shotguns-and-submachine-guns` → on garde la
  version du pack spécialisé, et on réserve les **6 modèles uniques** de `weapons` :
  fusil d'assaut, sniper, lance-roquettes, grenade à main, couteau de combat, blaster sci-fi.
- **À demander si ces packs existent** (Vinish ajoute des packs hors des 41 catégories) :
  fusils d'assaut dédiés (AK/M4…), fusils de précision dédiés, mitrailleuses, explosifs /
  lance-roquettes, mêlée. Ils permettraient de conserver davantage de noms d'armes actuels.

### 3.2 Vague 2 — Décor Sable II (remplacement progressif Innerscene/Quaternius)
| Pack | Modèles | Intérêt pour Sable II |
| :--- | ---: | :--- |
| `desert-town` | 12 | maisons adobe, tour à vent, porte de ville, arcade de marché, tour de guet, greniers, citerne, atelier de poterie, mur d'enceinte → POI marché/oldtown/village, arrière-plans |
| `war-zone` | 10 | sacs de sable, mur anti-souffle, hérisson, barbelés, tour de guet, tente, obusier, ruine, filet, cratère → caserne, checkpoints, ruines |
| `palms` | 12 | cocotier, dattier, royal, éventail, bananier, fougère, mangrove… → oasis, village côtier, hôtel |
| `military-trucks-and-4x4s` | 12 | pick-up, camions bâchés, citerne, dépanneuse, ambulance de campagne, 8x8, buggy → dépôt militaire, aérodrome |
| `airport-ground-vehicles` | 12 | tracteur bagages, pushback, escalier, avitailleur, crash tender → aérodrome |
| `game-props` | 8 | caisses, barils, fûts, conteneur, barrière, palette, jerrican (couvercles/portes ouvrants) |
| `street-props` | 20 | abribus, poubelles, panneaux, barrières, vélo, distributeur, food cart, poteau, panneau |
| `kiosks-and-newsstands` | 12 | kiosques, stands de presse → centre-ville/marché |
| `hotel-room` | 12 | lit king, chevet, bureau, minibar, bagagerie, armoire, TV, fauteuil, chariot, plateau thé |
| `construction` | 15 | excavatrice, bulldozer, chargeuse, camions, grue à tour, chariot élévateur, rouleau, props |
| `farm` | 13 | tracteur, grange, silo, éolienne, clôtures, ballots, abreuvoir, poulailler |
| `rocks-and-terrain` | 12 | rochers, tas, dalles, falaise, arche, stack, mesa, île, cristaux, rochers neige, grotte |
| `trees-and-plants` / `jungle` | 21 + 6 | chêne, pin, saule, épicéa, palmier, saguaro, buissons, haies, fleurs, champignons… |
| `low-poly-cars` | 12 | berline, taxi, police, hatchback, rallye, SUV, pick-up, van, camion, bus |
| `city-kit` | 10 | routes 16 m emboîtables, props de rue, 2 immeubles avec commerces |
| `military-vehicles` | 4 | char, 8x8, 4x4, camion 6x6 (tourelles/roues animables) |
| `aircraft` / `boats` | 7 + 13 | avions, hélico, drone ; speedboat, voilier, barque, chalutier, cargo, jet-ski… |

### 3.3 Vague 3 — Terrain Maps (autres cartes / décor lointain)
- **12 cartes**, 1 GLB chacune, **204 800 tris**, grille **321 × 321**, 1 matériau `Ground`
  (2 JPEG embarqués), 900 m à 2 × 2 km, **sans arbres ni bâtiments**, bords non raccordables,
  dalle de base, CC BY 4.0.
- Exemples : `golden-dunes` (1 × 1 km, y 5,6–62,3 m), `table-mesa-desert` (1,3 km, y jusqu'à
  170,8 m), `red-river-canyon`, `emerald-island` (+ mesh `Water`), `snow-peak-range`
  (2 km, y jusqu'à 524 m), `northern-fjord`, `blue-glacier-bay`, `fire-mountain`,
  `thousand-lakes`, `patchwork-farmland`, `race-track-valley`, `moon-crater-field`.
- **Usage prévu** : nouvelles cartes (Atoll ↔ Emerald Island ; Neige ↔ Snow Peak / Fjord /
  Glacier ; désert ↔ Table Mesa / Golden Dunes), ou extraction de heightmap 321×321 pour
  notre système ; **pas** un remplacement direct de Sable II (pas de corridors/POI plats).

### 3.4 Vague 4 — Packs « Premium » lourds (optionnels, seulement si besoin précis)
- Bus & cars (138 k–337 k tris, 7,8–17,5 Mo, 3 LODs + collisions + animations), météo/ciel
  (52 k–186 k tris), jardins, châteaux, moteurs, aquariums, etc. → uniquement avec LODs et
  après validation du budget.

### 3.5 Vague 5 — Personnages, animations & vêtements (plus tard)
- **`base-bodies`** : 12 corps riggés (6 hommes 94k tris / 3,0–3,1 Mo, 6 femmes 104k tris /
  3,4 Mo), 65 os standard + doigts, T-pose, +Y, face +Z, 1,54–1,93 m, 4 clips de départ
  (Idle, Walk, Run, Wave), skin + cheveux + sous-couche unie sur matériaux séparés.
- **`animation-library`** : **143 clips** sur le même squelette 65 os, regroupés en 11 GLB
  (~2,1–2,4 Mo chacun) : locomotion, idles, gestes, saut/escalade/échelle/vault, assis/couché,
  actions, combat mains nues, **combat armé** (Pistol Idle/Aim/Shoot/Reload, Rifle
  Idle/Aim/Shoot/Reload, épée/arc), sports, danse/émotions, action/mort/glissade.
  **Vendorisés le 01/01/2027** : `base-bodies` (12 GLB, ~38 Mo) et `animation-library`
  (11 GLB, ~27 Mo) dans `assets/models/vinish/` — 143 clips au total sur 65 os (chaque GLB
  d'animations embarque un mannequin d'aperçu de 41 068 tris) ; 12 corps = 6 H / 6 F, 65 os,
  4 clips de départ (Idle, Walk, Run, Wave), 94–104k tris, 3,2–3,5 Mo.
- **Vêtements & accessoires (12 packs vendorisés, 142 GLB, ~199 Mo)** :
  `jackets-and-coats` (12 : blazer, bomber, denim, duffle, fleece, cuir biker, parka, pea coat,
  puffer, imperméable, trench, varsity), `pants-shorts-and-skirts` (12), `hats-and-caps` (12),
  `masks` (12 : carnaval, comédie, plongée, renard, gaz, masquerade, ninja, plague doctor,
  chirurgical, tragédie, soudure, catch), `shoes` (12), `boots-and-heels` (12 : dont combat
  boot, hiking boot, chelsea, western…), `glasses-and-sunglasses` (12 : aviateur, browline,
  cat-eye, lunettes de vol, demi-lune, cœur, fil de fer rond, sécurité, ski, sport, carrées,
  natation). **Limite importante** : chaque vêtement/accessoire est un **maillage statique
  A-pose** (bras abaissés, origine au sol, 1 nœud mesh, 0 skin/joint, 0 animation), aux dimensions des corps `base-bodies`
  (mêmes repères mètres/+Y/face +Z) ; les chaussures ont 2 nœuds `Left_Shoe`/`Right_Shoe` et
  les lunettes `Temple_L`/`Temple_R` (ou nœud unique pour les masques de ski/plongée).
  `safety-gear` (12) mélange EPI portables (visière, demi-masque respiratoire, harnais
  antichute, gilet haute visibilité sur mannequin, protections auditives, chaussures de
  sécurité, casque de chantier) et props de décor (cône/barrière, douche oculaire, armoire
  de premiers secours, consignation, extincteur) — utilisables dans l'éditeur de perso
  (slot sécurité) et dans F8. `helmets` (12 : combat, pompier, chantier, moto, motocross,
  scooter, vélo, football, chevalier, viking, grec, spatial) avec sous-nœuds animables
  (visière, masque facial, mentonnière, plumes, lampes, écouteurs) — slot casque dédié.
  `shirts-and-tops` (12 : blouse, cardigan, chemise, flanelle, hoodie, polo, rugby, maillot
  de sport, t-shirt, pull, col roulé, manches longues) — slot haut (sous la veste).
  `suits-and-uniforms` (10 tenues complètes : chef, costume rayé double boutonnage, pompier,
  fanfare, mécanicien, pilote, écolier, agent de sécurité, costume deux-pièces, serveur) et
  `dresses` (12 robes : bohème maxi, sundress fleurie, pull, petite robe noire, sirène,
  à pois, soirée rouge, satin, chemise, tulle bal, mariée, portefeuille) — slot tenue
  complète (remplace haut+bas) ; maillages statiques A-pose comme le reste.
  Pour un personnage animé il faudra soit les skinner sur le squelette 65 os (poids
  ≤ 4/sommet, offline), soit les afficher sur un mannequin statique (éditeur/lobby) ou les
  rattacher rigidement aux os (chapeau/tête, masque/tête, lunettes/tête, chaussures/pieds).
- **Utilité pour DUSKDROP** : très bonne base pour migrer plus tard les bots/personnages
  (actuellement Quaternius CC0), le menu/lobby ou des PNJ ; les clips armes/course/échelle/
  mort couvrent nos besoins. Contrainte : 94–104k tris par personnage = trop lourd pour
  60 bots simultanés (≈ 6 M tris) → prévoir LOD/décimation, quelques variantes seulement, ou
  garder Quaternius CC0 pour les bots en attendant. **Pas nécessaire pour le Lot 1/2 armes.**

---

## 4. Stratégie armes : remplacement des 41 armes actuelles

Principe validé : **noms inventés par défaut** (les modèles Vinish sont des designs
génériques sans marque, donc des noms fictifs sont plus cohérents et évitent tout problème de
marque), **ou conservation d'un ancien nom quand l'apparence correspond manifestement**.
Si un ancien nom ne colle pas, on l'abandonne sans hésiter. Les **specs** (dégâts, cadence,
chargeur, dispersion, recul, catégorie, audio) sont **estimées d'après l'archétype réel le
plus proche** (pistolet compact, fusil d'assaut 5,56, fusil de précision verrou, fusil à
pompe 12, PM 9 mm, etc.) et non copiées d'une marque. Validation visuelle (rendu/captures)
avant de figer noms et stats.

Le pack **`rifles` (12 modèles, ajouté au Lot 1)** permet en plus de couvrir les fusils et
snipers : `bolt-action-rifle`, `scoped-hunting-rifle`, `lever-action-rifle`,
`wooden-carbine`, `pump-action-rifle`, `bullpup-rifle`, `marksman-rifle`, `battle-rifle`,
`flintlock-long-rifle`, `break-action-rifle`, `survival-rifle`, `target-rifle`
(3 122–17 706 tris, 160–732 Ko). Le mapping §4.1 ci-dessous est donc **révisé à la hausse** :
on peut conserver davantage d'anciens noms de fusils/snipers/bullpups (AUG/OTs-14 avec
`bullpup-rifle`, Remington 700/M24/M40 avec `bolt-action`/`scoped-hunting`/`marksman`,
etc.) ou inventer des noms — la décision finale se prendra sur captures. Roster cible
révisé : **~41 armes Vinish** (29 + 12 fusils) avant validation.

### 4.1 Mapping proposé (à valider)
| Catégorie | Ancien nom (id) | Modèle Vinish cible | Décision |
| :--- | :--- | :--- | :--- |
| Fusil | **M4A1** (`ar_m4a1`) | `weapons/assault-rifle` | conservé |
| Fusil | AK-47, AKS-47, PP-19 Vityaz, AK-74M, AK Draco, M4A1 SOPMOD, M4 CQB, M4 Patriot | — | retirés (pas de modèle AK/carbine variante ; à réintroduire si pack fusils d'assaut dédié) |
| Bullpup | AUG 9 mm, AUG 9 mm CQB, OTs-14 Groza | — | retirés (aucun bullpup Vinish) |
| PM/PDW | **MP9** (`uzi`) | `shotguns-and-submachine-guns/compact-smg` | conservé |
| PM/PDW | **MP7** (`smg_mp9`) | `compact-pdw` | conservé |
| PM/PDW | **UMP-45** (`smg_ump45`) | `folding-stock-smg` | conservé |
| PM/PDW | **MP5SD** (`smg_mat49`, ex-MP5K) | `suppressed-smg` | renommé (aspect supprimé) |
| PM/PDW | APC9 Pro (`mp5`) | — | retiré |
| PM/PDW | — | `micro-smg` | nouveau « Micro Uzi » |
| PM/PDW | — | `wooden-stock-smg` | nouveau « Thompson » (ou SMG bois) |
| Fusil à pompe | **Mossberg 590** (`shotgun`) | `tactical-pump-shotgun` | conservé |
| Fusil à pompe | **Baikal IZH-18** (`sg_ithaca`) | `side-by-side-shotgun` | conservé (break-action, à valider) |
| Fusil à pompe | **Canon scié** (`sg_sawedoff`) | `short-coach-gun` | conservé |
| Fusil à pompe | Remington 870, Winchester 1897, Mossberg Shockwave | — | retirés |
| Fusil à pompe | — | `over-under-shotgun` | nouveau « Fusil superposé » |
| Fusil à pompe | — | `semi-auto-shotgun` | nouveau « Fusil semi-auto » |
| Fusil à pompe | — | `magazine-shotgun` | nouveau « Fusil à chargeur » |
| Sniper | **AWP** (`awp`) | `weapons/sniper-rifle` | conservé |
| Sniper | Remington 700, McMillan TAC-50, M24, M40, M2010 ESR | — | retirés (variantes à réintroduire si pack snipers dédié) |
| Pistolet | **Walther P22** (`pistol_g19`) | `handguns/compact-pistol` | conservé (option Walther PPK) |
| Pistolet | **M1911** (`pistol_m1911`) | `steel-frame-pistol` | conservé |
| Pistolet | **Desert Eagle** (`deagle`) | `competition-pistol` | conservé (gros pistolet argenté) |
| Pistolet | **P226** (`pistol_p226`) | `target-pistol` | conservé (option Makarov PM) |
| Pistolet | **Glock 18** (`pistol_g18`) | `machine-pistol` | conservé (automatique) |
| Pistolet | Walther PPK (`glock`), Makarov PM (`usp`) | — | retirés (à réaffecter si tu préfères PPK/Makarov) |
| Pistolet | — | `derringer` | nouveau « Derringer » |
| Pistolet | — | `flintlock-pistol` | nouveau « Pistolet à silex » (oldtown/marché) |
| Pistolet | — | `flare-gun` | nouveau « Pistolet de détresse » (signal/largage) |
| Revolver | **Model 629** (`rev_m629`) | `scoped-hunting-revolver` | conservé |
| Revolver | **Detective Special** (`rev_detective`) | `snub-nose-revolver` | conservé |
| Revolver | **Peacemaker** (`rev_peacemaker`) | `western-revolver` | conservé |
| Revolver | Colt Python, Colt Anaconda | — | retirés |
| Lourd/mêlée | — | `rocket-launcher` | nouveau (selon système d'armes lourdes) |
| Lourd/mêlée | — | `hand-grenade` | équipement (mappe le système grenade actuel) |
| Lourd/mêlée | — | `combat-knife` | nouveau (mêlée) |
| Lourd/mêlée | — | `sci-fi-blaster` | réservé événement/éditeur (hors thème Sable II) |
| Prop | — | `leather-holster` | prop éditeur/armurerie |

- Total cible : **29 armes** (2 fusils/snipers + 6 PM/PDW + 6 fusils à pompe + 8 pistolets
  + 3 revolvers + 4 lourd/mêlée) + holster. Les armes « nouveau » peuvent être livrées en
  éditeur/butin d'abord si le système de combat ne les gère pas encore (lance-roquettes,
  mêlée, blaster).
- **Accessoires** : les 14 Guns50 → 12 Vinish :
  - lunettes `scope-1/2/3` → `rifle-scope`, `red-dot-sight`, `holographic-sight`, `prism-sight` ;
  - silencieux `silencer-1/2/3/long/short` → `rifle-suppressor` (1 modèle, variantes = stats) ;
  - `flashlight` → `weapon-light`, `grip` → `vertical-foregrip`, `bipod` → `folding-bipod` ;
  - `bayonet` → intégré au couteau de combat / retiré ; `stock`, `tripod` → retirés ;
  - nouveaux : `curved-rifle-magazine`, `pistol-magazine`, `drum-magazine`,
    `shotgun-shell-bandolier` (props/butin, et visuels de chargeur si on les monte).
- **Données à adapter** : `data/weapons.json` (roster, `starting_loadout`, `bases`),
  `silenced_audio`, audio par arme (`audio.json` reste à 188 sons tant qu'on réutilise les
  sons existants), `test_data` / `test_audio_registry` / `arena --smoke`.

### 4.2 Audio des armes (politique validée)
- **On réutilise d'abord les sons déjà présents** dans data/audio.json (188 sons, 41 armes,
  tirs, mécanismes, rechargements, variantes silenced_audio) en les mappant par **archétype** :
  pistolet / pistolet automatique, revolver, fusil d'assaut, PM/PDW, fusil à pompe à pompe,
  fusil à pompe semi-auto, sniper/bolt-action, lance-roquettes, grenade, couteau, silencieux.
- Les armes sans équivalent sonore parfait (flare gun, flintlock/derringer, fusils à levier,
  etc.) réutilisent le son le plus proche dans un premier temps ; **l'utilisateur pourra
  fournir des sons supplémentaires plus tard** si un besoin précis manque (tirs, mécanismes,
  rechargements). Aucun nouveau son n'est obligatoire pour le Lot 1/2.

### 4.3 Intégration first-person (viewmodel)
- Les GLB Vinish sont **statiques avec pièces mobiles par nœuds** (pas de squelette ni
  d'animations) : canon +Z, crosse vers le bas, échelle réelle.
- Par arme : caler la position main/caméra (hip + ADS), le point de bouche, le guidon/viseur,
  la taille à l'écran ; piloter les nœuds pour les animations procédurales (recul, culasse
  `Slide`/`Charging_Handle`/`Bolt`, chargeur `Magazine`, pompe `Fore_End`, barillet
  `Cylinder`, `Hammer`, `Barrels` pour les fusils à verrou, `Rocket`).
- Skins : le système actuel cible les noms de matériaux Guns50 ; ajouter les matériaux
  Vinish (`Gun_Steel`, `Anodized_Black`, `Polymer_Black`, `Polymer_Tan`, `Rubber`,
  `Gun_Dark`, `Lens`, `Dot_Red`…) à la table de correspondance des skins ou prévoir des
  overrides par arme.
- Guns50 (41 GLB + 14 attachments) et Quaternius sont **conservés** dans le dépôt pendant
  toute la migration (rollback possible), puis déplacés/archivés seulement après validation.

---

## 5. Lots de migration (par étapes)

### Lot 0 — Cadrage (ce document)
- [x] Plan de migration Vinish + inventaire + mapping armes proposé + règles licence/CC0.

### Lot 1 — Arsenal Vinish pilote (Vague 1)
1. Récupérer les 4 packs d'armes/accessoires (URLs à fournir : `handguns`,
   `shotguns-and-submachine-guns`, `ammo-scopes-and-attachments` ; `weapons` déjà connu :
   `https://models.vinish.dev/weapons/weapons.zip`, 1,59 Mo) + signaler si des packs
   dédiés « fusils d'assaut / snipers / mitrailleuses / explosifs / mêlée » existent.
2. Vendoriser dans `godot/assets/models/vinish/<pack>/` + `LICENSE.txt` / `CREDITS.txt` /
   aperçus, créer `godot/data/vinish_assets.json` (manifeste).
3. Ajouter les 4 packs à la bibliothèque du **mode Création F8** (catégories « Vinish »)
   pour test visuel live.
4. Intégrer **5 armes pilotes** en first-person : `assault-rifle` (M4A1), `sniper-rifle`
   (AWP), `tactical-pump-shotgun` (Mossberg 590), `compact-smg` (MP9), `compact-pistol`
   (Walther P22/P22) + `red-dot-sight`/`rifle-scope` pour tester le montage.
   Calibrer viewmodel/ADS/muzzle/animations par nœuds ; captures avant/après.
5. Validation : `arena --smoke`, `test_data`, captures, 60 fps.

### Lot 2 — Roster complet & renommage
1. Intégrer les 29 armes + 12 accessoires + holster (vendorisés), créer/mettre à jour
   `weapons.json` selon le mapping validé (noms conservés/renommés/nouveaux/retirés).
2. Adapter le loadout, la boutique, les skins (matériaux Vinish) et l'audio (sons existants
   réutilisés par catégorie).
3. Captures de chaque arme pour valider les noms (tableau §4.1 ajusté si besoin).
4. Mettre à jour tests (`test_data`, `test_audio_registry`, smoke) et docs/crédits.
5. Anciens Guns50 supprimés après validation des armes Vinish (les fichiers manifestes et
   crédits sont conservés) ; Quaternius documenté comme secours CC0, fichiers remplacés supprimés.

### Lot 3 — Décor & props Sable II (Vague 2)
1. Récupérer les packs prioritaires : `desert-town`, `war-zone`, `palms`,
   `military-trucks-and-4x4s`, `airport-ground-vehicles`, `game-props`, `street-props`,
   `kiosks-and-newsstands`, `hotel-room`, `rocks-and-terrain`, `trees-and-plants`.
2. Remplacer progressivement les GLB Innerscene/Quaternius utilisés par Sable II
   (`maps.json glb_props`, `_add_*` du générateur, `_build_distant_terrain`) en gardant le
   Quaternius (secours CC0 documenté) en dernier recours, puis suppression des anciens GLB.
3. Contrôler chaque modèle : tris, matériaux (fusion/alias), collision, échelle, ancrage
   au sol, budget chunk ; rebake 36 chunks + captures + bench.

### Lot 4 — Bâtiments / POI & éditeur
1. Décision à valider : conserver nos bâtiments visitables procéduraux (recommandé) et
   utiliser Vinish pour l'habillage/décor autour, ou adapter des coques Vinish en
   extérieurs + intérieurs procéduraux (découpe d'ouvertures, escaliers, collisions).
2. Enrichir le mode Création F8 : catalogue Vinish complet, catégories par pack, crédits
   affichés, favoris ; sauvegarde inchangée (`sable_editor_layout.json`).
3. Intégrer les éléments validés dans le générateur/bake.

### Lot 5 — Terrains Vinish & autres cartes
1. Récupérer `terrain-maps` (Golden Dunes, Table Mesa Desert, Emerald Island, Snow Peak
   Range, Northern Fjord, Blue Glacier Bay…) et éventuellement d'autres packs.
2. Prototyper **une carte séparée** (ex. désert Table Mesa/Golden Dunes ou Atoll Emerald
   Island) : import GLB, conversion heightmap 321×321 → HeightMapShape3D, POI/routes à plat
   générés par-dessus, streaming ; ne pas toucher Sable II tant que non validé.
3. Option : ré-échantillonner une heightmap Vinish dans notre grille 10 m pour une variante
   de Sable II / décor lointain.

### Lot 6 — Nettoyage & crédits finaux
1. Supprimer les anciens assets remplacés (Guns50/Innerscene/Quaternius) et les doublons ;
   garder les originaux Vinish + licences, et la note de ressource CC0 Quaternius.
2. Finaliser `ASSETS_CREDITS.md`, l'écran de crédits en jeu, `MANIFEST`, `README`,
   `PLAN_MIGRATION.md`, `TODO-PLAN.md`, `0.PROJECT_MAP.md`, `data/README.md`.
3. Bench final 60 fps, tests complets, version + commit + push.

---

## 6. Manifeste & crédits (modèle)

`godot/data/vinish_assets.json` (exemple) :
```json
{
  "schema": 1,
  "license": "CC BY 4.0",
  "source": "https://vinish.dev/free-3d-models/",
  "packs": {
    "weapons": {
      "source_url": "https://vinish.dev/free-3d-models/weapons",
      "archive": "https://models.vinish.dev/weapons/weapons.zip",
      "downloaded": "2027-01-01",
      "items": [
        {
          "file": "res://assets/models/vinish/weapons/assault-rifle.glb",
          "title": "Assault Rifle",
          "tris": 13447,
          "bytes": 631260,
          "parts": ["Rifle", "Magazine", "Charging_Handle"],
          "sha256": "…",
          "credit": "\"Assault Rifle\" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0",
          "modified": false,
          "status": "a_integrer"
        }
      ]
    }
  }
}
```
Statuts : `telecharge` → `inspecte` → `vendorise` → `teste_f8` → `integre` → `valide`
(ou `rejete` / `archive`).

Crédits : section **Vinish.dev (CC BY 4.0)** dans `ASSETS_CREDITS.md` listant chaque modèle
utilisé (titre + modifié le cas échéant) ; section **Quaternius (CC0)** conservée ;
Poly Haven (CC0) conservé ; Innerscene (CC0) tant qu'il en reste.

---

## 7. Risques & points de vigilance
- **Bâtiments Vinish monoblocs sans intérieurs** : ne pas casser la jouabilité (POI
  visitables) ; notre générateur reste la base pour l'intérieur.
- **Budget/perf** : 9 chunks visibles, ~1 Go vidéo ; chaque lot doit repasser le bench 60 fps
  et les budgets chunks. Les packs « Premium » lourds sont hors budget par défaut.
- **Skins/accessoires** liés aux matériaux Guns50 : table de correspondance à adapter.
- **Compteurs de tests** (41 armes / 188 sons) à mettre à jour quand le roster change.
- **Site jeune / provenance** : vendoriser, hash, garder licences ; ne pas dépendre du site
  au runtime ; ne pas prendre des packs hors thème (fantasy, dinosaures, food…).
- **Quaternius CC0** : fichiers supprimés au fur et à mesure des remplacements ; garder la
  documentation (source + licence) pour y recourir ponctuellement si un pack Vinish manque.
- **CC BY 4.0** : ne pas oublier le crédit « modifié » si décimation/recoloration/fusion.

---

## 8. Prochaine action (dès validation de ce plan)
**Lot 1, étape 1** — fournir les URLs/ZIP des packs :
1. `handguns` — `https://vinish.dev/free-3d-models/handguns`
2. `shotguns-and-submachine-guns` — `https://vinish.dev/free-3d-models/shotguns-and-submachine-guns`
3. `ammo-scopes-and-attachments` — `https://vinish.dev/free-3d-models/ammo-scopes-and-attachments`
4. `weapons` — déjà inspecté (`https://models.vinish.dev/weapons/weapons.zip`)
5. Me dire s'il existe des packs dédiés **fusils d'assaut / fusils de précision /
   mitrailleuses / lance-roquettes & explosifs / armes de mêlée** (et leurs URLs) pour
   conserver plus de noms d'armes actuels.


---

## 9. Avancement
- **Lot 0** : plan rédigé et poussé (`08f5dcf`).
- **Lot 1 — étape 1 (01/01/2027)** : 58 GLB Vinish vendorisés dans `godot/assets/models/vinish/`
  (~16,2 Mo) pour les 5 packs (`weapons` 10, `handguns` 12, `shotguns-and-submachine-guns` 12,
  `ammo-scopes-and-attachments` 12, `rifles` 12), `LICENSE.txt`/`CREDITS.txt` par pack +
  `CREDITS_ALL.txt` + `godot/data/vinish_assets.json`, crédits ajoutés dans `ASSETS_CREDITS.md`,
  catégories « Vinish — <Pack> » ajoutées au mode Création F8 (import Godot OK, 58 `.import`).
  Ajout du pack `rifles` (12) le même jour : 58 GLB au total, le roster cible passe à ~41 armes
  Vinish (29 armes/accessoires + 12 fusils) ; noms inventés par défaut ou anciens noms si
  l'apparence correspond, specs estimées par archétype réel, audio réutilisé par archétype
  (sons existants, compléments possibles fournis plus tard par l'utilisateur). Prochaine étape : captures des
  modèles + 5 armes pilotes first-person (Lot 1 étapes 2-4).

- **Lot 1 — étapes 2-4 (01/01/2027, v0.12.0)** :
  - **5 armes pilotes Vinish en first-person** (mêmes ids/stats/sons en attendant le Lot 2) :
    `ar_m4a1` → `weapons/assault-rifle.glb`, `awp` → `weapons/sniper-rifle.glb`,
    `shotgun` → `shotguns-and-submachine-guns/tactical-pump-shotgun.glb`,
    `uzi` → `shotguns-and-submachine-guns/compact-smg.glb`,
    `usp` → `handguns/compact-pistol.glb`. Orientation +Z (rotation 180°), bouche +Z moyenne
    des sommets avant (`_find_muzzle_local_z`), textures/PBR d'origine conservées
    (`apply_weapon_materials(..., keep_textures=true)`), previews menu adaptées (profil +
    lobby), `GameData` accepte les chemins `res://` absolus. Captures viewmodel validées
    (M4A1, AWP, Mossberg 590, MP9, pistolet compact) + `arena --smoke` OK.
  - **Grenades & mines Vinish** : pack `grenades-and-mines` (10 GLB) vendorisé → total
    **68 GLB** ; `ExplosivesData` migré : `he`→frag-grenade, `frag`→pineapple-grenade,
    `m24`→stick-grenade, `flash`→flashbang-grenade, `smoke`→smoke-grenade,
    `mine`→anti-tank-mine, `claymore`→directional-mine, `flare`→handguns/flare-gun ;
    restent CC0 (pas d'équivalent Vinish) : `molotov`, `c4`, `pipe_bomb`. Anciens GLB
    remplacés supprimés (5 armes Guns50 + 8 explosifs/racine), Quaternius/Innerscene non
    remplacés conservés pour l'instant.
  - **Lien de soutien Vinish** : bouton lien « Soutenir Vinish.dev — modèles 3D CC BY 4.0 »
    dans le lobby (bas) et dans le panneau Bibliothèque du mode Création F8, + lien dans
    `ASSETS_CREDITS.md` et `CREDITS_ALL.txt`.
  - **Veille personnages** : `base-bodies` (12 corps 65 os, 94–104k tris) + `animation-library`
    (143 clips, 11 GLB) + vêtements possibles sur le même squelette (pas encore de pack
    « dressed sets » téléchargeable) — documenté §3.5 pour une migration ultérieure des
    personnages ; Quaternius CC0 conservé pour les bots en attendant.

- **Lot 2 — clôture armes (01/01/2027, v0.13.0)** : les **41 emplacements d'armes** utilisent
  désormais tous un modèle **Vinish** (37 modèles uniques + variantes réutilisées pour les
  familles M4/AK/ bullpup/revolvers) — plus aucun GLB Guns50 dans `assets/models/weapons/`
  (50 fichiers supprimés : 36 armes + 14 accessoires). IDs/stats/sons/loadouts/tests conservés
  pour la compatibilité ; renommages pour coller à l'apparence : `glock` → Derringer,
  `pistol_g19` → Pistolet à silex, `sg_870` → Fusil semi-auto, `sg_1897` → Fusil à deux coups,
  `sg_ithaca` → Fusil superposé, `sg_shortstock` → Fusil à chargeur, `mp5` → MP5SD,
  `smg_mat49` → Micro SMG. Mapping principal : AK/battle-rifle, AKS/wooden-carbine,
  Vityaz/compact-pdw, Draco/survival-rifle, M4/assault-rifle, bullpups/bullpup-rifle,
  SMG (compact-smg, compact-pdw, micro-smg, folding-stock-smg, suppressed-smg), shotguns
  (tactical-pump, semi-auto, side-by-side, over-under, short-coach, magazine), snipers
  (sniper-rifle, bolt-action, scoped-hunting, marksman, target), pistoles (compact, steel-frame,
  competition, target, machine, derringer, flintlock), revolvers (snub-nose, western,
  scoped-hunting). Les 12 accessoires Vinish sont vendorisés mais le système d'accessoires
  reste « bientôt » (pas de montage physique). Tests complets OK.

- **Lot 2b — armes dédoublonnées & confort de visée (01/01/2027, v0.14.0)** :
  - **Dédoublonnage** : 10 armes en doublon de GLB supprimées (41 → **31 armes**) :
    `ar_fal`, `ar_g3a3` (doublons battle-rifle), `ar_m16a4`, `ar_mk18`, `ar_xm177` (assault-rifle),
    `bp_aug_a3`, `bp_tavor` (bullpup-rifle), `sn_m82` (marksman-rifle), `rev_python` (western-revolver),
    `rev_anaconda` (scoped-hunting-revolver). Test `test_data` vérifie désormais l'unicité des GLB.
  - **Réticule procédural retiré de toutes les armes** (`_build_optic()` plus appelé) : la visée
    ADS s'aligne sur la mire/l'optique déjà présente sur le modèle. **`sn_700` (Bolt Action
    Rifle, sans lunette) passe en visée mire** (`has_scope=false`, `ads_fov=38`).
  - **Manette** : `Y` = arme suivante (2 armes), `LB` = arme précédente, `X` = interaction /
    boutique / coffre, `Croix bas` = recharger, `RB` = grenade létale, `Croix gauche` = tactique ;
    HUD/aide, `test_keybinds`, `test_audio_registry` (31 armes) et smoke alignés.
  - **12 packs vêtements/accessoires/EPI/casques Vinish vendorisés** (142 GLB, total **210 GLB /
    18 packs, ~217 Mo**) : `jackets-and-coats`, `shirts-and-tops`, `pants-shorts-and-skirts`,
    `hats-and-caps`, `masks`, `shoes`, `boots-and-heels`, `glasses-and-sunglasses`,
    `safety-gear`, `helmets`, `suits-and-uniforms`, `dresses` — manifeste, crédits CC BY,
    catalogue F8 automatique.
- **Lot 2c — apparence, optiques & personnages (01/01/2027, v0.15.0)** :
  - **Noms d'armes alignés sur l'apparence** (31 noms génériques, plus de fausses marques) :
    `ak47`→Fusil de bataille, `ar_m4a1`→Fusil d'assaut, `ar_aks74u`→Carabine en bois,
    `ar_m16a1`→Fusil de survie, `bp_aug_a1`→Fusil bullpup, `uzi`→PM compact,
    `smg_mp9`→PDW compact, `smg_ump45`→PM à crosse pliante, `mp5`→PM silencieux,
    `shotgun`→Fusil à pompe tactique, `awp`→Fusil de précision, `sn_700`→Fusil à verrou,
    `sn_awm`→Fusil de chasse à lunette, `sn_m24`→Fusil de tireur d'élite, `sn_svd`→Fusil de tir,
    `pistol_g18`→Pistolet automatique, `usp`→Pistolet compact, `pistol_m1911`→Pistolet tout acier,
    `pistol_p226`→Pistolet de tir, `deagle`→Pistolet de compétition,
    `rev_m629`→Revolver de chasse à lunette, `rev_detective`→Revolver compact,
    `rev_peacemaker`→Revolver western (descriptions FR/EN actualisées).
  - **Modes de tir** : `ak47` (Battle Rifle, semi-auto), `ar_aks74u` (Wooden Carbine, semi-auto)
    et `ar_m16a1` (Survival Rifle) passent en **semi-automatique** (`auto=false`) ; `ar_m4a1`
    (fusil d'assaut) et `bp_aug_a1` (bullpup) restent automatiques.
  - **Optiques & verre** : `optic: "red_dot"` pour `ar_m4a1`, `bp_aug_a1`, `smg_mp9`,
    `smg_ump45`, `deagle` (ADS aligné sur le centre réel du verre, verre `Lens`/`Optic_Glass`
    remplacé par un verre translucide teinté à la place de la texture noire) ; `rev_m629` passe
    en lunette (`has_scope=true`, `ads_fov=30`). Mires fer (`sn_700`, etc.) : le réticule HUD
    reste affiché pendant l'ADS ; lunettes : masque scope + réticule.
  - **24 réticules HUD** (`scripts/ui/reticle_styles.gd`) : 12 styles lunette (G4, G4 IL,
    G4 IL Drop, HSI CQB, HSI, MOA IL, BR IL, BRW IL, PLR IL, MIL, Plex, LRi Pro) + 12 styles
    optique/point rouge (2 MOA Dot, 3PW4, 3PW-MOA, 6.5 Creedmoor, Ballistic 3X, Ballistic 5X,
    Ballistic Circle Dot, Ballistic CQ, Ballistic CQ 1X, Ballistic Dot, Ballistic E2, Ballistic E3).
    Attribution : AWP→G4 IL, Fusil de chasse à lunette→Plex, Fusil de tireur d'élite→MIL,
    Fusil de tir→LRi Pro, Revolver de chasse→HSI CQB ; Fusil d'assaut→Ballistic Dot,
    Bullpup→3PW4, PDW compact→Ballistic CQ 1X, PM à crosse pliante→2 MOA Dot,
    Pistolet de compétition→Ballistic Circle Dot. **Déblocage XP de réticules en plus façon
    Warzone : piste prévue plus tard** (données `stats.reticle` déjà par arme).
  - **`base-bodies` + `animation-library` vendorisés** (23 GLB, total **233 GLB / 20 packs,
    ~281 Mo**) : 12 corps 65 os + 11 GLB d'animations (143 clips). Constat §3.7 : corps en
    T-pose, vêtements statiques A-pose à recaler par pièce → éditeur de perso faisable
    (mannequin A-pose + skinning offline pour l'opérateur animé).
  - **Armes Vinish** : aucun clip d'animation fourni ; les parties mobiles (Slide, Bolt,
    Cylinder, Hammer, Magazine, Charging_Handle, Barrels, Cock/Frizzen…) sont des nœuds
    séparés avec pivots → animations procédurales possibles (à ajouter plus tard).
- **Lot 2d — Casual Man en jeu + escaliers (01/01/2027, v0.16.0)** :
  - **Lobby** : l'aperçu opérateur passe du soldat Quaternius au **Vinish Casual Man**
    (`premium-heroes-and-creatures/man-casual.glb`, 65 os, tenue de base, clips
    Idle/Walk/Run/Wave/Talk/Thumbs Up), textures d'origine conservées (palette militaire non appliquée).
  - **FPS** : bras et mains visibles (`scripts/player/viewmodel_arms.gd`) — seuls Arm_L / Arm_R du
    Casual Man sont affichés, attachés au gun_root (suivent ADS/recul/sway). **Repères poignets** :
    les os RightHand / LeftHand sont alignés sur des ancres calculées depuis l'AABB réelle de l'arme
    + nœuds du modèle (Magazine = poignée pistolet / puits de chargeur, Fore_End = pompe), main droite
    posée exactement sur la poignée, main gauche sur le garde-main ; clips Rifle/Pistol
    Idle-Aim-Shoot-Reload. Test objectif `tests/test_viewmodel_arms.gd` :
    **31/31 armes, dR=0.000 (poignet droit sur la poignée), dL ≤ 0.025**.
  - **Optiques** : verre translucide (Lens / Optic_Glass) ; caches noirs internes retirés sur
    `folding-stock-smg` et `bullpup-rifle` (crédit `, modifié`) ; ADS mire fer recentrée
    (`best_top + 0.0515`) après la régression de la vue AK.
  - **Manette** : X = recharger hors comptoir/coffre (X reste l'interaction près d'un
    comptoir/coffre), vérifié au smoke arena.
  - **`stairs-and-ladders` vendorisé** (12 GLB) — total **22 packs / 246 GLB / ~292 Mo**.

- **Lot 3 (piste validée) — Éditeur de personnage** : voir §3.7.

### 3.6 Vague 6 — Drones (demande d'info, plus tard)
- Pack **`premium-drones`** : 10 drones (folding camera, fast racing, parcel delivery, crop
  spraying, search & rescue, fixed-wing survey, underwater, heavy lift, light show, tiny
  indoor), **18 173–54 472 tris**, 1,5–5,1 Mo, **3 LODs** (scène 0, LOD1, LOD2), collisions
  convexes par partie, clips d'animation (rotors, décollage, vol, atterrissage, pince/caméra…),
  matériaux sans skin/bones → nodes only, mètres, +Y, face +Z, CC BY 4.0.
- **Vue caméra façon Warzone** : faisable en Godot (caméra embarquée du drone, bascule
  caméra joueur/drone, overlay HUD type flux vidéo, batterie/portée, marqueur, sortie/rappel).
  À planifier comme lot dédié (gameplay + contrôles + HUD) après les lots en cours ; modèle
  conseillé : Folding Camera Drone (25 607 tris) ou Tiny Indoor / Search & Rescue.

### 3.7 Éditeur de personnage & adaptation des vêtements (Lot 3, piste validée)
- **Vendorisé** : `base-bodies` (12 corps, 12 GLB, 65 os, T-pose, 94–104k tris, 4 clips) et
  `animation-library` (11 GLB, 143 clips, 65 os) + 12 packs vêtements/accessoires/EPI/casques
  (142 GLB). Total 20 packs / 233 GLB (~281 Mo), manifeste + crédits CC BY + catalogue F8.
- **Constat technique mesuré (sonde sur `base-bodies/man-average.glb`)** :
  - Corps de base : **T-pose**, bras horizontaux à y≈1,424 m, envergure ≈1,84 m, 65 os
    (Hips/Spine/Spine1/Spine2/Neck/Head…LeftHand/RightHand…LeftToeBase), 4 clips intégrés.
  - Vêtements : **maillages statiques A-pose** (bras abaissés ~35–40°), **pas de skin/joint**,
    origine au sol (ex. trench-coat 1,04 × 0,33 × 1,05 m ; t-shirt 0,85 × 0,27 × 0,72 m ;
    pantalon 0,38 × 0,28 × 0,95 m) → il faut **décaler verticalement chaque pièce** (le
    vêtement ne partage pas l'origine du corps) et **poser le corps en A-pose** pour l'aperçu.
  - Chaussures : 2 nœuds `Left_Shoe`/`Right_Shoe` ; lunettes : `Temple_L`/`Temple_R` ; casques
    et masques : sous-nœuds animables (visière, masque facial, plumes, lampes, écouteurs).
- **Oui, on peut les adapter aux personnages de base** — 3 niveaux :
  1. **Aperçu éditeur/lobby (rapide, 60 fps)** : mannequin statique en A-pose (poser le
     squelette 65 os en A-pose ou plat de pose dédié), placement par slots avec **ancrages
     par catégorie** (chapeau/casque → `Head`/`HeadTop_End`, masque/lunettes → `Head`, haut →
     `Neck`/`Spine2`/`Hips`, bas → `Hips`, chaussures → `Foot`/`ToeBase`), offsets verticaux
     mesurés par pièce ; bras/épaules alignés sur l'A-pose des vêtements. Aucune déformation.
  2. **Opérateur animé (lobby vivant, bots plus tard)** : skinning **offline** des vêtements
     sur le squelette 65 os (poids ≤ 4/sommet, bind en A-pose, scripts Python/Godot headless,
     pas besoin de Blender) ; binding rigide par os pour chapeaux/masques/lunettes/chaussures
     (objets rigides) ; les 143 clips de l'animation-library s'appliquent alors directement.
  3. **Budget** : ne charger que le corps choisi + les pièces équipées (~1 corps 95–104k tris
     + 5–8 pièces), LOD/décimation pour les bots (garder Quaternius CC0 en secours) ; le F8
     garde tout le catalogue (233 GLB) sans limite pratique.
- **Éditeur (lobby / onglet OPÉRATEURS)** : mannequin 3D tournant, slots (corps, haut/veste,
  bas, chaussures, chapeau/casque, masque, lunettes, EPI/sécurité, tenue complète), sélection
  par catégorie avec aperçu direct, palette de couleurs, sauvegarde `ProfileStore`
  (`body_id`, `outfit_*`). **Déblocages XP façon Warzone** (réticules supplémentaires,
  tenues/casques) : à brancher sur le niveau joueur ensuite.
