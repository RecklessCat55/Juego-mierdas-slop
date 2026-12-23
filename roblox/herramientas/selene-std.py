#!/usr/bin/env python3
"""Genera un roblox.yml mínimo para selene cuando no hay red (normalmente selene lo
descarga solo). Se escribe en la ruta indicada; no se versiona."""
import sys

LIBRES = """game workspace script plugin Enum Instance Vector3 Vector2 Vector3int16 CFrame Color3 UDim UDim2 Rect
Region3 Ray BrickColor NumberRange NumberSequence NumberSequenceKeypoint ColorSequence ColorSequenceKeypoint
TweenInfo RaycastParams OverlapParams PhysicalProperties Font Random DateTime Faces Axes task tick time elapsedTime
warn settings shared delay spawn wait SharedTable Secret Path2DControlPoint buffer bit32 utf8 debug os""".split()

with open(sys.argv[1], "w") as out:
    out.write("---\nbase: luau\nname: roblox\nglobals:\n")
    for nombre in LIBRES:
        out.write(f"  {nombre}:\n    any: true\n")
