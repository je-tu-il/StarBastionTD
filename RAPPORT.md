# Rapport — StarBastionTD (Passe Rejouabilité & Compétition)

## Ce qui a été implémenté

### 1. Mode Infini & Traits de vagues
- `src/ReplicatedStorage/Config/GameConfig.luau` :
  - `GameConfig.GetWaveDefinition(waveNumber, seed)` réécrite en fonction **pure et déterministe** générant les vagues 1..15 et infinies (16+), avec Boss toutes les 5 vagues, **plafond strict à 60 ennemis** par vague (tout dépassement est transféré en multiplicateur de PV) et courbe exponentielle au-delà de la vague 15 pour que la partie finisse toujours par se perdre.
  - 5 traits de vagues dès la vague 6 (1 vague sur 3) : **Rapides**, **Blindés** (lasers divisés par 2), **Nuée** (plus d'ennemis, moins de PV), **Régénérants** (+3,5 % PV/s), **Dorés** (double or), annoncés **avant** pendant la pause dans la carte Vague et en toast.
- `src/ServerScriptService/WaveManager.luau` : à la victoire vague 15, passage en phase `VictoryChoice` proposant **« Continuer en infini »** (conserve tours, or, cartes et score) ou **« Nouvelle partie »**.

### 2. Cartes de Pouvoir (20 cartes, 3 raretés)
- `src/ReplicatedStorage/Config/PowerCards.luau` : 20 cartes (`Commun`, `Rare`, `Légendaire`) aux effets structurants : *Laser Perforant*, *Éclat Glacial*, *Mortier Incendiaire*, *Surcharge Tesla (+3 rebonds, -20 % portée)*, *Bâtisseur Express (1re tour gratuite/vague)*, *Château Foudroyant*, *Intérêts Dorés (+8 % plafonnés)*, *Sous-Munitions*, *Arc Paralysant*, *Tir Vital*, *Contagion*, *Glace Fragile*, *Tambours de Guerre*, *Récolte Dorée*, *Chasseur de Géants*, *Atelier Économe*, *Optiques Longues*, *Cadence Vive*, *Primes de Chasse*, *Maçons du Bastion*.
- `src/ServerScriptService/PowerCardManager.luau` : tirage de 3 cartes (ou 4 avec Labo, toujours 3 et déterministe en Défi du jour) après les vagues 2, 5, 8, 11, 14 puis toutes les 3 vagues, pause garantie d'au moins 15 s, auto-sélection serveur à la fin de la pause, effets appliqués par joueur dans `TowerManager.luau` et `WaveManager.luau`.
- `src/StarterPlayer/StarterPlayerScripts/UI/Panels/PowerCardModal.luau` & `HUD.luau` : fenêtre de choix + rangée d'icônes des cartes actives en haut au centre.

### 3. Difficultés & Avant-partie
- `GameConfig.DIFFICULTIES` : **Facile**, **Normal** (réglage actuel par défaut), **Difficile** (débloquée en gagnant Normal), **Cauchemar** (débloquée en gagnant Difficile).
- `src/StarterPlayer/StarterPlayerScripts/UI/Panels/PreMatchModal.luau` : fenêtre claire d'avant-partie (difficulté, aperçu équipe, Défi du jour, gros bouton **JOUER** utilisable immédiatement sans rien régler).

### 4. 4 nouvelles tours à débloquer & Équipe (4 ou 5 tours)
- `src/ReplicatedStorage/Config/Towers.luau` & `src/ReplicatedStorage/Modules/AssetLoader.luau` : 4 nouvelles tours (4 niveaux chacune, modèles procéduraux arrondis SmoothPlastic soignés) : **Sniper** (très longue portée, cible le plus fort), **Poison** (venin cumulable + zone), **Ferme Dorée** (or chaque vague, 3 max), **Étendard Royal** (buff dégâts/portée aux tours voisines).
- `src/ServerScriptService/TowerManager.luau` & `ProgressionManager.luau` : déblocage définitif en Étoiles, sélection d'équipe (4 tours, 5 après Renaissance), vérification serveur de l'équipe active et du plafond de 3 Fermes.

### 5. Progression, Labo & Renaissance
- `src/ReplicatedStorage/Config/ProgressionConfig.luau`, `Modules/ReplayLogic.luau`, `ServerScriptService/ProgressionManager.luau` :
  - Étoiles gagnées à chaque partie même perdue (~15 en vague 8 perdue en Normal, 60 pour une victoire vague 15 en Normal) + XP & Niveau.
  - 6 améliorations permanentes du **Labo** en Étoiles : *Or de départ*, *Remparts du Château*, *Puissance des Tours*, *Optiques de Portée*, *Revente Avantageuse*, *4e Carte de Pouvoir*.
  - **Renaissance** dès le niveau 10 (sans plafond) : remet niveau, Étoiles et Labo à zéro, conserve tours, compagnons, records et difficultés ; octroie `+50 %` Étoiles/XP permanent par rang, un **5e emplacement d'équipe** dès la 1re Renaissance, une **aura de personnage** et une **couleur prestige du château** visibles des autres joueurs.
- `src/StarterPlayer/StarterPlayerScripts/UI/Panels/LabModal.luau` : onglets Labo + Renaissance montrant explicitement *Tu perds / Tu gardes / Tu gagnes* avant validation.

### 6. Compagnons (12 compagnons, garantie Épique / 20)
- `src/ReplicatedStorage/Config/Companions.luau`, `ProgressionManager.luau`, `AssetLoader.luau`, `CompanionVisuals.luau`, `TeamModal.luau` : 12 compagnons sur 3 raretés (`Commun 65 %`, `Rare 27 %`, `Épique 8 %`), tirage en Étoiles (`40`), doublon = niveau +1 (`+15 %` bonus), compteur de garantie Épique sur 20 tirages, compagnon équipé flottant en 3D à côté du personnage (repli procédural + détection de `PetFox`/`PetSlime`/`PetDragon` dans `ReplicatedStorage.Assets`).

### 7. Défi du jour & Classements (OrderedDataStore + IA honnêtes + Panneau 3D)
- `src/ReplicatedStorage/Modules/ReplayLogic.luau` & `ServerScriptService/LeaderboardManager.luau` :
  - Défi du jour : même graine (`os.time() // 86400`), mêmes traits, mêmes cartes, équipe imposée de 4 tours, **tous les bonus permanents (Labo, Renaissance, Compagnon) désactivés**. Score basé sur le temps **simulé** (`MatchSimTime`) : la vitesse 2x ne donne aucun avantage de score.
  - Classements **« Aujourd'hui »** et **« Record infini »** (`wave * 1_000_000 + score`) sur `OrderedDataStore` avec fallback mémoire Studio, lecture cachée 120 s, écriture throttled 120 s / fin de partie via `pcall` + `UpdateAsync` max-keep.
  - Complétion sous 10 joueurs avec rivaux IA fixes tous étiquetés **`(IA)`** (jamais écrits en DataStore).
  - Affichage permanent du **prochain rival à dépasser** dans la carte Vague du HUD + annonce et son à chaque dépassement.
- `src/ServerScriptService/MapBuilder.luau` : ajout du grand panneau 3D `LeaderboardBoard` près du château (`(48, 0, 52)`), hors du chemin et des socles (également ajouté automatiquement si un `Map.rbxm` existant ne l'a pas encore).

### 8. Quêtes & Série 7 jours
- `src/ReplicatedStorage/Config/QuestsConfig.luau`, `ServerScriptService/QuestManager.luau`, `UI/Panels/QuestsModal.luau` : 14 quêtes (3 tirées par jour selon `os.time() // 86400`), série 7 jours croissante (15 à 150 Étoiles), réclamation unique vérifiée serveur, point rouge sur le bouton **Quêtes** du HUD dès qu'une récompense est prête.

### 9. Multijoueur coopératif, Votes & Fin de partie
- `src/ServerScriptService/VoteManager.luau`, `WaveManager.luau`, `TowerManager.luau`, `Main.server.luau` :
  - Points et dégâts par joueur, PV ennemis adaptés au nombre de joueurs (`1 + (N - 1) * 0,45`), mini-classement serveur en direct (uniquement à 2+ joueurs), podium en fin de partie.
  - Vote à la majorité à 2+ joueurs pour vitesse, recommencer, lancement/difficulté/Défi du jour et mode infini (exécution directe en solo).
  - Arrivée en cours de partie : or de départ adapté à la vague ; départ d'un joueur : suppression automatique de ses tours.
- `src/StarterPlayer/StarterPlayerScripts/UI/Panels/EndMatchModal.luau` : vague, score, Étoiles détaillées, badge *NOUVEAU RECORD*, barre vers le prochain déblocage, podium et boutons d'action.
- `src/ServerScriptService/SelfTest.luau` : contrôles automatisés de toute la logique pure et de la réconciliation des données.

---

## Liste exacte des champs de données ajoutés (`DataManager.luau`)

### Champs persistants (sauvegardés dans `DataStore` et réconciliés par défaut dans `DataManager.Reconcile`)
- `Stars: number` (défaut `0`)
- `Level: number` (défaut `1`)
- `XP: number` (défaut `0`)
- `Rebirths: number` (défaut `0`)
- `BestScore: number` (défaut `0`)
- `BestEndlessEncoded: number` (défaut `EncodeEndlessRecord(BestWave, BestScore)`)
- `BestDailyDay: number` (défaut `os.time() // 86400`)
- `BestDailyScore: number` (défaut `0`)
- `UnlockedDifficulties: { [string]: boolean }` (défaut `{ easy = true, normal = true, hard = false, nightmare = false }`)
- `UnlockedTowers: { [string]: boolean }` (défaut les 4 tours de départ à `true`)
- `Loadout: { string }` (défaut `{ "laser_turret", "frost_spire", "mortar_cannon", "tesla_coil" }`)
- `LabLevels: { [string]: number }` (défaut `0` pour chacune des 6 améliorations)
- `Companions: { [string]: number }` (défaut `{}`)
- `EquippedCompanion: string?` (défaut `nil`)
- `CompanionPity: number` (défaut `0`)
- `QuestDayId: number` (défaut `os.time() // 86400`)
- `QuestProgress: { [string]: number }` (défaut `{}`)
- `QuestClaimed: { [string]: boolean }` (défaut `{}`)
- `StreakDays: number` (défaut `0`)
- `LastStreakClaimDay: number` (défaut `0`)

### Champs de session (non persistants, réinitialisés par partie)
- `MatchScore: number`
- `MatchDamage: number`
- `MatchKills: number`
- `ActiveCards: { [string]: number }`
- `PendingCardOffer: { string }?`
- `FreeTowersLeftThisWave: number`
- `LastEndSummary: any?`

> Protection DataStore : un échec de lecture `GetAsync` marque le profil `loadFailedFlags[userId] = true` et interdit toute sauvegarde afin de ne jamais écraser une vraie sauvegarde.

---

## À supprimer
- Aucun fichier Luau à supprimer dans `src/`.

## Non vérifié
- Aucune commande terminal, compilation Rojo ni exécution Roblox Studio (Edit / Play) n'a été lancée (interdiction stricte des commandes terminal).
- À vérifier lors de l'exécution par l'orchestrateur :
  - compilation Rojo et absence d'erreur de syntaxe ou de typage Luau sur tous les nouveaux modules,
  - rendu visuel des 4 nouvelles tours procédurales (`Sniper`, `Poison`, `Farm`, `Banner`), des compagnons flottants et du panneau 3D `LeaderboardBoard` près du château (reconstruction de `assets/Map.rbxm` via `MapBuilder.Build`),
  - lisibilité et absence de chevauchement du HUD (4 boutons de menu, carte vague avec trait & rival, cartes actives, dock 4 ou 5 tours) et de chaque modale en `1563x858` et `844x390`,
  - comportement complet en Play Solo et Play Multijoueur (votes, Défi du jour, choix de cartes de pouvoir, victoire vague 15 -> mode infini, Renaissance, quêtes et classements).
- Sons : aucun ID inventé ; les effets utilisent uniquement les entrées déjà validées dans `src/ReplicatedStorage/Config/Sounds.luau`.
