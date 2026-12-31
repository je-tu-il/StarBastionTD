# Assets Manifest — StarBastionTD

Ce document recense les **4 Hero Assets 3D** générés sur GPU Kaggle (**≤ 8 000 triangles**, pivot centré au sol `Y = 0`) et les **assets UI** du jeu **StarBastionTD**.

---

## 1. Hero Assets 3D (`assets/3d/`)

> **Import en 30 secondes dans Roblox Studio :**
> 1. Ouvre `StarBastionTD.rbxl` dans Roblox Studio.
> 2. Clique sur **Import 3D** et importe les fichiers `*_roblox.glb` (ou `.obj`) depuis `assets/3d/`.
> 3. Renomme chaque modèle selon la colonne **Nom dans CustomModels** et glisse-le dans **`ReplicatedStorage → CustomModels`**.
> 4. Lance **Play (`F5`)** : `AssetLoader.luau` remplace instantanément les fallbacks procéduraux par tes modèles 3D !

| Asset | Fichiers (`assets/3d/`) | Nom dans `ReplicatedStorage/CustomModels` | Dimensions cibles (studs) | Rôle & Emplacement |
|---|---|---|---|---|
| **Laser Turret** | `laser_turret_roblox.glb` / `.obj` | `LaserTurret` | `5.5` studs | Tourelle Laser & Canon Railgun (`TowerManager.luau`) |
| **Frost Tower** | `frost_tower_roblox.glb` / `.obj` | `FrostTower` | `6.2` studs | Flèche de Givre AoE (`TowerManager.luau`) |
| **Mortar Cannon** | `mortar_cannon_roblox.glb` / `.obj` | `MortarCannon` | `5.8` studs | Canon Mortier Explosif (`TowerManager.luau`) |
| **Mech Boss** | `mech_boss_roblox.glb` / `.obj` | `MechBoss` | `9.5` studs | Méga-Boss Mécha de Siège (Vagues 5, 10, 15 & Infini — `WaveManager.luau`) |

---

## 2. Assets UI (`assets/ui/`)

| Fichier | Dimensions | Rôle |
|---|---|---|
| `thumbnail.png` | 1280 × 720 | Miniature officielle du jeu (Roblox Creator Hub & README) |
| `icon_laser.png` | 512 × 512 | Icône Tourelle Laser |
| `icon_frost.png` | 512 × 512 | Icône Flèche de Givre |
| `icon_mortar.png` | 512 × 512 | Icône Canon Mortier |
| `icon_orbital.png` | 512 × 512 | Icône Compétence Frappe Orbitale |
| `icon_gems.png` | 512 × 512 | Icône Gemmes Méta-Progression |
