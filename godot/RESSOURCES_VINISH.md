# Ressources Vinish.dev repérées pour les cartes

Veille documentaire du **02/01/2027** — ressources externes proposées par l'utilisateur pour les cartes Godot (Sable II, Alpes de Givre, Métropole, Atoll Perdu).

> **Statut : documentées uniquement, non téléchargées et non intégrées au projet.** Aucun fichier de ces packs n'est présent dans `godot/assets/` ni référencé dans `godot/data/`. Ce document sert de référence pour une intégration ultérieure éventuelle.

## Licence et crédits (commun à toutes les pages)

- Auteur : **vinish.dev** — https://vinish.dev/free-3d-models/
- Licence : **Creative Commons Attribution 4.0 International (CC BY 4.0)** — https://creativecommons.org/licenses/by/4.0/
- Usage personnel et commercial autorisé, modification autorisée ; **seule condition : créditer**.
- Format de crédit par modèle : `"Titre du modèle" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0` (+ `, modifié` si recoloré/décimé/fusionné).
- Chaque GLB contient son propre crédit dans le champ glTF `asset.copyright` ; chaque ZIP fourni contient un `CREDITS.txt`.
- En cas d'intégration, ajouter les crédits correspondants dans `ASSETS_CREDITS.md` (section Vinish.dev, CC BY 4.0).

## Vue d'ensemble

| # | Ressource | Page | Contenu | Volumétrie indicative |
| ---: | :--- | :--- | :--- | :--- |
| 1 | Ground and Terrain Textures | https://vinish.dev/free-3d-models/ground-textures | 24 textures PBR sans couture 2048×2048, 1 GLB chacune | 1,4 à 2,4 m par tuile |
| 2 | Terrain Tiles | https://vinish.dev/free-3d-models/terrain-tiles | 14 tuiles de terrain 2 m raccordables (GLB/glTF/OBJ/STL) | 20 802 à 33 509 triangles ; 534 Ko à 1,0 Mo |
| 3 | Off-Road 4x4s | https://vinish.dev/free-3d-models/offroad-4x4s | 12 véhicules tout-terrain à roues séparées | 49 196 à 184 853 triangles ; 1,0 à 5,3 Mo |
| 4 | Premium Living Trees | https://vinish.dev/free-3d-models/premium-living-trees | 10 arbres animés avec LOD1/LOD2 et collisions | 33 951 à 257 252 triangles ; 3,0 à 19,3 Mo |
| 5 | Premium Blooming Flowers | https://vinish.dev/free-3d-models/premium-blooming-flowers | 10 fleurs animées avec LOD1/LOD2 et collisions | 25 232 à 59 868 triangles ; 3,3 à 10,1 Mo |
| 6 | Premium Power Machines | https://vinish.dev/free-3d-models/premium-power-machines | 10 machines de production d'énergie animées | 27 872 à 118 083 triangles ; 2,2 à 6,2 Mo |
| 7 | Premium Buses | https://vinish.dev/free-3d-models/premium-buses | 10 bus et autocars animés | 138 777 à 337 757 triangles ; 7,8 à 17,5 Mo |
| 8 | Premium Snow Machines | https://vinish.dev/free-3d-models/premium-snow-machines | 10 engins de neige et de ski animés | 24 692 à 210 355 triangles ; 1,2 à 10,4 Mo |
| 9 | Premium Campers | https://vinish.dev/free-3d-models/premium-campers | 10 camping-cars, caravanes et habitats mobiles animés | 31 048 à 232 296 triangles ; 3,0 à 12,8 Mo |
| 10 | Premium Farm Machines | https://vinish.dev/free-3d-models/premium-farm-machines | 10 machines agricoles animées | 25 508 à 145 736 triangles ; 3,0 à 13,1 Mo |
| 11 | Farm Buildings | https://vinish.dev/free-3d-models/farm-buildings | 12 bâtiments de ferme (GLB/OBJ/STL) | 946 à 15 780 triangles ; 190 à 587 Ko |
| 12 | Suburban Houses | https://vinish.dev/free-3d-models/suburban-houses | 12 maisons de banlieue (GLB/OBJ/STL) | 2 481 à 12 126 triangles ; 343 Ko à 1,0 Mo |
| 13 | Windmills and Watermills | https://vinish.dev/free-3d-models/windmills-and-watermills | 10 moulins et roues à eau (GLB/OBJ/STL) | 1 264 à 6 076 triangles ; 208 à 522 Ko |
| 14 | Shaders | https://vinish.dev/free-3d-models/shaders | Shaders **three.js** (océan, cascade, feu, lave, bouclier, hologramme, toon, portail, herbe) | 1 fichier par shader ; 5 à 6 Ko environ |

---

## 1. Ground and Terrain Textures

Page : https://vinish.dev/free-3d-models/ground-textures

- **24 textures PBR sans couture**, 2048 × 2048 px, **un seul fichier GLB par texture** avec le matériau prêt à l'emploi.
- Pour Godot 4 : importer le GLB, récupérer son matériau sur le sol et régler l'échelle UV (la page indique aussi l'usage Three.js avec `material.map.repeat` + anisotropic 8).
- Contenu (nom — surface réelle couverte par une tuile) :
  - **Lush Green Grass** — 1,6 × 1,6 m
  - **Dry Savanna Grass** — 2 × 2 m
  - **Wildflower Meadow** — 1,8 × 1,8 m
  - **Autumn Leaves** — 1,5 × 1,5 m
  - **Pine Forest Floor** — 1,4 × 1,4 m
  - **Mossy Stones** — 1,8 × 1,8 m
  - **Swamp Water** — 2 × 2 m
  - **Cracked Dry Mud** — 2 × 2 m
  - **Wet Mud and Puddles** — 2 × 2 m
  - **Farm Soil Rows** — 2,4 × 2,4 m
  - **Beach Sand and Shells** — 1,4 × 1,4 m
  - **Desert Sand Ripples** — 2,4 × 2,4 m
  - **River Pebbles** — 1,4 × 1,4 m
  - **Grey Gravel** — 1 × 1 m
  - **Old Cobblestone** — 1,8 × 1,8 m
  - **Garden Flagstones** — 2,2 × 2,2 m
  - **Forest Dirt Path** — 2 × 2 m
  - **Red Canyon Rock** — 2,4 × 2,4 m
  - **Fresh Snow** — 2 × 2 m
  - **Cracked Lake Ice** — 2,4 × 2,4 m
  - **Glowing Lava** — 2,4 × 2,4 m (avec carte d'émission pour les fissures)
  - **Basalt Columns** — 2,4 × 2,4 m
  - **Alien Planet Ground** — 1,8 × 1,8 m
  - **Crystal Cave Floor** — 1,6 × 1,6 m

## 2. Terrain Tiles

Page : https://vinish.dev/free-3d-models/terrain-tiles

- **14 tuiles de terrain de 2 m** qui se raccordent : bords plats à 0,4 m de hauteur, bords surélevés à 1,4 m ; tuiles d'eau au même niveau et ruisseau raccordable aux deux extrémités.
- Formats : **GLB, glTF, OBJ, STL**. 20 802 à 33 509 triangles ; 534 Ko à 1,0 Mo par tuile.
- Contenu : **Grass Terrain Tile** (2×2×0,54 m), **Sand Terrain Tile** (2×2×0,43 m), **Snow Terrain Tile** (2×2×0,48 m), **Cobblestone Terrain Tile** (2×2×0,40 m), **Farmland Terrain Tile** (2×2×0,47 m), **Dirt Path Straight Tile** (2×2×0,54 m), **Dirt Path Corner Tile** (2×2×0,54 m), **Dirt Path Junction Tile** (2×2×0,55 m), **Water Edge Terrain Tile** (2×2×0,81 m), **Pond Terrain Tile** (2×2×0,85 m), **Stream Terrain Tile** (2×2×0,54 m), **Grass Slope Terrain Tile** (2×2×1,53 m, pente d'un niveau), **Rock Cliff Terrain Tile** (2×2×1,54 m, falaise de 1 m), **Rock Cliff Corner Tile** (2×2×1,54 m, angle de falaise).
- Note d'usage : 21 à 34 k triangles par tuile de 2 m = trop lourd pour couvrir une grande carte ; à réserver à des détails locaux (mares, ruisseaux, falaises, chemins).

## 3. Off-Road 4x4s

Page : https://vinish.dev/free-3d-models/offroad-4x4s

- **12 modèles** en GLB/glTF/OBJ/STL, 49 196 à 184 853 triangles, 1,0 à 5,3 Mo ; échelle réelle (1,84 à 2,35 m de large, 3,53 à 6,15 m de long, 1,64 à 3,49 m de haut), posés sur y = 0.
- Roues séparées : chaque modèle a des nœuds `Wheel` ×4 (pivot au moyeu), `Steering_Wheel`, parfois `Spare_Wheel` / `Spare_Wheel_1` / `Spare_Wheel_2`.
- Téléchargement en deux ZIP : partie 1 (modèles 1–6, 14,0 Mo) et partie 2 (modèles 7–12, 12,2 Mo) :
  - https://vinish-models.pages.dev/offroad-4x4s/offroad-4x4s-part-1.zip
  - https://vinish-models.pages.dev/offroad-4x4s/offroad-4x4s-part-2.zip
- Liste des modèles :
  - **Expedition 4x4** — 180 598 tris, 5,3 Mo, 2,29 × 5,07 × 2,55 m (toit de tente rigide, auvent, plaques de désensablement, treuil, jerricans, snorkel, échelle)
  - **Rock Crawler** — 64 724 tris, 1,0 Mo, 2,31 × 4,80 × 1,89 m (châssis tubulaire, arceau cage, sièges baquets, treuil)
  - **Soft-Top 4x4** — 174 753 tris, 5,0 Mo, 2,29 × 4,95 × 2,11 m (toit toile souple, pare-buffle treuil, rampe de phares)
  - **Winch Truck** — 147 976 tris, 4,0 Mo, 2,29 × 6,15 × 2,48 m (dépanneuse, grue A-frame, treuil avant)
  - **Expedition Truck** — 159 059 tris, 4,4 Mo, 2,29 × 6,10 × 3,49 m (camper 4×4, galerie de toit, échelle)
  - **Desert Pre-Runner** — 184 853 tris, 5,0 Mo, 2,29 × 5,72 × 2,09 m (pickup dune, arceau avec 2 roues de secours, barre de phares)
  - **Overland Pickup** — 162 833 tris, 4,6 Mo, 2,29 × 5,81 × 2,41 m (pickup avec tente de toit, coffres latéraux, auvent)
  - **Overland SUV** — 161 889 tris, 4,4 Mo, 2,35 × 5,00 × 2,30 m (SUV bleu, tente de toit, auvent, barre de phares)
  - **Ranger 4x4** — 181 016 tris, 5,2 Mo, 2,29 × 4,93 × 2,56 m (patrouille blanche/verte, gyrophares, pare-buffle, jerricans)
  - **Sand Buggy** — 49 196 tris, 1,2 Mo, 2,35 × 4,10 × 1,64 m (buggy de dune, arceau léger, pneus arrière à lamelles)
  - **Side-by-Side** — 51 822 tris, 1,0 Mo, 1,84 × 3,53 × 1,82 m (UTV 2 places avec benne)
  - **Safari 4x4** — 175 453 tris, 5,0 Mo, 2,29 × 4,86 × 2,54 m (toit pop-up sur toile, plaques, snorkel, roue de secours)

## 4. Premium Living Trees

Page : https://vinish.dev/free-3d-models/premium-living-trees

- **10 arbres animés** en GLB/glTF/OBJ/STL, 33 951 à 257 252 triangles, 3,0 à 19,3 Mo ; scènes **LOD1** et **LOD2** fournies (mêmes noms de pièces suffixés `_LOD1`/`_LOD2`) + scène **Collision** (un hull convexe par pièce, `extras.part`).
- Pas de peaux ni d'os (nœuds uniquement), animations prêtes : vent, saisons, croissance, chute, faune (écureuil, oiseaux, hibou, aigle, crabe, pic), chute de fruits/flocons, etc. Exemples de clips cités : `Breeze`, `Spring Comes`.
- Modèles :
  - **Cherry Blossom Tree** — 183 553 tris, 14,6 Mo, 6,27 × 6,26 × 6,07 m (pétales, oiseaux, lanternes en papier)
  - **Old Oak Tree** — 180 513 tris, 13,3 Mo, 7,03 × 7,02 × 8,31 m (balançoire, écureuil, glands, automne)
  - **Red Maple Tree** — 130 000 tris, 11,0 Mo, 5,81 × 5,95 × 7,56 m (feuilles rouges en tourbillon)
  - **Weeping Willow** — 257 252 tris, 19,3 Mo, 6,20 × 6,04 × 5,20 m (branches pendantes, mare, lucioles)
  - **Apple Tree** — 182 267 tris, 13,4 Mo, 4,82 × 4,84 × 5,42 m (fleurs, pommes, panier)
  - **Coconut Palm** — 33 951 tris, 3,0 Mo, 6,70 × 6,70 × 6,61 m (îlot de sable, noix de coco, crabe)
  - **Giant Redwood** — 201 855 tris, 14,3 Mo, 13,24 × 13,39 × 30,24 m (tunnel dans le tronc, brume, aigle)
  - **Snowy Pine Tree** — 152 578 tris, 11,9 Mo, 5,19 × 5,29 × 8,12 m (neige, pommes de pin, hibou)
  - **Silver Birch** — 124 479 tris, 10,4 Mo, 4,29 × 4,48 × 7,79 m (feuilles, pic)
  - **Baobab Tree** — 120 076 tris, 9,8 Mo, 7,58 × 8,44 × 8,34 m (saisons sèche/pluie, fleurs nocturnes)

## 5. Premium Blooming Flowers

Page : https://vinish.dev/free-3d-models/premium-blooming-flowers

- **10 fleurs animées** en GLB/glTF/OBJ/STL, 25 232 à 59 868 triangles, 3,3 à 10,1 Mo ; **LOD1/LOD2** + scène **Collision** par pièce, sans peaux ni os.
- Animations : ouverture pétale par pétale, fermeture la nuit, vent/pluie, pollinisateurs (abeilles, papillon, colibri, grenouille), graines qui s'envolent… Exemples de clips cités : `Breeze`, `Blooms`.
- Modèles :
  - **Giant Sunflower** — 57 682 tris, 4,4 Mo, 1,70 × 1,85 × 2,33 m (tourne vers le soleil, graines)
  - **Red Rose Bush** — 59 868 tris, 7,6 Mo, 1,16 × 1,16 × 0,98 m (épines, roses qui s'ouvrent)
  - **Water Lily Pond** — 40 232 tris, 4,0 Mo, 1,60 × 1,60 × 0,55 m (nénuphars, grenouille, ondes)
  - **Spring Tulips** — 30 954 tris, 4,3 Mo, 0,80 × 0,80 × 0,60 m (9 tulipes colorées, ouverture en vague)
  - **Hibiscus Bush** — 54 322 tris, 4,8 Mo, 1,24 × 1,24 × 0,99 m (fleurs, colibri)
  - **Pink Peony** — 39 884 tris, 6,3 Mo, 1,04 × 1,04 × 0,72 m (pétales en couches, pluie)
  - **Potted Orchid** — 25 232 tris, 3,3 Mo, 0,56 × 0,48 × 0,69 m (orchidée en pot qui tourne)
  - **Dandelion** — 47 910 tris, 10,1 Mo, 0,54 × 0,54 × 0,37 m (fleurs jaunes, aigrettes qui s'envolent)
  - **Lavender Bush** — 56 790 tris, 7,8 Mo, 1,00 × 1,00 × 0,70 m (épis violets, trois abeilles)
  - **Spring Daffodils** — 38 552 tris, 4,6 Mo, 0,72 × 0,72 × 0,53 m (jonquilles qui percent la neige)

## 6. Premium Power Machines

Page : https://vinish.dev/free-3d-models/premium-power-machines

- **10 machines d'énergie animées** en GLB/glTF/OBJ/STL, 27 872 à 118 083 triangles, 2,2 à 6,2 Mo.
- Modèles : **Water Turbine**, **Wind Turbine with Open Top**, **Nuclear Reactor Core**, **Steam Turbine**, **Wave Power Machine**, **Oil Pump Jack**, **Old Water Wheel**, **Sun-Tracking Solar Panel**, **Diesel Generator**, **Battery Storage Station**.

## 7. Premium Buses

Page : https://vinish.dev/free-3d-models/premium-buses

- **10 bus et autocars animés** en GLB/glTF/OBJ/STL, 138 777 à 337 757 triangles, 7,8 à 17,5 Mo par modèle (pack très lourd).
- Modèles : **Double-Decker Bus**, **Electric City Bus**, **Long Bendy Bus**, **Luxury Touring Coach**, **Sleeper Coach**, **Open-Top Tour Bus**, **Airport Shuttle Bus**, **Classic 1950s Bus**, **Small Minibus**, **Party Bus**.

## 8. Premium Snow Machines

Page : https://vinish.dev/free-3d-models/premium-snow-machines

- **10 engins de neige et de ski animés** en GLB/glTF/OBJ/STL, 24 692 à 210 355 triangles, 1,2 à 10,4 Mo.
- Modèles : **Slope Groomer**, **Touring Snowmobile**, **Snow Blower Truck**, **Snow Plough Truck**, **Tracked Snow Coach**, **Snow Cannon**, **Chairlift Station**, **Gondola Cabin Station**, **Ice Resurfacer**, **Rescue Snow Sled**.

## 9. Premium Campers

Page : https://vinish.dev/free-3d-models/premium-campers

- **10 véhicules/habitats animés** en GLB/glTF/OBJ/STL, 31 048 à 232 296 triangles, 3,0 à 12,8 Mo.
- Modèles : **Classic Camper Van**, **Luxury Motorhome**, **Pop-Up Caravan**, **Off-Road Camper**, **Teardrop Trailer**, **Converted Bus**, **Tiny House on Wheels**, **Roof Tent 4x4**, **Folding Camper**, **Houseboat**.

## 10. Premium Farm Machines

Page : https://vinish.dev/free-3d-models/premium-farm-machines

- **10 machines agricoles animées** en GLB/glTF/OBJ/STL, 25 508 à 145 736 triangles, 3,0 à 13,1 Mo ; animations prêtes (conduite, récolte, labour, pulvérisation, déchargement du grain, enroulement des bottes), **LOD** et **collisions**.
- Modèles : **Loader Tractor**, **Combine Harvester**, **Round Baler**, **Turnover Plough**, **Folding Seed Drill**, **Crop Sprayer**, **Forage Harvester**, **Potato Harvester**, **Grain Trailer with Auger**, **Bale Wrapper**.

## 11. Farm Buildings

Page : https://vinish.dev/free-3d-models/farm-buildings

- **12 bâtiments de ferme** en GLB/glTF/OBJ/STL, 946 à 15 780 triangles, 190 à 587 Ko chacun (très léger, adapté à une intégration en nombre).
- Modèles : **Gambrel Barn** (13,00 × 20,00 × 10,72 m ; 2 010 tris ; 509 Ko), **Country Farmhouse** (2 447 tris ; 587 Ko), **Machine Shed**, **Horse Stable**, **Grain Bin**, **Corn Crib**, **Pig Pen**, **Cattle Shelter**, **Polytunnel**, **Farm Water Tower**, **Poultry House**, **Hay Barn**.

## 12. Suburban Houses

Page : https://vinish.dev/free-3d-models/suburban-houses

- **12 maisons de banlieue** en GLB/glTF/OBJ/STL, 2 481 à 12 126 triangles, 343 Ko à 1,0 Mo par modèle (très léger).
- Modèles : **Ranch House** (17,80 × 15,21 × 5,94 m ; 5 173 tris ; 717 Ko), **Split-Level House** (4 467 tris ; 666 Ko), **Colonial House**, **Duplex House**, **Cape Cod House**, **Craftsman Bungalow**, **Tudor Style House**, **Modern Farmhouse**, **Saltbox House**, **Dutch Colonial House**, **Foursquare House**, **Mid-Century Modern House**.

## 13. Windmills and Watermills

Page : https://vinish.dev/free-3d-models/windmills-and-watermills

- **10 modèles** en GLB/glTF/OBJ/STL, 1 264 à 6 076 triangles, 208 à 522 Ko chacun (très léger).
- Modèles : **Open Trestle Post Mill**, **Brick Tower Mill**, **Smock Mill**, **Jib Sail Windmill**, **Overshot Water Wheel**, **Undershot Water Wheel**, **Timber Watermill**, **Farm Windpump**, **Garden Windmill**, **Millstone Set**.

## 14. Shaders (three.js)

Page : https://vinish.dev/free-3d-models/shaders

- Shaders prêts à l'emploi pour **three.js** uniquement (pas des assets Godot) : **océan, cascade, feu, lave, bouclier d'énergie, hologramme, rendu toon, portail et herbe**.
- 1 fichier par shader (environ 5 à 6 Ko), chaque shader expose 5 à 6 réglages ; CC BY 4.0.
- Pour Godot 4 : **non utilisables directement**, à porter en shaders spatiaux (`canvas_item`/`spatial`) ou à traiter comme simples références visuelles (eau animée de Sable II déjà en shader Godot, herbe/lave éventuellement).

---

## Notes pour une intégration ultérieure (non réalisée)

- **Téléchargement** : chaque page fournit les GLB (et parfois des ZIP groupés, ex. `offroad-4x4s-part-1.zip` / `part-2.zip`) ; aucun téléchargement n'a été effectué pour ce document.
- **Godot 4** : les GLB s'importent comme scènes ; pour alléger les gros modèles, utiliser `godot/tools/compress_glb.py` (déjà utilisé pour les GLB du projet) et privilégier les scènes LOD1/LOD2 des arbres et fleurs.
- **Budgets des cartes** : Sable II est découpée en chunks avec un budget indicatif de 160 nœuds / 120 000 triangles / 10 GLB / 10 lampes par chunk (voir `README.md` et `0.PROJECT_MAP.md`). Les packs lourds (bus 139–338 k tris, arbres 130–257 k tris, machines 25–185 k tris, tuiles 2 m à 21–34 k tris) ne doivent pas être instanciés en masse sans LOD/bake ; les packs `farm-buildings`, `suburban-houses`, `windmills-and-watermills` (≈ 1–16 k tris) sont les plus légers.
- **Crédits** : ajouter chaque modèle réellement intégré dans `ASSETS_CREDITS.md` avec le crédit CC BY 4.0 correspondant (et mention `, modifié` le cas échéant).

### Piste performance : simplifier les textures sans perdre en qualité

- **Résolution adaptée à l'usage** : les textures de sol 2048 px peuvent descendre à **1024 px** (voire 512 px pour les sols lointains ou peu détaillés) ; le carrelage répété et la distance de vue compensent largement. Garder 1024 px pour les surfaces proches (murs, véhicules au premier plan) et réserver 2048 px aux cas vitrine.
- **Normales moins gourmandes** : carte de normales en 512 px généralement suffisante quand l'albédo est en 1024 px ; éviter le JPEG très compressé sur les normales (artefacts de relief), préférer PNG/WebP sans perte ou compression VRAM.
- **Compression VRAM dans Godot** : à l'import, activer les mipmaps + `compress/mode = VRAM Compressed` (BC1/BC3/S3TC sur desktop, à vérifier visuellement sur `gl_compatibility`), avec `anisotropic_filtering_level` modéré (le projet est déjà à 3). Réduit fortement la mémoire GPU et les temps de chargement.
- **Regrouper les canaux** : empaqueter AO / rugosité / métallicité dans une seule texture (ORM) quand le matériau le permet ; partager les matériaux entre tuiles/variantes pour limiter les changements d'état et les draw calls.
- **Géométrie avant textures** : pour les `terrain-tiles` (21–34 k triangles par tuile de 2 m), le coût dominant est géométrique ; les réserver à des détails locaux. Pour les arbres/fleurs, utiliser LOD1/LOD2 ; pour les bâtiments légers (`farm-buildings`, `suburban-houses`, `windmills-and-watermills`), le surcoût est faible.
- **Outil existant** : `godot/tools/compress_glb.py` redimensionne déjà les textures embarquées des GLB (512 px max et JPEG qualité 82 par défaut, options `--max`, `--quality`, `--backup`) ; à utiliser avec contrôle visuel avant/après et en relançant `godot --headless --path godot --import`.

## Mise a jour 02/01/2027 — packs premium integres

Les packs **premium** Vinish.dev suivants (pages `/free-3d-models/premium-<slug>`, CC BY 4.0,
telechargement direct `https://vinish-characters.pages.dev/<cat>/<slug>.glb`) sont vendorises en
GLB optimises dans `godot/assets/models/vinish/premium-*` (voir `data/vinish_assets.json` et
`ASSETS_CREDITS.md`) : living-trees, blooming-flowers, gardens, natural-wonders, vehicles,
work-vehicles, buses, aircraft, boats, farm-machines, street-machines, survival-camp,
medieval-village, sci-fi-base-machines, lab-machines, mining-giants, garage-and-fuel,
pirate-island, trains, factory-machines. Les 6 sets PBR de sol (`desert-sand-ripples`,
`beach-sand-shells`, `red-canyon-rock`, `old-cobblestone`, `cracked-dry-mud`, `grey-gravel`) sont
extraits dans `godot/assets/textures/vinish/sable/`.
