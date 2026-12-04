# SPDX-FileCopyrightText: 2026 Lone Asset contributors
# SPDX-License-Identifier: MIT
"""Import the RTV sandbox arsenal into lone-asset (second pass: full structure).

Reads the sibling rtv_sandbox/ project and writes lone-asset files in this
repo's conventions: art under content/weapons/rtv/, numbers in data/. Only
binaries and authored data cross over, never sandbox scripts or scenes (the
sandbox brain would bypass our rules, EventBus, ballistics and saves).

Layout written:
  content/weapons/rtv/guns/<id>/
    viewmodel.glb, albedo.png / normal.png (or <part>_albedo.png for
    multi-surface guns), icon.png, material.tres (or materials/<part>.tres),
    rtv_<id>_viewmodel.gd + .tscn (ArmsViewmodel subclass with the Muzzle,
    slide, mount and material tables the Weapon reads)
  content/weapons/rtv/attachments/<name>/
    meshes, textures, icon.png, attachment.tres (AttachmentDefinition),
    ported MT_*.tres materials
  content/weapons/rtv/shaders/, textures/global/ (the 9 sandbox shaders)
  content/audio/weapons/rtv/<id>/ (fire/reload roles renamed; the rest kept
    lowercase for later), content/audio/rtv/ (shared leftovers)
  data/weapons/rtv_*.tres, data/ammo/rtv_*.tres, data/magazines/rtv_*_mag.tres

Per-gun numbers blend the sandbox stats (damage, fire rate, magazine, reload
times measured from the clips, muzzle marker, slide travel, kick and recoil)
with class defaults for everything the sandbox has no equivalent of. ADS and
hip offsets are first guesses from the nearest current weapon.

Run:  py tools/weapons/import_rtv.py [--force]
Then: godot --headless --path . --import
"""
from __future__ import annotations

import argparse
import re
import shutil
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "rtv_sandbox" / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "audio"))
import gunlib  # noqa: E402
from make_muffled_copies import muffle  # noqa: E402

SANDBOX = ROOT / "rtv_sandbox"
GUNS = ROOT / "content" / "weapons" / "rtv" / "guns"
ATTACH = ROOT / "content" / "weapons" / "rtv" / "attachments"
SHADERS = ROOT / "content" / "weapons" / "rtv" / "shaders"
AUDIO_GUNS = ROOT / "content" / "audio" / "weapons" / "rtv"
AUDIO_SHARED = ROOT / "content" / "audio" / "rtv"

# Normalized sandbox caliber -> (ammo id or None to reuse fmj_9, caliber id).
CALIBERS: dict[str, tuple[str | None, str]] = {
    "5.45x39": ("rtv_545x39", "5.45x39"),
    "7.62x39": ("rtv_762x39", "7.62x39"),
    ".223": ("rtv_223", ".223"),
    ".308": ("rtv_308", ".308"),
    ".45 ACP": ("rtv_45acp", ".45 ACP"),
    "12/70": ("rtv_12ga", "12/70"),
    "4.6x30": ("rtv_46x30", "4.6x30"),
    "7.62x54R": ("rtv_762x54r", "7.62x54R"),
    "9x19": (None, "9x19"),
    "9x39": ("rtv_9x39", "9x39"),
    "9x18": ("rtv_9x18", "9x18"),
}

# weaponType -> class defaults (tunable in the .tres files).
CLASS_DEFAULTS: dict[str, dict] = {
    "Pistol": {
        "spread_hip": 1.6, "spread_ads": 0.12, "pitch": 0.5, "yaw": 0.2,
        "velocity": 300.0, "gravity": 1.5, "ads_fov": 62.0, "noise": 45.0,
        "supp_noise": 14.0, "penetration": 60.0, "kick_ref": 0.05, "vrec_ref": 0.25,
        "flash": 0.3, "smoke": 0.14, "light": 0.6,
        "hip": (0.06, -0.065, -0.28), "ads": (0.0, -0.02, -0.25), "pivot": (0.0, -0.07, 0.05),
        "kick": (0.008, 0.0015, 2.0, 0.4, 0.6),
    },
    "Rifle": {
        "spread_hip": 2.0, "spread_ads": 0.08, "pitch": 0.45, "yaw": 0.2,
        "velocity": 520.0, "gravity": 1.0, "ads_fov": 55.0, "noise": 80.0,
        "supp_noise": 18.0, "penetration": 100.0, "kick_ref": 0.06, "vrec_ref": 0.06,
        "flash": 1.0, "smoke": 1.0, "light": 2.5,
        "hip": (0.16, -0.17, -0.32), "ads": (0.0, -0.105, -0.24), "pivot": (0.1, -0.16, -0.05),
        "kick": (0.018, 0.003, 2.0, 0.6, 1.6),
    },
    "Bolt": {
        "spread_hip": 2.0, "spread_ads": 0.06, "pitch": 0.7, "yaw": 0.25,
        "velocity": 700.0, "gravity": 1.0, "ads_fov": 55.0, "noise": 80.0,
        "supp_noise": 18.0, "penetration": 120.0, "kick_ref": 0.15, "vrec_ref": 0.1,
        "flash": 1.0, "smoke": 1.0, "light": 2.5,
        "hip": (0.16, -0.17, -0.32), "ads": (0.0, -0.105, -0.24), "pivot": (0.1, -0.16, -0.05),
        "kick": (0.025, 0.005, 3.0, 0.8, 2.0),
    },
    "Shotgun": {
        "spread_hip": 2.5, "spread_ads": 0.15, "pitch": 0.7, "yaw": 0.3,
        "velocity": 350.0, "gravity": 1.2, "ads_fov": 55.0, "noise": 80.0,
        "supp_noise": 18.0, "penetration": 40.0, "kick_ref": 0.15, "vrec_ref": 0.1,
        "flash": 1.0, "smoke": 1.2, "light": 2.5,
        "hip": (0.16, -0.17, -0.32), "ads": (0.0, -0.105, -0.24), "pivot": (0.1, -0.16, -0.05),
        "kick": (0.03, 0.006, 3.5, 1.0, 2.2),
    },
}
CLASS_DEFAULTS["SMG"] = CLASS_DEFAULTS["Rifle"]

QUIET_BASE = {"vss", "mp5sd"}
CAPACITY_OVERRIDE = {"remington870": 8}

# Sandbox audio basenames that become lone-asset roles (the rest keep lowercase names).
# Task 2 roles: inspect/check/firemode/magazine/casing/tail/malfunction clips.
AUDIO_ROLES = (("Fire_Semi", "fire_semi"), ("Fire_Auto", "fire_auto"),
               ("Fire_Suppressed", "fire_suppressed"),
               ("Reload_Tactical", "reload_tactical"), ("Reload_Empty", "reload_empty"),
               ("Reload", "reload"),
               ("Inspect_Start", "inspect_start"), ("Inspect_Rotate", "inspect_rotate"),
               ("Inspect_End", "inspect_end"),
               ("Magazine_Check", "magazine_check"),
               ("Magazine_Attach_Empty", "magazine_attach_empty"),
               ("Magazine_Attach_Tactical", "magazine_attach_tactical"),
               ("Insert_Start", "insert_start"), ("Insert", "insert"),
               ("Insert_End", "insert_end"), ("AmmoCheck", "ammo_check"),
               ("Firemode", "firemode"), ("RailMove", "rail_move"),
               ("Malfunction", "malfunction"), ("Malfunction_Clear", "malfunction_clear"),
               ("Tail_Outdoor", "tail_outdoor"), ("Casing", "casing_drop"))


def norm_caliber(s: str) -> str:
    return s.replace("×", "x")


def gun_names() -> dict[str, str]:
    text = (SANDBOX / "scripts" / "range" / "Loadout.gd").read_text(encoding="utf-8")
    return dict(re.findall(r'"(\w+)": \{"name": "([^"]+)"', text))


def res_path(sections: list, ext_id: str) -> Path | None:
    for s in sections:
        if s.kind == "ext_resource" and s.attrs.get("id") == ext_id:
            p = s.attrs.get("path", "")
            if p.startswith("res://"):
                return SANDBOX / p[len("res://"):]
    return None


def stats_of(gid: str) -> tuple[Path, object]:
    for f in (SANDBOX / "weapons" / gid).glob("*.tres"):
        if f.name.startswith("MT_"):
            continue
        secs = gunlib.parse_godot_text(str(f))
        res = [s for s in secs if s.kind == "resource"]
        if res and res[0].get("weaponType") is not None:
            return f, res[0]
    raise SystemExit(f"no gun stats found for {gid}")


def event_wav(stats_file: Path, event_value: str | None) -> Path | None:
    wavs = event_wavs(stats_file, event_value)
    return wavs[0] if wavs else None


def event_wavs(stats_file: Path, event_value: str | None) -> list[Path]:
    """Every wav an audio event names (events hold 1-6 clip variants)."""
    if event_value is None:
        return []
    m = re.match(r'ExtResource\("([^"]+)"\)', event_value.strip())
    if not m:
        return []
    event = res_path(gunlib.parse_godot_text(str(stats_file)), m.group(1))
    if event is None or not event.exists():
        return []
    found: list[Path] = []
    for s in gunlib.parse_godot_text(str(event)):
        if s.kind == "ext_resource" and s.attrs.get("type") == "AudioStream":
            wav = res_path([s], s.attrs["id"])
            if wav is not None and wav.exists():
                found.append(wav)
    return found


# Shared (non-per-gun) fallback wavs, already in the tree from copy_extras.
SHARED_HANDLING = "res://content/audio/rtv/character/handling"
SHARED_UI = "res://content/audio/rtv/ui"
SHARED_FX = "res://content/audio/weapons/rtv/shared"


def gun_audio(stats_file: Path, root: object) -> dict[str, list[Path]]:
    g = lambda k: root.get(k)  # noqa: E731
    roles: dict[str, list[Path]] = {}
    for role, key in (("fire", "fireSemi"), ("auto", "fireAuto"),
                      ("suppressed", "fireSuppressed"), ("tactical", "reloadTactical"),
                      ("empty", "reloadEmpty"), ("reload", "reload"),
                      ("attach_empty", "magazineAttachEmpty"),
                      ("attach_tactical", "magazineAttachTactical"),
                      ("check", "ammoCheck"), ("tail", "tailOutdoor"),
                      ("insert_start", "insertStart"), ("insert_end", "insertEnd"),
                      ("insert", "insert")):
        wavs = event_wavs(stats_file, g(key))
        if wavs:
            roles[role] = wavs
    return roles


def glb_meshes(glb: Path) -> list[str]:
    data = glb.read_bytes()
    json_len = struct.unpack("<I", data[12:16])[0]
    import json as _json
    js = _json.loads(data[20:20 + json_len])
    return [m["name"] for m in js.get("meshes", [])]


def glb_animations(glb: Path) -> dict[str, float]:
    data = glb.read_bytes()
    json_len = struct.unpack("<I", data[12:16])[0]
    import json as _json
    js = _json.loads(data[20:20 + json_len])
    bin_chunk = data[20 + json_len + 8:]
    durations: dict[str, float] = {}
    for anim in js.get("animations", []):
        latest = 0.0
        for sampler in anim.get("samplers", []):
            acc = js["accessors"][sampler["input"]]
            bv = js["bufferViews"][acc["bufferView"]]
            start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
            count = acc["count"]
            times = struct.unpack(f"<{count}f", bin_chunk[start:start + 4 * count])
            latest = max(latest, max(times))
        durations[anim["name"]] = latest
    return durations


def rig_sections(gid: str) -> tuple[list, dict]:
    rig = next((SANDBOX / "weapons" / gid).glob("*_rig.tscn"))
    secs = gunlib.parse_godot_text(str(rig))
    # Root-node properties are the props of the [node] section without a parent.
    root_sec = [s for s in secs if s.kind == "node" and "parent" not in s.attrs]
    root_props = dict(root_sec[0].props) if root_sec else {}
    return secs, root_props


def shared_attach_path(name: str, filename: str) -> str:
    """Shared lens/laser files live in attachments/common/, not per attachment."""
    if (SANDBOX / "attachments" / "common" / filename).exists():
        return "res://content/weapons/rtv/attachments/common/%s" % filename
    return "res://content/weapons/rtv/attachments/%s/%s" % (name, filename)


def node_sections(secs: list, name: str) -> list:
    return [s for s in secs if s.kind == "node" and s.attrs.get("name") == name]


def parse_transform(text: str) -> tuple[float, float, float] | None:
    m = re.search(r"transform = Transform3D\(([^)]+)\)", text)
    if not m:
        return None
    nums = [float(x) for x in m.group(1).split(",")]
    return (nums[9], nums[10], nums[11])


def resolve_ext(secs: list, ref: str) -> Path | None:
    m = re.match(r'ExtResource\("([^"]+)"\)', ref.strip())
    if not m:
        return None
    return res_path(secs, m.group(1))


def norm_tex(gun: str, src: Path) -> str:
    """TX_<Gun>[_<Part>]_AL.png -> albedo.png or <part>_albedo.png (same for NR)."""
    name = src.stem
    suffix = "albedo" if name.endswith("_AL") else "normal"
    core = name[: -len("_AL")] if name.endswith("_AL") else name[: -len("_NR")]
    part = core[len("TX_" + gun + "_"):] if core.startswith("TX_" + gun + "_") else ""
    part = re.sub(r"^" + re.escape(gun) + r"_?", "", core[len("TX_"):], flags=re.I)
    part = part.strip("_").lower()
    return f"{part}_{suffix}.png" if part else f"{suffix}.png"


def norm_audio_role(basename: str) -> str:
    for suffix, role in AUDIO_ROLES:
        if basename.endswith("_" + suffix + ".wav") or basename == suffix + ".wav":
            return role + ".wav"
    return basename.lower()


def port_material(src: Path, tex_map: dict[str, str]) -> str:
    """Copy an MT_*.tres with shader/texture paths rewritten to lone-asset locations."""
    text = src.read_text(encoding="utf-8")
    text = re.sub(r"path=\"res://shaders/", 'path="res://content/weapons/rtv/shaders/', text)
    def tex_sub(m: re.Match) -> str:
        p = m.group(1)
        return 'path="' + tex_map.get(Path(p).name, p) + '"'
    text = re.sub(r'path="(res://(?:weapons|attachments)/[^"]+\.(?:png|jpg))"', tex_sub, text)
    return text


def copy_gun_binaries(gid: str, force: bool) -> dict:
    """Copy and normalize one gun's art. Returns info for the data pass."""
    src = SANDBOX / "weapons" / gid
    dst = GUNS / gid
    dst.mkdir(parents=True, exist_ok=True)
    stats_file, root = stats_of(gid)
    glb = next(src.glob("MS_*_Animated.glb"))
    gun_tag = glb.stem[len("MS_"):-len("_Animated")]  # e.g. AK-12
    shutil.copy2(glb, dst / "viewmodel.glb") if force or not (dst / "viewmodel.glb").exists() else None
    # Textures named by the MT files that use them (multi-surface guns have several).
    tex_map: dict[str, str] = {}
    for mt in sorted(src.glob("MT_*.tres")):
        for m in re.finditer(r'res://weapons/%s/(TX_[^"]+\.png)' % re.escape(gid), mt.read_text(encoding="utf-8")):
            tex_map.setdefault(m.group(1), "")
    for tx in sorted(src.glob("TX_*.png")):
        name = norm_tex(gun_tag, tx)
        tex_map[tx.name] = "res://content/weapons/rtv/guns/%s/%s" % (gid, name)
        t = dst / name
        if force or not t.exists():
            shutil.copy2(tx, t)
    # Icon through the stats file (mounts have icons too).
    icon_name = next(src.glob("Icon_*.png")).name
    m = re.match(r'ExtResource\("([^"]+)"\)', (root.get("icon") or "").strip())
    if m:
        for s in gunlib.parse_godot_text(str(stats_file)):
            if s.kind == "ext_resource" and s.attrs.get("id") == m.group(1):
                icon_name = Path(s.attrs["path"]).name
    t = dst / "icon.png"
    if force or not t.exists():
        shutil.copy2(src / icon_name, t)
    # Materials, ported.
    multi = len(list(src.glob("MT_*.tres"))) > 1
    mat_map: dict[str, str] = {}
    if multi:
        (dst / "materials").mkdir(exist_ok=True)
    for mt in sorted(src.glob("MT_*.tres")):
        part = mt.stem[len("MT_" + gun_tag + "_"):] if mt.stem.startswith("MT_" + gun_tag + "_") else ""
        part = part.strip("_").lower()
        rel = ("materials/%s.tres" % part) if part else "material.tres"
        mat_map[mt.name] = "res://content/weapons/rtv/guns/%s/%s" % (gid, rel)
        t = dst / rel
        if force or not t.exists():
            t.write_text(port_material(mt, tex_map), encoding="utf-8")
    adst = AUDIO_GUNS / gid
    adst.mkdir(parents=True, exist_ok=True)
    audio = gun_audio(stats_file, root)
    for role, wavs in audio.items():
        for wav in wavs:
            t = adst / norm_audio_role(wav.name)
            if force or not t.exists():
                shutil.copy2(wav, t)
    for wav in sorted((src / "audio").glob("*.wav")):
        t = adst / norm_audio_role(wav.name)
        if force or not t.exists():
            shutil.copy2(wav, t)
    secs, root_props = rig_sections(gid)
    base_material = ""
    gm = re.match(r'ExtResource\("([^"]+)"\)', (root_props.get("gun_material") or "").strip())
    if gm:
        gp = res_path(secs, gm.group(1))
        if gp is not None:
            base_material = mat_map.get(gp.name, "")
    muzzle = None
    for s in node_sections(secs, "Muzzle"):
        muzzle = parse_transform(s.text())
    mount_bone = ""
    for s in node_sections(secs, "Attachments"):
        mount_bone = dict(s.props).get("bone_name", "").strip('"')
    mounts: dict[str, dict] = {}
    for s in secs:
        if s.kind != "node":
            continue
        parent = s.attrs.get("parent", "")
        if "/Attachments" not in parent or parent.endswith("/Attachments/Mount"):
            continue
        props = dict(s.props)
        mounts[s.attrs["name"]] = {
            "transform": props.get("transform", ""),
            "slide_follow": props.get("slideFollow", "false") == "true",
            "rail": props.get("railMovement", "false") == "true",
        }
    mesh_materials: dict[str, object] = {}
    raw_mm = root_props.get("mesh_materials", "")
    for name, ref in re.findall(r'"(MS_[^"]+)": (ExtResource\("[^"]+"\)|\[[^\]]*\])', raw_mm):
        if ref.startswith("["):
            ids = re.findall(r'ExtResource\("([^"]+)"\)', ref)
            mesh_materials[name] = [res_path(secs, i) for i in ids]
        else:
            mesh_materials[name] = res_path(secs, re.match(r'ExtResource\("([^"]+)"\)', ref).group(1))
    return {"stats": stats_file, "root": root, "root_props": root_props,
            "base_material": base_material,
            "glb": dst / "viewmodel.glb", "clips": glb_animations(glb),
            "multi": multi, "mat_map": mat_map, "mesh_materials": mesh_materials,
            "audio": audio, "muzzle": muzzle, "mount_bone": mount_bone, "mounts": mounts,
            "display": gun_names()[gid], "gun_tag": gun_tag,
            "meshes": [m for m in glb_meshes(glb) if m != "MS_Arms"]}


def copy_attachment_binaries(name: str, force: bool) -> dict:
    src = SANDBOX / "attachments" / name
    dst = ATTACH / name
    dst.mkdir(parents=True, exist_ok=True)
    tex_map: dict[str, str] = {}
    for tx in sorted(src.glob("*.png")):
        if tx.name.startswith("Icon_"):
            continue
        tex_map[tx.name] = "res://content/weapons/rtv/attachments/%s/%s" % (name, tx.name)
        t = dst / tx.name
        if force or not t.exists():
            shutil.copy2(tx, t)
    for mesh in sorted(src.glob("*.mesh")):
        t = dst / mesh.name
        if force or not t.exists():
            shutil.copy2(mesh, t)
    icons = list(src.glob("Icon_*.png"))
    if icons:
        t = dst / "icon.png"
        if force or not t.exists():
            shutil.copy2(icons[0], t)
    for mt in sorted(src.glob("MT_*.tres")):
        t = dst / mt.name
        if force or not t.exists():
            t.write_text(port_material(mt, tex_map), encoding="utf-8")
    stats = next((f for f in src.glob("*.tres") if not f.name.startswith("MT_")), None)
    if stats is None:
        return {"shared": True, "mesh": "", "surfaces": [], "pip": False, "beam": "",
                "display": name, "root": None, "stats": None}
    secs = gunlib.parse_godot_text(str(stats))
    res = [s for s in secs if s.kind == "resource"]
    root = res[0] if res else None
    active = next(src.glob("*_Active.tscn"), None)
    mesh_path, surfaces, pip, beam = "", [], False, ""
    if active is not None:
        asecs = gunlib.parse_godot_text(str(active))
        for s in asecs:
            if s.kind == "node" and s.attrs.get("type") == "MeshInstance3D":
                props = dict(s.props)
                if "Beam" in s.attrs.get("name", "") or "Point" in s.attrs.get("name", ""):
                    mp = res_path(asecs, re.match(r'ExtResource\("([^"]+)"\)', props.get("mesh", "")).group(1)) if "mesh" in props else None
                    if mp is not None and "Beam" in s.attrs.get("name", ""):
                        beam = shared_attach_path(name, mp.name)
                elif "mesh" in props:
                    mp = res_path(asecs, re.match(r'ExtResource\("([^"]+)"\)', props["mesh"]).group(1))
                    if mp is not None and not mesh_path:
                        mesh_path = shared_attach_path(name, mp.name)
                    for k in sorted(props):
                        if k.startswith("surface_material_override/"):
                            sp = res_path(asecs, re.match(r'ExtResource\("([^"]+)"\)', props[k]).group(1))
                            surfaces.append(shared_attach_path(name, sp.name) if sp else "")
            if s.kind == "node" and s.attrs.get("type") == "SubViewport":
                pip = True
    return {"stats": stats, "root": root, "mesh": mesh_path, "surfaces": surfaces,
            "pip": pip, "beam": beam,
            "display": name.replace("_", " ").title()}


def gd_str(s: str) -> str:
    return '&"%s"' % s if s else "&\"\""


def class_of(root: object) -> str:
    wtype = root.get("weaponType").strip('"')
    action = (root.get("weaponAction") or "").strip('"')
    if wtype == "Shotgun":
        return "Shotgun"
    if wtype == "Bolt" or action == "Manual":
        return "Bolt"
    if wtype == "Pistol":
        return "Pistol"
    return "Rifle"


def fire_modes(root: object) -> str:
    action = (root.get("weaponAction") or "").strip('"')
    if action == "Semi-Auto":
        return 'Array[StringName]([&"semi", &"auto"])'
    return 'Array[StringName]([&"semi"])'


def rpm(root: object, cls: str) -> int:
    if cls == "Bolt" or (root.get("weaponAction") or "").strip('"') == "Manual":
        return 40
    return max(30, round(60.0 / float(root.get("fireRate"))))


def vec(v: tuple[float, ...]) -> str:
    return ", ".join(f"{x:.4g}" for x in v)


VIEWMODEL_GD = '''extends ArmsViewmodel
## First-person {display}: {src} on one rig with its clips ({origin}; see
## content/LICENSES.md). Clips used: {idle}, {reload}, {reload_empty}. Materials
## are the ported Standard-shader ones; the shared arms build (Muzzle node,
## idle loop, slide motion) is in ArmsViewmodel.
const MODEL := "{model}"
{materials}const MUZZLE := Vector3({muzzle})
## Sandbox References/Muzzle marker, flipped to the viewmodel frame.
const SLIDE_BONE := {slide_bone}
const SLIDE_TRAVEL_M := {slide_travel}
const SLIDE_RATE := {slide_rate}
const SLIDE_LOCK := {slide_lock}
const MOUNT_BONE := "{mount_bone}"
## Rail mounts this gun takes: attachment name to sandbox mount data (kept for
## the mounting work; the muzzle and laser positions double for effects).
const MOUNT_TABLE := {mount_table}


func _init() -> void:
\tmodel_path = MODEL
\tgun_material = GUN_MATERIAL
\tgun_materials = GUN_MATERIALS
\tidle_clip = &"{idle}"
\tmuzzle_position = MUZZLE
\tslide_bone = SLIDE_BONE
\tslide_travel_m = SLIDE_TRAVEL_M
\tslide_recovery_rate = SLIDE_RATE
\tslide_lock = SLIDE_LOCK
'''

VIEWMODEL_TSCN = '''[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="{script}" id="1"]

[node name="{node}" type="Node3D"]
script = ExtResource("1")
'''

WEAPON_TRES = '''[gd_resource type="Resource" script_class="WeaponDefinition" load_steps={steps} format=3]

[ext_resource type="Script" path="res://game/weapons/weapon_definition.gd" id="1_def"]
[ext_resource type="PackedScene" path="{viewmodel}" id="2_view"]
[ext_resource type="Texture2D" path="{icon}" id="3_icon"]
[ext_resource type="Resource" path="{magazine}" id="4_mag"]
[ext_resource type="Resource" path="{ammo}" id="5_ammo"]
{alt}
[resource]
script = ExtResource("1_def")
id = &"{wid}"
{display}
{alt_prop}damage = {damage}
fire_rate_rpm = {rpm}
fire_modes = {modes}
chambering = &"{caliber}"
magazine_families = Array[StringName]([&"{family}"])
default_magazine = ExtResource("4_mag")
default_ammo = ExtResource("5_ammo")
icon = ExtResource("3_icon")
reload_time = {reload}
reload_time_empty = {reload_empty}
muzzle_velocity = {velocity}
gravity_scale = {gravity}
penetration_power = {penetration}
spread_hip_deg = {spread_hip}
spread_ads_deg = {spread_ads}
recoil_pitch_deg = {pitch}
recoil_yaw_deg = {yaw}
suppressed = {suppressed}
noise_radius_m = {noise}
flash_exposure = {flash}
fire_sound = &"{fire_sound}"
{fire_auto}dry_fire_sound = &"rifle_dry"
reload_sound = &"{reload_sound}"
reload_empty_sound = &"{reload_empty_sound}"
muzzle_flash_scale = {flash_scale}
muzzle_smoke_scale = {smoke_scale}
muzzle_light_energy = {light}
viewmodel_scene = ExtResource("2_view")
viewmodel_hip_position = Vector3({hip})
viewmodel_ads_position = Vector3({ads})
viewmodel_pivot = Vector3({pivot})
recoil_kick_back_m = {kick_back}
recoil_kick_up_m = {kick_up}
recoil_kick_pitch_deg = {kick_pitch}
recoil_kick_yaw_deg = {kick_yaw}
recoil_kick_roll_deg = {kick_roll}
anim_idle = &"{idle}"
anim_reload = &"{anim_reload}"
anim_reload_empty = &"{anim_reload_empty}"
weapon_action = &"{action}"
max_amount = {max_amount}
pellet_count = {pellets}
pellet_spread_deg = 1.0
inspect_sound = &"{wid}_inspect_start"
check_sound = &"{check_sound}"
firemode_sound = &"{wid}_firemode"
malfunction_sound = &"{wid}_malfunction"
malfunction_clear_sound = &"{wid}_malfunction_clear"
tail_sound = &"{wid}_tail_outdoor"
casing_sound = &"{wid}_casing_drop"
insert_start_sound = &"{insert_start_sound}"
insert_sound = &"{insert_sound}"
insert_end_sound = &"{insert_end_sound}"
magazine_attach_sound = &"{magazine_attach_sound}"
anim_inspect = &"{anim_inspect}"
anim_check = &"{anim_check}"
'''

AMMO_TRES = '''[gd_resource type="Resource" script_class="AmmoType" load_steps=4 format=3]

[ext_resource type="Script" path="res://game/inventory/ammo_type.gd" id="1_s"]
[ext_resource type="Texture2D" path="res://content/weapons/common/ammo_icons/{aid}.png" id="2_icon"]
[ext_resource type="Texture2D" path="res://content/weapons/common/ammo_boxes/{aid}_label.png" id="3_label"]
[resource]
script = ExtResource("1_s")
id = &"{aid}"
icon = ExtResource("2_icon")
display_name = "{display}"
caliber = &"{caliber}"
box_label = ExtResource("3_label")
'''

MAG_TRES = '''[gd_resource type="Resource" script_class="MagazineType" load_steps=3 format=3]

[ext_resource type="Script" path="res://game/inventory/magazine_type.gd" id="1_s"]
[ext_resource type="Texture2D" path="{icon}" id="2_icon"]
[resource]
script = ExtResource("1_s")
id = &"{mid}"
display_name = "{display}"
icon = ExtResource("2_icon")
family = &"{family}"
accepted_calibers = Array[StringName]([&"{caliber}"])
capacity = {capacity}
'''

ATTACHMENT_TRES = '''[gd_resource type="Resource" script_class="AttachmentDefinition" load_steps={steps} format=3]

[ext_resource type="Script" path="res://game/weapons/attachment_definition.gd" id="1_def"]
[ext_resource type="Texture2D" path="{icon}" id="2_icon"]
[ext_resource type="Mesh" path="{mesh}" id="3_mesh"]
{materials}{beam_ext}
[resource]
script = ExtResource("1_def")
id = &"{aid}"
display_name = "{display}"
subtype = &"{subtype}"
scope = {scope}
variable_zoom = {variable}
secondary_sight = {secondary}
needs_rail_adapter = {has_mount}
reticle_size = Vector3({reticle})
reticle_size_pip = Vector3({reticle_pip})
icon = ExtResource("2_icon")
mesh = ExtResource("3_mesh")
surface_materials = Array[Material]([{surfaces}])
has_pip_view = {pip}
is_laser = {laser}
beam_mesh = {beam}
'''


def gd_bone(s: str) -> str:
    return '&"%s"' % s if s else '&""'


def write_gun(gid: str, g: dict, sounds: dict) -> None:
    root = g["root"]
    root_props = g["root_props"]
    cls = class_of(root)
    d = CLASS_DEFAULTS[cls]
    dst = GUNS / gid
    clips = g["clips"]
    idles = [n for n in clips if n.endswith("_Idle")]
    if not idles:
        raise SystemExit(f"{gid}: no *_Idle clip")
    file_prefix = idles[0][: -len("_Idle")]
    idle = idles[0]
    anim_reload = f"{file_prefix}_Reload_Tactical" if f"{file_prefix}_Reload_Tactical" in clips else f"{file_prefix}_Reload"
    anim_empty = f"{file_prefix}_Reload_Empty" if f"{file_prefix}_Reload_Empty" in clips else anim_reload
    for clip in (idle, anim_reload, anim_empty):
        if clip not in clips:
            raise SystemExit(f"{gid}: reload clip {clip} missing")
    reload = round(clips[anim_reload] + 0.02, 2)
    reload_empty = round(clips[anim_empty] + 0.02, 2)
    rel = lambda p: "res://" + str(Path(p).relative_to(ROOT)).replace("\\", "/")  # noqa: E731
    if g["multi"]:
        mat_lines = ["const GUN_MATERIAL: Material = null", "const GUN_MATERIALS := {"]
        for mesh_name in sorted(g["mesh_materials"]):
            mp = g["mesh_materials"][mesh_name]
            refs = mp if isinstance(mp, list) else [mp]
            mats = []
            for mm in refs:
                preload_path = g["mat_map"].get(mm.name) if mm else None
                mats.append('preload("%s")' % (preload_path or g["base_material"]))
            entry = "[%s]" % ", ".join(mats) if isinstance(mp, list) else mats[0]
            mat_lines.append('\t"%s": %s,' % (mesh_name, entry))
        for mesh_name in sorted(g["meshes"]):
            if mesh_name not in g["mesh_materials"]:
                mat_lines.append('\t"%s": preload("%s"),' % (mesh_name, g["base_material"]))
        mat_lines.append("}")
        materials = "\n".join(mat_lines) + "\n"
    else:
        mt = next(iter(g["mat_map"].values()))
        materials = 'const GUN_MATERIAL: Material = preload("%s")\nconst GUN_MATERIALS := {}\n' % mt
    dyn_slide = root_props.get("dynamicSlide", "false") == "true"
    slide_bone = root_props.get("slide_bone", "").strip('"') if dyn_slide else ""
    slide_travel = float(root.get("slideMovement") or "0") if dyn_slide else 0.0
    slide_rate = float(root.get("slideSpeed") or "2") if dyn_slide else 2.0
    slide_lock = (root.get("slideLock") or "false").strip('"') == "true"
    mount_rows = []
    for aname in sorted(g["mounts"]):
        mnt = g["mounts"][aname]
        mount_rows.append('\t"%s": {"transform": "%s", "slide_follow": %s, "rail": %s},' % (
            aname, mnt["transform"], str(mnt["slide_follow"]).lower(), str(mnt["rail"]).lower()))
    mount_table = "{\n" + "\n".join(mount_rows) + "\n}" if mount_rows else "{}"
    if g["muzzle"] is None:
        raise SystemExit(f"{gid}: no Muzzle marker")
    ox, oy, oz = g["muzzle"]
    vgd = dst / f"rtv_{gid}_viewmodel.gd"
    vtscn = dst / f"rtv_{gid}_viewmodel.tscn"
    vgd.write_text(VIEWMODEL_GD.format(
        display=g["display"], src=(dst / "viewmodel.glb").name, idle=idle,
        reload=anim_reload, reload_empty=anim_empty, origin="the RTV sandbox",
        model=rel(dst / "viewmodel.glb"), materials=materials,
        muzzle=vec((-ox, oy, -oz)),
        slide_bone=gd_bone(slide_bone), slide_travel=slide_travel,
        slide_rate=slide_rate, slide_lock=str(slide_lock).lower(),
        mount_bone=g["mount_bone"], mount_table=mount_table), encoding="utf-8")
    vtscn.write_text(VIEWMODEL_TSCN.format(
        script=rel(vgd), node=f"Rtv{''.join(p.capitalize() for p in gid.split('_'))}Viewmodel"),
        encoding="utf-8")
    scal = norm_caliber(root.get("caliber").strip('"'))
    ammo_id, caliber = CALIBERS[scal]
    family = f"rtv_{gid}"
    if ammo_id is None:
        ammo_res = "res://data/ammo/fmj_9.tres"
    else:
        ammo_res = f"res://data/ammo/{ammo_id}.tres"
        tres = ROOT / "data" / "ammo" / f"{ammo_id}.tres"
        if not tres.exists():
            tres.write_text(AMMO_TRES.format(aid=ammo_id, display=f"{caliber} FMJ", caliber=caliber), encoding="utf-8")
    cap = CAPACITY_OVERRIDE.get(gid, int(root.get("magazineSize")))
    mag_id = f"rtv_{gid}_mag"
    mag_tres = ROOT / "data" / "magazines" / f"{mag_id}.tres"
    mag_tres.write_text(MAG_TRES.format(
        mid=mag_id, display=f"{g['display']} {cap}-round magazine",
        icon=rel(dst / "icon.png"), family=family, caliber=caliber, capacity=cap),
        encoding="utf-8")
    adst = AUDIO_GUNS / gid
    audio = g["audio"]
    bank_wavs: dict[str, list[Path]] = {}

    def _add(bank_role: str, wavs: list[Path]) -> None:
        if not wavs:
            return
        key = f"rtv_{gid}_{bank_role}"
        if key in bank_wavs:
            return
        bank_wavs[key] = [adst / norm_audio_role(w.name) for w in wavs]

    _add("fire", audio.get("fire", []))
    _add("fire_auto", audio.get("auto", []))
    _add("fire_suppressed", audio.get("suppressed", []))
    # The reload clip prefers the tactical event, like the running game.
    _add("reload", audio.get("tactical", []) or audio.get("reload", []))
    _add("reload_empty", audio.get("empty", []))
    if f"rtv_{gid}_reload_empty" not in bank_wavs and f"rtv_{gid}_reload" in bank_wavs:
        bank_wavs[f"rtv_{gid}_reload_empty"] = bank_wavs[f"rtv_{gid}_reload"]
    # Task 2: per-gun magazine/insert/check/tail clips (multi-wav events bank every variant).
    _add("insert_start", audio.get("insert_start", []))
    _add("insert", audio.get("insert", []))
    _add("insert_end", audio.get("insert_end", []))
    _add("ammo_check", audio.get("check", []))
    _add("magazine_attach_empty", audio.get("attach_empty", []))
    _add("magazine_attach_tactical", audio.get("attach_tactical", []))
    tail_wavs = audio.get("tail", [])
    if not tail_wavs:
        # mp5sd ships no per-gun tail: fall back to the shared class tail.
        wtype = (root.get("weaponType") or "").strip('"')
        tail_class = {"Pistol": "Pistol", "Shotgun": "Shotgun", "SMG": "SMG"}.get(wtype, "Rifle")
        shared_tail = AUDIO_GUNS / "shared" / f"tails_Tail_{tail_class}_Outdoor_SD.wav"
        if shared_tail.exists():
            bank_wavs[f"rtv_{gid}_tail_outdoor"] = [shared_tail]
    else:
        _add("tail_outdoor", tail_wavs)
    for bank_id, wavs in bank_wavs.items():
        for wav in wavs:
            sounds.setdefault(bank_id, []).append("res://" + str(wav.relative_to(ROOT)).replace("\\", "/"))
        if bank_id.startswith(f"rtv_{gid}_fire") or bank_id == f"rtv_{gid}_tail_outdoor":
            for wav in wavs:
                live = AUDIO_GUNS / gid / wav.name if wav.parent == adst else wav
                muf = live.with_name(live.stem + "_muffled.wav")
                if not muf.exists():
                    muffle(str(live), str(muf))
                sounds.setdefault(bank_id + "_muffled", []).append(
                    "res://" + str(muf.relative_to(ROOT)).replace("\\", "/"))
    # Task 2: shared handling/casing/malfunction clips, banked per gun (no copies).
    # Rail reuses our UI click: the sandbox's own click is 13 ms and trips the
    # bank's minimum-length rule (test_every_sound_in_the_bank_loads_and_has_length).
    for shared_role, shared_wav in (
            ("inspect_start", f"{SHARED_HANDLING}/Inspect_Start.wav"),
            ("inspect_rotate", f"{SHARED_HANDLING}/Inspect_Rotate.wav"),
            ("inspect_end", f"{SHARED_HANDLING}/Inspect_End.wav"),
            ("rail_move", "res://content/audio/sfx/ui_click.wav"),
            ("malfunction", f"{SHARED_FX}/malfunctions_Malfunction.wav")):
        sounds.setdefault(f"rtv_{gid}_{shared_role}", []).append(shared_wav)
    sounds.setdefault(f"rtv_{gid}_firemode", []).extend(
        [f"{SHARED_HANDLING}/Firemode_Semi.wav", f"{SHARED_HANDLING}/Firemode_Auto.wav"])
    clear_class = "Pistol" if cls == "Pistol" else "Rifle"
    sounds.setdefault(f"rtv_{gid}_malfunction_clear", []).extend(
        [f"{SHARED_FX}/malfunctions_Malfunction_Clear_{clear_class}_0{i}.wav" for i in (1, 2, 3)])
    casing = int(root.get("casing") or 2)
    if casing == 3:
        sounds.setdefault(f"rtv_{gid}_casing_drop", []).extend(
            [f"{SHARED_FX}/casings_Shell_Soft_0{i}.wav" for i in (1, 2)])
    else:
        sounds.setdefault(f"rtv_{gid}_casing_drop", []).extend(
            [f"{SHARED_FX}/casings_Casing_Soft_0{i}.wav" for i in (1, 2, 3, 4)])
    kick = float(root.get("kick") or "0.06")
    vrec = float(root.get("verticalRecoil") or "0.06")
    hrec = float(root.get("horizontalRecoil") or "0.01")
    kscale = kick / d["kick_ref"]
    href = 0.01 if cls == "Pistol" else 0.01
    pitch = round(d["pitch"] * (vrec / d["vrec_ref"]), 3)
    yaw = round(d["yaw"] * max(hrec, 0.005) / href, 3)
    kb, ku, kp, ky, kr = d["kick"]
    # Task 1: manual guns chamber from the tube (pump = Shotgun, bolt = the rest).
    sandbox_action = (root.get("weaponAction") or "").strip('"')
    if sandbox_action == "Manual":
        action = "manual" if cls == "Shotgun" else "bolt"
        max_amount = CAPACITY_OVERRIDE.get(gid, int(root.get("magazineSize")))
    else:
        action = "semi"
        max_amount = 0
    pellets = 6 if gid == "remington870" else 1
    inspect_clip = f"{file_prefix}_Inspect_Front" if f"{file_prefix}_Inspect_Front" in clips else (
        f"{file_prefix}_Inspect_Back" if f"{file_prefix}_Inspect_Back" in clips else "")
    check_clip = f"{file_prefix}_Ammo_Check" if f"{file_prefix}_Ammo_Check" in clips else (
        f"{file_prefix}_Magazine_Check" if f"{file_prefix}_Magazine_Check" in clips else "")
    common = dict(wid=f"rtv_{gid}", display=f'display_name = "{g["display"]}"',
                  damage=float(root.get("damage")), rpm=rpm(root, cls), modes=fire_modes(root),
                  caliber=caliber, family=family,
                  magazine=f"res://data/magazines/{mag_id}.tres",
                  ammo=ammo_res, icon=rel(dst / "icon.png"), viewmodel=rel(vtscn),
                  velocity=d["velocity"], gravity=d["gravity"], penetration=d["penetration"],
                  spread_hip=d["spread_hip"], spread_ads=d["spread_ads"],
                  pitch=pitch, yaw=yaw,
                  flash_scale=d["flash"], smoke_scale=d["smoke"], light=d["light"],
                  hip=vec(d["hip"]), ads=vec(d["ads"]), pivot=vec(d["pivot"]),
                  kick_back=round(kb * kscale, 4), kick_up=round(ku * kscale, 4),
                  kick_pitch=round(kp * kscale, 2), kick_yaw=round(ky * kscale, 2),
                  kick_roll=round(kr * kscale, 2),
                  reload=reload, reload_empty=reload_empty,
                  idle=idle, anim_reload=anim_reload, anim_reload_empty=anim_empty,
                  action=action, max_amount=max_amount, pellets=pellets,
                  check_sound=f"rtv_{gid}_ammo_check",
                  insert_start_sound=(f"rtv_{gid}_insert_start" if "insert_start" in audio else ""),
                  insert_sound=(f"rtv_{gid}_insert" if "insert" in audio else ""),
                  insert_end_sound=(f"rtv_{gid}_insert_end" if "insert_end" in audio else ""),
                  magazine_attach_sound=(f"rtv_{gid}_magazine_attach_tactical"
                                         if "attach_tactical" in audio else ""),
                  anim_inspect=inspect_clip, anim_check=check_clip)
    wid = f"rtv_{gid}"
    has_supp = "suppressed" in audio
    if gid in QUIET_BASE:
        tres = ROOT / "data" / "weapons" / f"{wid}.tres"
        tres.write_text(WEAPON_TRES.format(
            steps=6, alt="", alt_prop="", suppressed="true", noise=d["supp_noise"],
            flash="0.25", fire_sound=f"rtv_{gid}_fire", fire_auto="",
            reload_sound=f"rtv_{gid}_reload", reload_empty_sound=f"rtv_{gid}_reload_empty",
            **common), encoding="utf-8")
    elif has_supp:
        sup_id = f"{wid}_suppressed"
        base_tres = ROOT / "data" / "weapons" / f"{wid}.tres"
        sup_tres = ROOT / "data" / "weapons" / f"{sup_id}.tres"
        base_tres.write_text(WEAPON_TRES.format(
            steps=7, alt=f'[ext_resource type="Resource" path="res://data/weapons/{sup_id}.tres" id="6_alt"]\n',
            alt_prop="", suppressed="false", noise=d["noise"], flash="1.0",
            fire_sound=f"rtv_{gid}_fire",
            fire_auto=(f"fire_sound_auto = &\"rtv_{gid}_fire_auto\"\n" if f"rtv_{gid}_fire_auto" in sounds else ""),
            reload_sound=f"rtv_{gid}_reload", reload_empty_sound=f"rtv_{gid}_reload_empty",
            **common), encoding="utf-8")
        # A fitted suppressor trades accuracy and snap for quiet: wider cone,
        # snappier climb (the existing rifle/suppressor design bargain).
        sup_common = dict(common, wid=sup_id,
                          display=f'display_name = "{g["display"]}, suppressed"',
                          spread_hip=round(d["spread_hip"] * 1.15, 3),
                          spread_ads=round(d["spread_ads"] * 1.2, 3),
                          pitch=round(pitch * 1.15, 3),
                          kick_back=round(kb * kscale * 1.1, 4),
                          kick_up=round(ku * kscale * 1.1, 4),
                          kick_pitch=round(kp * kscale * 1.1, 2))
        sup_tres.write_text(WEAPON_TRES.format(
            steps=6, alt="", alt_prop="", suppressed="true", noise=d["supp_noise"],
            flash="0.25", fire_sound=f"rtv_{gid}_fire_suppressed", fire_auto="",
            reload_sound=f"rtv_{gid}_reload", reload_empty_sound=f"rtv_{gid}_reload_empty",
            **sup_common),
            encoding="utf-8")
        text = base_tres.read_text(encoding="utf-8")
        if "alt_variant" not in text:
            text = text.replace("id = &\"", f"alt_variant = ExtResource(\"6_alt\")\nid = &\"", 1)
            base_tres.write_text(text, encoding="utf-8")
    else:
        tres = ROOT / "data" / "weapons" / f"{wid}.tres"
        tres.write_text(WEAPON_TRES.format(
            steps=6, alt="", alt_prop="", suppressed="false", noise=d["noise"],
            flash="1.0", fire_sound=f"rtv_{gid}_fire",
            fire_auto=(f"fire_sound_auto = &\"rtv_{gid}_fire_auto\"\n" if f"rtv_{gid}_fire_auto" in sounds else ""),
            reload_sound=f"rtv_{gid}_reload", reload_empty_sound=f"rtv_{gid}_reload_empty",
            **common), encoding="utf-8")


def write_attachment(name: str, a: dict) -> None:
    dst = ATTACH / name
    root = a["root"]
    g = lambda k: (root.get(k) or "").strip('"') if root is not None else ""  # noqa: E731
    subtype = {"Optic": "optic", "Muzzle": "muzzle", "Laser": "laser"}.get(g("subtype"), "optic")
    mats = a["surfaces"]
    steps = 4 + len(mats)
    ext = "".join(f'[ext_resource type="Material" path="{m}" id="{4 + i}_mat{i}"]\n' for i, m in enumerate(mats))
    surf = ", ".join(f'ExtResource("{4 + i}_mat{i}")' for i in range(len(mats)))
    tres = dst / "attachment.tres"
    ret = g("reticleSize").strip("Vector3()") or "0.1, 0.2, 0.3"
    ret_pip = g("reticleSizeP").strip("Vector3()") or "0.1, 0.2, 0.3"
    beam_ext, beam_ref = "", "null"
    if a["beam"]:
        beam_ext = f'[ext_resource type="Mesh" path="{a["beam"]}" id="beam"]\n'
        beam_ref = 'ExtResource("beam")'
        steps += 1
    tres.write_text(ATTACHMENT_TRES.format(
        steps=steps, icon="res://content/weapons/rtv/attachments/%s/icon.png" % name,
        mesh=a["mesh"], materials=ext, beam_ext=beam_ext,
        aid="rtv_att_%s" % name.lower(),
        display=a["display"], subtype=subtype,
        scope=str(g("scope") == "true").lower(), variable=str(g("variable") == "true").lower(),
        secondary=str(g("secondary") == "true").lower(),
        has_mount=str(g("hasMount") == "true").lower(),
        reticle=ret, reticle_pip=ret_pip,
        surfaces=surf, pip=str(a["pip"]).lower(), laser=str(subtype == "laser").lower(),
        beam=beam_ref,
    ), encoding="utf-8")


def update_catalog() -> None:
    """Rebuild the inventory catalog from data/ammo/*.tres and data/magazines/*.tres."""
    ammo = sorted((ROOT / "data" / "ammo").glob("*.tres"))
    mags = sorted((ROOT / "data" / "magazines").glob("*.tres"))
    lines = ['[gd_resource type="Resource" script_class="InventoryCatalog" load_steps=%d format=3]\n' % (len(ammo) + len(mags) + 3),
             '\n[ext_resource type="Script" path="res://game/inventory/inventory_catalog.gd" id="1_s"]\n']
    for i, f in enumerate(ammo):
        lines.append(f'[ext_resource type="Resource" path="res://data/ammo/{f.name}" id="{2 + i}_a"]\n')
    for i, f in enumerate(mags):
        lines.append(f'[ext_resource type="Resource" path="res://data/magazines/{f.name}" id="{2 + len(ammo) + i}_m"]\n')
    lines.append('\n[ext_resource type="Script" path="res://game/inventory/ammo_type.gd" id="9_t"]\n')
    lines.append('[ext_resource type="Script" path="res://game/inventory/magazine_type.gd" id="10_t"]\n')
    lines.append("\n[resource]\n")
    lines.append('script = ExtResource("1_s")\n')
    lines.append("ammo = Array[ExtResource(\"9_t\")]([%s])\n" % ", ".join(f'ExtResource("{2 + i}_a")' for i in range(len(ammo))))
    lines.append("magazines = Array[ExtResource(\"10_t\")]([%s])\n" % ", ".join(f'ExtResource("{2 + len(ammo) + i}_m")' for i in range(len(mags))))
    (ROOT / "data" / "inventory" / "catalog.tres").write_text("".join(lines), encoding="utf-8")
    print(f"  catalog: {len(ammo)} ammo, {len(mags)} magazines")


def update_bank(sounds: dict[str, list[str]]) -> None:
    bank = ROOT / "data" / "audio" / "sound_bank.tres"
    text = bank.read_text(encoding="utf-8")
    # Drop every previous RTV row, then re-add from what the importer wrote.
    text = re.sub(r'\[ext_resource type="AudioStream" path="[^"]*rtv[^"]*" id="[^"]*"\]\n', "", text)
    text = re.sub(r'&"rtv_[^"]+": \[[^\]]*\],?\n', "", text)
    ids = [int(m.group(1)) for m in re.finditer(r'id="(\d+)_', text)]
    nxt = max(ids) + 1
    ext_lines, dict_lines = [], []
    for bank_id in sorted(sounds):
        for wav in sounds[bank_id]:
            ext_lines.append(f'[ext_resource type="AudioStream" path="{wav}" id="{nxt}_{bank_id}"]')
            dict_lines.append(f'&"{bank_id}": [ExtResource("{nxt}_{bank_id}")],')
            nxt += 1
    anchor = '[ext_resource type="Script" path="res://game/audio/sound_bank.gd" id="1_bank"]'
    text = text.replace(anchor, anchor + "\n" + "\n".join(ext_lines), 1)
    text = text.rstrip()
    assert text.endswith("}")
    text = text[:text.rfind("}")] + "\n".join(dict_lines) + "\n}\n"
    n_ext = len(re.findall(r"\[ext_resource", text))
    n_sub = len(re.findall(r"\[sub_resource", text))
    text = re.sub(r"load_steps=\d+", f"load_steps={n_ext + n_sub + 1}", text, count=1)
    bank.write_text(text, encoding="utf-8")
    print(f"  sound bank: {len(dict_lines)} rtv rows")


def copy_extras(force: bool) -> None:
    includes: dict[str, str] = {}
    for inc in sorted((SANDBOX / "shaders").glob("*.gdshaderinc")):
        t = SHADERS / inc.name
        if force or not t.exists():
            shutil.copy2(inc, t)
        includes[inc.name] = t.read_text(encoding="utf-8")
    SHADERS.mkdir(parents=True, exist_ok=True)
    for f in sorted((SANDBOX / "shaders").glob("*.gdshader")):
        t = SHADERS / f.name
        if force or not t.exists():
            text = f.read_text(encoding="utf-8")
            # This Godot build rejects #include lines, so inline the include files.
            def inline(m: re.Match) -> str:
                return includes.get(Path(m.group(1)).name, m.group(0))
            text = re.sub(r'#include\s+"([^"]*)"', inline, text)
            t.write_text(text, encoding="utf-8")
    gtex = ROOT / "content" / "weapons" / "rtv" / "textures" / "global"
    gtex.mkdir(parents=True, exist_ok=True)
    for f in sorted((SANDBOX / "textures" / "global").glob("*.png")):
        t = gtex / f.name
        if force or not t.exists():
            shutil.copy2(f, t)
    for sub in ("character/footsteps", "character/handling", "character/movement",
                "effects/water", "ui"):
        src = SANDBOX / "audio" / sub
        if not src.is_dir():
            continue
        dst = AUDIO_SHARED / sub
        dst.mkdir(parents=True, exist_ok=True)
        for wav in sorted(src.glob("*.wav")):
            t = dst / wav.name
            if force or not t.exists():
                shutil.copy2(wav, t)
    shared = AUDIO_GUNS / "shared"
    shared.mkdir(parents=True, exist_ok=True)
    for sub in ("tails", "casings", "malfunctions"):
        sdir = SANDBOX / "audio" / "effects" / sub
        if not sdir.is_dir():
            continue
        for wav in sorted(sdir.glob("*.wav")):
            t = shared / f"{sub}_{wav.name}"
            if force or not t.exists():
                shutil.copy2(wav, t)


def remove_legacy(names: list[str]) -> None:
    legacy = ROOT / "content" / "weapons" / "rtv"
    for gid in names:
        d = legacy / gid
        if d.is_dir():
            shutil.rmtree(d)
    if AUDIO_GUNS.is_dir():
        for child in AUDIO_GUNS.iterdir():
            if child.is_dir():
                shutil.rmtree(child)
    for stale in (ROOT / "data" / "weapons").glob("rtv_*.tres"):
        stale.unlink()
    print("  legacy layout removed")


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--force", action="store_true", help="overwrite already imported files")
    a = p.parse_args()
    names = gun_names()
    remove_legacy(sorted(names))
    print("guns:")
    info = {}
    for gid in sorted(names):
        info[gid] = copy_gun_binaries(gid, True)
        print(f"  {gid}: {info[gid]['display']}")
    print("attachments:")
    att_info = {}
    for adir in sorted((SANDBOX / "attachments").iterdir()):
        if not adir.is_dir():
            continue
        att_info[adir.name] = copy_attachment_binaries(adir.name, True)
        print(f"  {adir.name}")
    copy_extras(a.force)
    print("data:")
    sounds: dict[str, list[str]] = {}
    for gid in sorted(names):
        write_gun(gid, info[gid], sounds)
    for aname in sorted(att_info):
        if att_info[aname].get("shared"):
            continue
        write_attachment(aname, att_info[aname])
    print(f"  {len(sounds)} sound ids from {len(names)} guns")
    update_bank(sounds)
    update_catalog()
    print("next: godot --headless --path . --import")


if __name__ == "__main__":
    main()
