# StarBastionTD — Stylized Sci-Fi Roblox Tower Defense

![StarBastionTD Thumbnail](assets/ui/thumbnail.png)

> **Un jeu Roblox Tower Defense complet, testé automatiquement et 100% jouable dès l'ouverture dans Roblox Studio** : placement 3D interactif avec anneau de portée, 6 tours uniques évolutives (Niv. 1 → 4), 6 Traits rerollables (jusqu'à **Mythique Overlord**), 2 cartes jouables, 3 difficultés + **Mode Infini (Endless)**, vitesse **1×/2×**, **Auto-Skip**, compétence active **Frappe Orbitale**, 10 quêtes, cadeaux, codes promo et HUD multilingue **FR / EN**.

---

## Concept & Core Loop

1. **Déployer & Positionner** : Sélectionne une tour (raccourcis `1`–`6` ou barre tactique) et clique hors du chemin lumineux avec aperçu fantôme vert/rouge en direct.
2. **Défendre & Améliorer** : Tes tourelles visent et tirent automatiquement (Lasers, Givre AoE, Mortier explosif, Éclairs Tesla en chaîne, Réacteur Solaire, Canon Railgun Néant). Clique sur n'importe quelle tour pour l'améliorer (**Niv. 1 → 4**), changer sa priorité (*Premier / Plus fort / Plus proche*) ou la vendre (70%). Déclenche la **Frappe Orbitale** pour pulvériser les vagues de Boss !
3. **Optimiser & Rejouer** : Dépense tes **Gemmes** pour débloquer les 6 tours, **Reroll des Traits** permanents, tenter les difficultés **Difficile (×1.6)** et **Cauchemar (×2.5)** sur **Vallée d'Émeraude** ou **Citadelle d'Obsidienne**, et pousser au-delà de la vague 15 en **Mode Infini (∞)**.

---

## Tester en 2 clics

### Option 1 — Ouvrir le fichier compilé (immédiat)
1. Double-clique sur **`StarBastionTD.rbxl`** pour l'ouvrir dans **Roblox Studio**.
2. Clique sur **Play (`F5`)** — la carte, la Vague 1 et le HUD tactique démarrent automatiquement (avec `[StarBastionTD SelfTest] PASS (6/6 checks)` dans *Output*).

### Option 2 — Live-Sync Rojo
```powershell
rojo serve
```

### Lancer la suite de tests automatisés
```powershell
python tests/run_tests.py
```

---

## Importer les 4 Hero Assets 3D IA (30 secondes)

Importe `laser_turret_roblox.glb`, `frost_tower_roblox.glb`, `mortar_cannon_roblox.glb` et `mech_boss_roblox.glb` depuis `assets/3d/`, renomme-les **`LaserTurret`**, **`FrostTower`**, **`MortarCannon`** et **`MechBoss`**, puis glisse-les dans **`ReplicatedStorage → CustomModels`** (voir [`assets/ASSETS_MANIFEST.md`](assets/ASSETS_MANIFEST.md)).
