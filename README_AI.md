# README_AI : contexte complet pour continuer le développement

## Projet
RiftWing, Godot **4.5.1**, GDScript, renderer `mobile` identique sur PC et Android. Textes du jeu en français. Modèles et sons générés par code ; textures et ciels CC0 de Poly Haven téléchargés par `tools/fetch_assets.sh` dans `assets/` (non versionné, le jeu reste fonctionnel sans). Demande d'origine : avion au-dessus de l'eau entre deux montagnes, obstacles, niveaux, 3 qualités graphiques, APK identique au PC avec contrôles tactiles, Releases "Build N".

## Carte
- `scenes/main.tscn` : un seul Node3D avec `scripts/main.gd`. Tout le reste est créé par code.
- `scripts/main.gd` : états `MENU PLAY PAUSE OVER WIN`, environnement/soleil, menus, HUD, boucle `_play(delta)` (sous-pas de collision), dégâts (3 boucliers), score, sauvegarde `user://riftwing.cfg`, `_apply_quality()`.
- `scripts/world.gd` : `setup(level, quality, seed)`, `height(x,z)` (terrain), morceaux de 120 m, forêts MultiMesh, eau qui suit l'avion, apparition des obstacles et anneaux, `collides(p,r)`. Table `Q` = réglages par qualité (cell, ahead, trees, water, waves, clouds).
- `scripts/obstacles.gd` : `build(type,z,rng)`, `animate`, `hits`. Types : bridge, cables, trees, rocks, arch, turbine, balloons.
- `scripts/levels.gd` : `get_level(i)` génère 100 niveaux (10 mondes, épreuve tous les 10) + infini (100).
- `scripts/menus.gd` : tous les écrans (principal, niveaux par monde, hangar, options, pause, fin).
- `scripts/plane.gd` : modèle, `fly()`, `hit_points()` (fuselage, nez, bouts d'aile).
- `scripts/touch.gd` : joystick flottant, BOOST, pause, safe area. Gestion par index de doigt (ne pas remplacer par des Button : le 2e doigt n'émule pas la souris).
- `scripts/sfx.gd` : sons synthétisés.
- `shaders/` : terrain (triplanaire, strates, herbe, neige, bord mouillé), water (somme de vagues, Fresnel, écume), sky (dégradé, soleil, nuages), cloud (billboards), post (grading, vignettage, grain, frange, flou de boost).

## Repère
L'avion avance vers **-Z**. x : -35..35 (montagnes à partir de ~37), y : 1.6..34, eau à y=0.

## Interface
`scripts/ui.gd` : palette, `button()` animé, `title()`, `appear()`. Toute nouvelle interface passe par lui. `scripts/hud.gd` : affichage en jeu.

## Boucle addictive
Mode infini : `Levels.endless(stage)`, +1 niveau tous les 700 m (`_next_stage`), monde changé tous les 5, bouclier rendu tous les 3, vitesse continue plafonnée à 115. Niveaux : vitesse strictement croissante, +25 % pendant le niveau. Fièvre (x5) : points doublés. L'espacement des obstacles garde ~1 s de réaction.
Anneaux et frôlements (`near_misses`) montent le combo (multiplicateur jusqu'à x8) et rechargent le boost. Étoiles : finir, sans choc, 60 % des anneaux. Pièces → peintures (`Jet.SKINS`). 4 qualités, Extrême par défaut (clé `gfx2`).

## Rendu
Haut est le défaut partout (clé de sauvegarde `gfx`). Reflets : `SubViewport` + caméra miroir (`_update_mirror`), eau sur le calque 2. Avion et décors : surfaces générées par `loft()` (obstacles.gd).
Piège Godot : pour un Control plein écran créé par code, utiliser `set_anchors_and_offsets_preset` (sinon taille nulle : ça a cassé le tactile de Build 1). `tests/smoke.gd` le vérifie.

## Recettes
- Nouvel obstacle : fonction `_nom(o,z,rng)` dans obstacles.gd, ajout au `match` de `build`, à la liste de `tests/smoke.gd`, puis aux `types` d'un niveau. Collisions en coordonnées monde : box `{t,min,max}`, sph `{t,c,r}`, cap `{t,a,b,r}`. Toujours laisser un passage.
- Niveaux : régler les formules de `get_level` ou la table `WORLDS`.
- Qualité : modifier `Q` (world.gd) et `_apply_quality()` (main.gd).

## Pièges GDScript
Ne pas nommer une constante comme un type natif (`Plane` est réservé : d'où `Jet`).
Pas de `:=` sur une valeur Variant (accès Dictionary/Array, `min`, `clamp`, `abs`) : typer explicitement ou utiliser `minf`, `clampf`, `absf`. Pas de `class_name` : les scripts sont liés par `preload`.

## CI (`.github/workflows/build.yml`)
Push sur `main` (hors `*.md`) : import → `tests/smoke.gd` → `tests/shots.gd` sous Xvfb (artefact `captures`) → numéro = plus grand tag `build-N` + 1 → export `Windows` (PCK embarqué) et `Android` (sans Gradle, `version/code` = N) → Release `Build N`. Échec sur `SCRIPT ERROR`, `SHADER ERROR`, `Parse Error`. Changer de version Godot : `GODOT_VERSION`, le nom `editor_settings-4.5.tres` et `config/features`.
Signature : secrets `ANDROID_KEYSTORE_*`, sinon clé en cache (instable à long terme).

## Inspiration visuelle
https://www.itsflxkzy.com/free/jet-prompts (six techniques : relief érodé, matériaux PBR, mer à vagues, diffusion atmosphérique, nuages volumétriques, finition film).
Fait ici en version temps réel allégée. Pistes : érosion hydraulique précalculée, réflexion miroir et sillage, vrais nuages volumétriques en qualité Haute, flou de mouvement par vélocité.

## Règles
Garder PC et Android identiques (mêmes fichiers, mêmes 3 qualités). Après tout changement visuel, regarder l'artefact `captures`. Mettre ce fichier à jour quand l'architecture change.
