# SPDX-FileCopyrightText: 2026 Lone Asset contributors
# SPDX-License-Identifier: MIT
"""Measure per-gun idle muzzle + propose ADS/pivot offsets (Task 6 feel pass).

Method (per the design spec): instance the viewmodel, play its Idle clip at
frame 0, read Muzzle.global_position. The sight height over the bore comes
from the art: the tallest sight/body/optic mesh top at Idle 0 (pistols use the
spec constant 0.0295 m, "sight tops 2.95 cm above muzzle for pistols").
Proposed ADS = (-muzzle.x, -(muzzle.y + sight_h), class eye relief);
proposed pivot = the right-hand grip bone at Idle 0.

Prints per-gun numbers only, never writes. Deterministic: no RNG involved.
Usage: py tools/weapons/measure_muzzle.py --gun rtv_ak12
       py tools/weapons/measure_muzzle.py --all
Needs a Godot binary (GODOT_BIN env, else `godot` on PATH).
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RUNNER_NAME = ".measure_muzzle_tmp.gd"

# Pistols aim over low slide sights: the spec constant (m).
PISTOL_SIGHT_H_M = 0.0295
PISTOLS = {"rtv_colt1911", "rtv_glock17", "rtv_hpda", "rtv_makarov", "rtv_p320"}
# Eye relief (ads z) stays the class first-guess: feel, not measurement.
EYE_RELIEF_M = {"pistol": -0.25, "long": -0.24}

RUNNER = """extends SceneTree

var _ids: Array = []
var _done: bool = false


func _init() -> void:
\t_ids = OS.get_cmdline_user_args()


func _process(_delta: float) -> bool:
\tif _done:
\t\treturn true
\t_done = true
\tfor wid: String in _ids:
\t\t_dump(String(wid))
\treturn true


func _dump(wid: String) -> void:
\tvar definition: Resource = ResourceLoader.load("res://data/weapons/%s.tres" % wid)
\tif definition == null:
\t\tprint("MISSING ", wid)
\t\treturn
\tvar vm: Node3D = (definition.get("viewmodel_scene") as PackedScene).instantiate() as Node3D
\troot.add_child(vm)
\tvar player: AnimationPlayer = vm.find_child("AnimationPlayer", true, false) as AnimationPlayer
\tvar idle: StringName = definition.get("anim_idle")
\tif player != null and idle != &"" and player.has_animation(idle):
\t\tplayer.play(idle)
\t\tplayer.seek(0.0, true)
\tvar muzzle: Node3D = vm.get_node_or_null(^"Muzzle") as Node3D
\tif muzzle != null:
\t\tvar p: Vector3 = muzzle.global_position
\t\tprint("MUZZLE ", wid, " %.6f %.6f %.6f" % [p.x, p.y, p.z])
\tvar skel: Skeleton3D = vm.find_child("Skeleton3D", true, false) as Skeleton3D
\tif skel != null:
\t\tfor bone: String in ["RightHand", "Wrist_R", "R_wrist_025", "hand_R"]:
\t\t\tvar idx: int = skel.find_bone(bone)
\t\t\tif idx >= 0:
\t\t\t\tvar g: Vector3 = skel.global_transform * skel.get_bone_global_pose(idx).origin
\t\t\t\tprint("GRIP ", wid, " %.6f %.6f %.6f" % [g.x, g.y, g.z])
\t\t\t\tbreak
\tfor node: Node in vm.find_children("*", "MeshInstance3D", true, false):
\t\tvar mi: MeshInstance3D = node as MeshInstance3D
\t\tif String(mi.name).begins_with("MS_Arms"):
\t\t\tcontinue
\t\tvar aabb: AABB = mi.get_aabb()
\t\tvar top_local: Vector3 = aabb.position + Vector3(aabb.size.x * 0.5, aabb.size.y, aabb.size.z * 0.5)
\t\tvar top_global: Vector3 = mi.global_transform * top_local
\t\tprint("TOP ", wid, " ", String(mi.name).strip_edges(), " %.6f" % top_global.y)
\tvm.queue_free()
"""


def _godot_bin() -> str:
    override = os.environ.get("GODOT_BIN")
    if override:
        return override
    found = shutil.which("godot")
    if found:
        return found
    raise SystemExit("no Godot binary found: set GODOT_BIN or put `godot` on PATH")


def _run_godot(ids: list) -> str:
    runner = ROOT / RUNNER_NAME
    runner.write_text(RUNNER, encoding="utf-8")
    try:
        binary = _godot_bin()
        cmd = [binary, "--headless", "--path", str(ROOT), "-s",
               "res://%s" % RUNNER_NAME, "--"] + ids
        use_shell = binary.lower().endswith((".cmd", ".bat"))
        proc = subprocess.run(cmd, capture_output=True, text=True,
                              timeout=300, shell=use_shell)
    finally:
        runner.unlink(missing_ok=True)
    if proc.returncode != 0:
        raise SystemExit("godot failed:\n%s\n%s" % (proc.stdout, proc.stderr))
    return proc.stdout


def _parse(output: str) -> dict:
    guns: dict = {}
    for line in output.splitlines():
        parts = line.strip().split(" ")
        if not parts:
            continue
        if parts[0] == "MISSING" and len(parts) > 1:
            print("MISSING %s" % parts[1], file=sys.stderr)
        elif parts[0] in ("MUZZLE", "GRIP") and len(parts) == 5:
            guns.setdefault(parts[1], {})[parts[0].lower()] = tuple(
                float(v) for v in parts[2:5])
        elif parts[0] == "TOP" and len(parts) >= 4:
            y = float(parts[-1])
            mesh = " ".join(parts[2:-1])
            guns.setdefault(parts[1], {}).setdefault("tops", []).append((mesh, y))
    return guns


def _sight_height(wid: str, tops: list) -> tuple:
    if wid in PISTOLS:
        return PISTOL_SIGHT_H_M, "spec pistol constant"
    best = None
    for mesh, y in tops:
        name = mesh.lower()
        if "sight" in name or "optic" in name or name.endswith("_body"):
            if best is None or y > best[1]:
                best = (mesh, y)
    if best is None:
        raise SystemExit("%s: no sight/body mesh found" % wid)
    return best[1], best[0]


def _fmt(v: float) -> str:
    if v == 0.0:
        v = 0.0  # normalize -0.0
    return "%.4f" % v


def measure(ids: list) -> dict:
    """Run the headless measurement, return per-gun muzzle/grip/sight/ads/pivot."""
    output = _run_godot(ids)
    guns = _parse(output)
    results = {}
    for wid in ids:
        info = guns.get(wid)
        if info is None or "muzzle" not in info or "grip" not in info:
            raise SystemExit("%s: measurement failed" % wid)
        mx, my, _mz = info["muzzle"]
        sight_h, source = _sight_height(wid, info.get("tops", []))
        relief = EYE_RELIEF_M["pistol"] if wid in PISTOLS else EYE_RELIEF_M["long"]
        gx, gy, gz = info["grip"]
        results[wid] = {
            "muzzle": info["muzzle"],
            "grip": info["grip"],
            "sight_h": sight_h,
            "sight_source": source,
            "ads": (-mx, -(my + sight_h), relief),
            "pivot": (gx, gy, gz),
        }
    return results


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--gun", action="append", default=[],
                        help="weapon id (repeatable), e.g. rtv_ak12")
    parser.add_argument("--all", action="store_true",
                        help="measure every non-suppressed rtv_*.tres")
    args = parser.parse_args()
    ids = sorted(args.gun)
    if args.all or not ids:
        ids = sorted(p.stem for p in (ROOT / "data" / "weapons").glob("rtv_*.tres")
                     if not p.stem.endswith("_suppressed"))
    results = measure(ids)
    for wid in ids:
        r = results[wid]
        mx, my, mz = r["muzzle"]
        ax, ay, az = r["ads"]
        px, py, pz = r["pivot"]
        print("%s:" % wid)
        print("  muzzle: Vector3(%s, %s, %s)" % (_fmt(mx), _fmt(my), _fmt(mz)))
        print("  sight_h: %s (%s)" % (_fmt(r["sight_h"]), r["sight_source"]))
        print("  ads: Vector3(%s, %s, %s)" % (_fmt(ax), _fmt(ay), _fmt(az)))
        print("  pivot: Vector3(%s, %s, %s)" % (_fmt(px), _fmt(py), _fmt(pz)))


if __name__ == "__main__":
    main()
