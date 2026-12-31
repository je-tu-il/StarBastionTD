# Game Design Document (GDD) — StarBastionTD

> **Genre** : Stylized Sci-Fi / Fantasy Tower Defense (inspiré des hits Roblox *Tower Defense Simulator* & *Anime Defenders*).
> **Plateformes** : PC (souris/clavier) + Mobile (placement tactile + HUD responsive).
> **Langues** : Français 🇫🇷 & Anglais 🇬🇧 (commutable à chaud).

---

## 1. Core Loop (Boucle de 30 secondes)

```
Choisir Carte & Difficulté → Placer des Tourelles 3D le long du chemin (aperçu portée vert/rouge)
        │
        ▼
Les vagues d'ennemis avancent → Les tourelles visent, tirent (lasers, givre, mortier, railgun) & gagnent de l'Or
        │
        ▼
Améliorer les tours (Niv. 1→4) + Déclencher la Frappe Orbitale sur les Boss → Gagner des Étoiles & Gemmes
        │
        ▼
Invoquer/Débloquer de nouvelles Tours + Reroll des Traits (Mythique!) → Retenter en Difficile / Cauchemar / Infini
```

---

## 2. Systèmes de Rejouabilité & Rétention

- **6 Tours uniques (Niv. 1 → 4 en match)** :
  1. **Laser Turret** *(Débloquée)* — Tir rapide précis à longue portée.
  2. **Frost Spire** *(Débloquée)* — Ralentit les ennemis en zone (chill -35% à -55%).
  3. **Mortar Cannon** *(150 Gemmes)* — Gros dégâts explosifs de zone (AoE).
  4. **Tesla Coil** *(350 Gemmes)* — Arcs électriques en chaîne sur plusieurs cibles.
  5. **Star Farm** *(450 Gemmes)* — Génère de l'Or bonus à chaque vague pour financer les tours end-game.
  6. **Void Railgun** *(900 Gemmes)* — Rayon perforant massif anti-Boss.
- **Système de Traits (Reroll avec Gemmes)** : Chaque tour peut recevoir un Trait persistant (*Aucun*, *Swift +18% Cadence*, *Deadly +22% Dégâts*, *Sniper +25% Portée*, *Golden +25% Or*, *Overlord +35% DMG & +15% Cadence & +15% Portée*).
- **2 Cartes & 3 Difficultés + Mode Infini (Endless)** :
  - **Vallée d'Émeraude** (chemin en S fluide, idéal pour démarrer).
  - **Citadelle d'Obsidienne** (chemin double virage serré, récompenses +25%).
  - **Normal (×1.0)**, **Difficile (×1.6)**, **Cauchemar (×2.5)** — 15 vagues structurées (Boss aux vagues 5, 10, 15) puis bascule optionnelle en **Mode Infini** avec scaling exponentiel !
- **Contrôles QoL Pro** : Vitesse **1× / 2×**, **Auto-Skip Vague**, changement de priorité de cible (*First / Strongest / Closest*), bouton **Frappe Orbitale** (compétence active serveur toutes les 35s), vente de tour (remboursement 70%).
- **Quêtes, Cadeaux de session & Codes Promo** : 10 quêtes progressives, 4 cadeaux chronométrés et 5 codes (`BASTION2026`, `TOWER`, `LASER`, `VOID`, `ENDLESS`).

---

## 3. Direction Artistique (DA)

- **Style visuel** : **Stylized Vibrant Sci-Fi / Neon Low-Poly** (silhouettes nettes, faisceaux lumineux, contraste sombre/néon ultra lisible en vue de dessus).
- **Ambiance (`Lighting`)** : Crépuscule cosmique (`ClockTime = 17.4`, `Atmosphere` indigo/cyan, `BloomEffect`, `ColorCorrectionEffect`, `SunRaysEffect`).

---

## 4. Liste des Assets 3D

### A. Procédural / Luau (`MapBuilder.luau` + `AssetLoader.luau`)
- Arène complète jouable immédiatement (chemin balisé, portail d'entrée ennemi, **Bastion Core** protégé avec barre de PV 3D, plateformes de placement, décors néon/rochers/cristaux, tourelles 3D articulées, 6 types d'ennemis dont Boss géant).

### B. Hero Assets 3D IA (`kaggle-3d-pipeline`, GPU T4)
Exportés dans `assets/3d/` (`*_roblox.glb` & `*_roblox.obj`, ≤ 8 000 triangles, pivot `Y = 0`) :
1. `laser_turret` — Tourelle laser sci-fi stylisée cyan/acier.
2. `frost_tower` — Flèche de givre cristalline lumineuse.
3. `mortar_cannon` — Canon mortier lourd stylisé or/orange.
4. `mech_boss` — Méga-Boss Mecha de siège blindé.

---

## 5. Architecture Client / Serveur & Anti-Cheat

- **Serveur autoritaire (`ServerScriptService`)** :
  - `DataManager.luau` : `DataStoreService` (`pcall` + retry + fallback Studio + `BindToClose` + auto-save 90s) persistant les Gemmes, Victoires, Meilleure Vague, Tours débloquées, Traits, Quêtes et Codes Promo.
  - `MapBuilder.luau` : Génère dynamiquement la carte sélectionnée (chemin, waypoints, Bastion Core, portail spawn, décors, Lighting).
  - `TowerManager.luau` : Valide les placements (distance au chemin, espacement entre tours, budget Or, limite max de tours), gère les améliorations Niv. 1→4, la vente, les priorités de ciblage et le tir serveur autoritaire.
  - `WaveManager.luau` : Gère la boucle de match (lobby → vagues 1..15 → Endless), le mouvement des ennemis le long des waypoints, les effets de gel, les Boss, la Frappe Orbitale, les dégâts au Bastion Core et les récompenses de fin de partie.
  - `Economy.luau` : Gère la méta-économie (achat de tours, reroll de Traits, quêtes, cadeaux, codes promo, langue, sélection carte/difficulté).
  - `SelfTest.luau` : Auto-test runtime au démarrage dans Studio.
- **Client réactif (`StarterPlayerScripts`)** :
  - `PlacementController.luau` : Aperçu fantôme 3D + cercle de portée vert/rouge au sol (souris PC + tap tactile Mobile) + sélection d'une tour existante pour l'inspecter/améliorer/vendre.
  - `EffectsController.luau` : Faisceaux laser, ondes de givre, explosions mortier, arcs Tesla, rayon orbital géant, nombres de dégâts flottants, camera shake, sons + toggle Mute.
  - `UIController.luau` : HUD complet en match + Lobby (Barre de Vague & PV du Bastion, Barre d'achat des 6 Tours, Panneau Inspecteur de Tour, Boutique Méta & Traits, Quêtes, Cadeaux/Codes, 1×/2×, Auto-Skip, Frappe Orbitale, FR/EN).
