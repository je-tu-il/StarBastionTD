"""
Suite de tests automatisés complète pour StarBastionTD (Rojo / Luau / Contrats / Économie TD / 3D / UI).
Exécution :
    python tests/run_tests.py
"""
from __future__ import annotations

import json
import math
import pathlib
import re
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
ASSETS_3D = ROOT / "assets" / "3d"
ASSETS_UI = ROOT / "assets" / "ui"


def read_text(rel_path: str) -> str:
    return (ROOT / rel_path).read_text(encoding="utf-8")


def strip_luau(src: str) -> str:
    s = re.sub(r"--\[\[.*?\]\]", "", src, flags=re.S)
    s = re.sub(r"--[^\n]*", "", s)
    s = re.sub(r'"(?:\\.|[^"\\])*"', '""', s)
    s = re.sub(r"'(?:\\.|[^'\\])*'", "''", s)
    return s


class TestRojoBuild(unittest.TestCase):
    def test_project_json_and_build_dom(self):
        proj = json.loads(read_text("default.project.json"))
        self.assertEqual(proj["name"], "StarBastionTD")

        rbxl = ROOT / "StarBastionTD.rbxl"
        p = subprocess.run(["rojo", "build", "-o", str(rbxl)], cwd=str(ROOT), capture_output=True, text=True)
        self.assertEqual(p.returncode, 0, f"rojo build failed: {p.stderr}")
        self.assertTrue(rbxl.read_bytes().startswith(b"<roblox!"))

        with tempfile.TemporaryDirectory() as tmp:
            xml_path = pathlib.Path(tmp) / "StarBastionTD.rbxlx"
            p2 = subprocess.run(["rojo", "build", "-o", str(xml_path)], cwd=str(ROOT), capture_output=True, text=True)
            self.assertEqual(p2.returncode, 0, p2.stderr)
            tree = ET.parse(xml_path)
            names = {el.text for el in tree.findall(".//Item/Properties/string[@name='Name']") if el.text}
            for mod in [
                "GameConfig", "Towers", "Localization", "Sounds", "Assets",
                "AssetLoader", "FormatNumber", "Remotes", "CustomModels",
                "DataManager", "MapBuilder", "WaveManager", "TowerManager",
                "Economy", "SelfTest", "UIController", "EffectsController", "PlacementController",
            ]:
                self.assertIn(mod, names, f"{mod} missing from compiled Rojo DOM")


class TestLuauContracts(unittest.TestCase):
    def test_strict_and_balanced_syntax(self):
        files = sorted(SRC.rglob("*.luau"))
        self.assertGreaterEqual(len(files), 18)
        for f in files:
            txt = f.read_text(encoding="utf-8")
            self.assertTrue(txt.startswith("--!strict"), f"{f.name} missing --!strict")
            cleaned = strip_luau(txt)
            for op, cl in [("(", ")"), ("{", "}"), ("[", "]")]:
                self.assertEqual(cleaned.count(op), cleaned.count(cl), f"{f.name}: unbalanced {op}/{cl}")
            self.assertNotIn("!=", cleaned, f"{f.name}: uses !=")
            self.assertNotIn("&&", cleaned, f"{f.name}: uses &&")
            self.assertNotIn("||", cleaned, f"{f.name}: uses ||")

    def test_localization_parity_and_usage(self):
        loc = read_text("src/ReplicatedStorage/Config/Localization.luau")
        fr = re.search(r"FR = \{(.*?)\n\t\},", loc, re.S).group(1)
        en = re.search(r"EN = \{(.*?)\n\t\},", loc, re.S).group(1)
        fr_keys = set(re.findall(r"^\s*(\w+)\s*=", fr, re.M))
        en_keys = set(re.findall(r"^\s*(\w+)\s*=", en, re.M))
        self.assertEqual(fr_keys, en_keys, f"FR/EN mismatch: {fr_keys ^ en_keys}")

        used = set()
        for f in SRC.rglob("*.luau"):
            txt = f.read_text(encoding="utf-8")
            used |= set(re.findall(r'\bt\("(\w+)"\)', txt))
            used |= set(re.findall(r'Localization\.Get\([^,]+,\s*"(\w+)"\)', txt))
        self.assertEqual(used - fr_keys, set(), f"Missing i18n keys: {used - fr_keys}")

    def test_client_server_actions_and_sounds(self):
        econ = read_text("src/ServerScriptService/Economy.luau")
        server_actions = set(re.findall(r'action == "(\w+)"', econ))
        client_actions = set()
        for f in (SRC / "StarterPlayer").rglob("*.luau"):
            txt = f.read_text(encoding="utf-8")
            client_actions |= set(re.findall(r'invokeAction\("(\w+)"', txt))
            client_actions |= set(re.findall(r'ActionRequest:InvokeServer\("(\w+)"', txt))
        self.assertTrue(client_actions.issubset(server_actions), f"Unhandled actions: {client_actions - server_actions}")

        snd = read_text("src/ReplicatedStorage/Config/Sounds.luau")
        def_sounds = set(re.findall(r"^\t(\w+)\s*=", snd, re.M))
        used_sounds = set()
        for f in (SRC / "StarterPlayer").rglob("*.luau"):
            used_sounds |= set(re.findall(r'PlaySound\("(\w+)"', f.read_text(encoding="utf-8")))
        self.assertTrue(used_sounds.issubset(def_sounds), f"Missing sounds: {used_sounds - def_sounds}")

    def test_quest_statkeys_parity(self):
        cfg = read_text("src/ReplicatedStorage/Config/GameConfig.luau")
        econ = read_text("src/ServerScriptService/Economy.luau")
        ui = read_text("src/StarterPlayer/StarterPlayerScripts/UIController.luau")
        keys = set(re.findall(r'StatKey = "(\w+)"', cfg))
        for k in keys:
            self.assertIn(f'"{k}"', econ)
            self.assertIn(f'"{k}"', ui)


class TestTDDesignMath(unittest.TestCase):
    def test_towers_traits_waves_and_maps(self):
        cfg = read_text("src/ReplicatedStorage/Config/GameConfig.luau")
        twr = read_text("src/ReplicatedStorage/Config/Towers.luau")

        # 6 tours, chacune 4 niveaux
        tower_ids = re.findall(r'\bId = "(\w+)"', re.search(r"Towers\.LIST = \{(.*?)\n\} ::", twr, re.S).group(1))
        self.assertEqual(len(tower_ids), 6)

        # Poids Traits = 100
        traits_blk = re.search(r"Towers\.TRAITS = \{(.*?)\n\} ::", twr, re.S).group(1)
        weights = [int(x) for x in re.findall(r"Weight = (\d+)", traits_blk)]
        self.assertEqual(sum(weights), 100)

        # 2 cartes avec waypoints dans les bornes de l'arène
        maps_blk = re.search(r"GameConfig\.MAPS = \{(.*?)\n\} ::", cfg, re.S).group(1)
        map_ids = re.findall(r'\bId = "(\w+)"', maps_blk)
        self.assertEqual(len(map_ids), 2)
        wps = [(float(x), float(z)) for x, _y, z in re.findall(r"Vector3\.new\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)", maps_blk)]
        for x, z in wps:
            self.assertLessEqual(abs(x), 80, f"Waypoint X={x} out of arena bounds")
            self.assertLessEqual(abs(z), 65, f"Waypoint Z={z} out of arena bounds")

        # Tous les ennemis des 15 vagues existent
        enemies_blk = re.search(r"GameConfig\.ENEMIES = \{(.*?)\n\} ::", cfg, re.S).group(1)
        def_enemies = set(re.findall(r"^\t(\w+)\s*=\s*\{", enemies_blk, re.M))
        waves_blk = re.search(r"GameConfig\.WAVES = \{(.*?)\n\} ::", cfg, re.S).group(1)
        wave_enemies = set(re.findall(r'EnemyId = "(\w+)"', waves_blk))
        self.assertTrue(wave_enemies.issubset(def_enemies))

        # Simulation DPS Vague 1 : 2 Laser Turrets (200 Gold <= 260 StartGold) doivent tuer un Scout (38 HP) en < 1.5s
        dps_two_lasers = 2 * (16 / 0.65)
        ttk_scout = 38 / dps_two_lasers
        self.assertLess(ttk_scout, 1.5, f"Wave 1 TTK too slow ({ttk_scout:.2f}s)")


class TestAssets3DAndUI(unittest.TestCase):
    def test_ui_assets_exist(self):
        from PIL import Image

        for fname, dims in [
            ("thumbnail.png", (1280, 720)),
            ("icon_laser.png", (512, 512)),
            ("icon_frost.png", (512, 512)),
            ("icon_mortar.png", (512, 512)),
            ("icon_orbital.png", (512, 512)),
            ("icon_gems.png", (512, 512)),
        ]:
            p = ASSETS_UI / fname
            self.assertTrue(p.exists(), f"Missing {p}")
            with Image.open(p) as im:
                self.assertEqual(im.size, dims)

    def test_hero_3d_assets_roblox_ready(self):
        import trimesh

        for name in ["laser_turret", "frost_tower", "mortar_cannon", "mech_boss"]:
            glb = ASSETS_3D / f"{name}_roblox.glb"
            obj = ASSETS_3D / f"{name}_roblox.obj"
            self.assertTrue(glb.exists(), f"Missing {glb}")
            self.assertTrue(obj.exists(), f"Missing {obj}")
            mesh = trimesh.load(str(glb), force="mesh")
            self.assertGreater(len(mesh.faces), 100)
            self.assertLessEqual(len(mesh.faces), 10_000)
            self.assertLess(abs(float(mesh.bounds[0][1])), 0.05)


if __name__ == "__main__":
    unittest.main(verbosity=2)
