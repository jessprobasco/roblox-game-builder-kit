#!/usr/bin/env python3
"""Build a Roblox place file (.rbxlx) from a game's Rojo project file, without needing Rojo.

Usage:
    python3 tools/build_place.py games/MiniArmyTD            # -> games/MiniArmyTD/build/MiniArmyTD-v<version>.rbxlx
    python3 tools/build_place.py games/MiniArmyTD -o out.rbxlx

Supports the subset of the Rojo project format these games use:
  - "$path" to a single .lua/.luau file (suffix decides Script / LocalScript / ModuleScript)
  - "$className" with simple "$properties": bool, number, string,
    Size [x,y,z], Color [r,g,b] (0-1 floats), CFrame {"CFrame": {"position", "orientation"}},
    Material / *Surface enums by name.
If you need more (folders via $path, models, attributes), use `rojo build` instead.
"""
import argparse
import json
import os
import sys
from xml.sax.saxutils import escape

MATERIALS = {
    "Plastic": 256, "SmoothPlastic": 272, "Neon": 288, "Wood": 512, "WoodPlanks": 528,
    "Marble": 784, "Slate": 800, "Concrete": 816, "Granite": 832, "Brick": 848,
    "Pebble": 864, "Cobblestone": 880, "Metal": 1088, "Grass": 1280, "Sand": 1296,
    "Fabric": 1312, "Ice": 1536, "Glass": 1568, "ForceField": 1584,
}
SURFACES = {"Smooth": 0, "Glue": 1, "Weld": 2, "Studs": 3, "Inlet": 4, "Universal": 5}

_ref = [0]


def ref():
    _ref[0] += 1
    return f"RBX{_ref[0]:08X}"


def script_class(path):
    name = os.path.basename(path)
    if name.endswith((".server.lua", ".server.luau")):
        return "Script"
    if name.endswith((".client.lua", ".client.luau")):
        return "LocalScript"
    return "ModuleScript"


def color_uint(rgb):
    r, g, b = (max(0, min(255, round(c * 255))) for c in rgb)
    return (0xFF << 24) | (r << 16) | (g << 8) | b


def prop_xml(name, value):
    if name == "Size":
        x, y, z = value
        return f'<Vector3 name="size"><X>{x}</X><Y>{y}</Y><Z>{z}</Z></Vector3>'
    if name == "Color":
        return f'<Color3uint8 name="Color3uint8">{color_uint(value)}</Color3uint8>'
    if name == "CFrame":
        cf = value.get("CFrame", value)
        x, y, z = cf["position"]
        o = cf.get("orientation", [[1, 0, 0], [0, 1, 0], [0, 0, 1]])
        rot = "".join(f"<R{i}{j}>{o[i][j]}</R{i}{j}>" for i in range(3) for j in range(3))
        return f'<CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>{rot}</CoordinateFrame>'
    if name == "Material":
        return f'<token name="Material">{MATERIALS[value]}</token>'
    if name.endswith("Surface") and isinstance(value, str):
        return f'<token name="{name}">{SURFACES[value]}</token>'
    if isinstance(value, bool):
        return f'<bool name="{name}">{str(value).lower()}</bool>'
    if isinstance(value, (int, float)):
        return f'<float name="{name}">{value}</float>'
    if isinstance(value, str):
        return f'<string name="{name}">{escape(value)}</string>'
    raise ValueError(f"Unsupported property {name}={value!r}; use `rojo build` for this project")


def node_xml(name, node, base_dir, class_name=None):
    props = node.get("$properties", {})
    children = {k: v for k, v in node.items() if not k.startswith("$")}
    inner = [f'<string name="Name">{escape(name)}</string>']
    if "$path" in node:
        path = os.path.join(base_dir, node["$path"])
        if not os.path.isfile(path):
            raise FileNotFoundError(path)
        class_name = script_class(path)
        with open(path, encoding="utf-8") as f:
            source = f.read().replace("]]>", "]]]]><![CDATA[>")
        inner.append(f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>')
    class_name = node.get("$className", class_name or name)
    inner += [prop_xml(k, v) for k, v in props.items()]
    kids = "".join(node_xml(k, v, base_dir) for k, v in children.items())
    return f'<Item class="{class_name}" referent="{ref()}"><Properties>{"".join(inner)}</Properties>{kids}</Item>\n'


def build(game_dir, out=None):
    with open(os.path.join(game_dir, "default.project.json"), encoding="utf-8") as f:
        project = json.load(f)
    tree = project["tree"]
    services = "".join(node_xml(k, v, game_dir) for k, v in tree.items() if not k.startswith("$"))
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
        f"{services}</roblox>\n"
    )
    if not out:
        version = ""
        meta = os.path.join(game_dir, "game.json")
        if os.path.isfile(meta):
            with open(meta, encoding="utf-8") as f:
                version = "-v" + json.load(f).get("version", "")
        out = os.path.join(game_dir, "build", f'{project["name"]}{version}.rbxlx')
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    with open(out, "w", encoding="utf-8") as f:
        f.write(xml)
    return out


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("game_dir", help="e.g. games/MiniArmyTD")
    ap.add_argument("-o", "--out", help="output .rbxlx path (default: <game>/build/<name>.rbxlx)")
    args = ap.parse_args()
    try:
        print("Built", build(args.game_dir, args.out))
    except Exception as e:  # noqa: BLE001
        print("Build failed:", e, file=sys.stderr)
        sys.exit(1)
