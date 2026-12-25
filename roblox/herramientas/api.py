#!/usr/bin/env python3
"""Recorta el volcado oficial de la API de Roblox a las clases que usan los juegos.

    herramientas/api.py ruta/Full-API-Dump.json  →  herramientas/mundo/api.json

El simulador (herramientas/mundo) valida contra ese recorte cada propiedad, método y
evento que toca el código: usar algo que no existe, de sólo lectura o prohibido para
los scripts es un error, igual que en Roblox.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "herramientas" / "mundo" / "api.json"
BASE = """DataModel Workspace Terrain Players Player PlayerGui PlayerScripts Backpack StarterGui
StarterPlayer StarterPlayerScripts StarterCharacterScripts StarterPack ReplicatedStorage
ReplicatedFirst ServerScriptService ServerStorage Lighting SoundService TextChatService Teams
RunService Script LocalScript ModuleScript Folder Model Part SpawnLocation Humanoid Camera
InputObject UserInputService GuiService ContextActionService TweenService Tween HttpService
DataStoreService GlobalDataStore DataStore OrderedDataStore DataStorePages DataStoreKeyInfo
DataStoreOptions DataStoreGetOptions DataStoreSetOptions DataStoreIncrementOptions
MarketplaceService MessagingService SocialService AnalyticsService ConfigService ConfigSnapshot
AdService PolicyService Debris CollectionService ContentProvider LocalizationService Stats
RemoteEvent UnreliableRemoteEvent RemoteFunction BindableEvent BindableFunction ViewportFrame
WorldModel Sound SoundGroup Attachment Weld WeldConstraint Motor6D Beam Trail ParticleEmitter
PointLight SpotLight Highlight BillboardGui SurfaceGui ScreenGui Frame CanvasGroup TextLabel
TextButton TextBox ImageLabel ImageButton ScrollingFrame UIListLayout UIGridLayout UIPageLayout
UIPadding UICorner UIStroke UIGradient UIScale UIAspectRatioConstraint UISizeConstraint
UITextSizeConstraint UIFlexItem ColorCorrectionEffect BloomEffect BlurEffect SunRaysEffect
DepthOfFieldEffect Atmosphere Sky Clouds StringValue NumberValue IntValue BoolValue ObjectValue
ProximityPrompt ExperienceInviteOptions Decal Texture MeshPart SpecialMesh WedgePart
CornerWedgePart Animator Animation AnimationTrack HumanoidDescription HapticEffect HapticService
UserGameSettings TeleportService BadgeService Chat VoiceChatService""".split()


# El volcado los da por obligatorios, pero el motor (y su documentación) los trata como
# opcionales.
OPTIONAL = {("WaitForChild", "timeOut"), ("GetSortedAsync", "minValue"), ("GetSortedAsync", "maxValue")}


def security(member: dict) -> tuple[bool, bool]:
    level = member.get("Security", "None")
    if isinstance(level, str):
        level = {"Read": level, "Write": level}
    return level.get("Read", "None") != "None", level.get("Write", "None") != "None"


def main() -> None:
    dump = json.loads(pathlib.Path(sys.argv[1]).read_text())
    classes = {entry["Name"]: entry for entry in dump["Classes"]}
    wanted = {name for name in BASE if name in classes}
    for path in ROOT.rglob("*.luau"):
        if "herramientas" in path.parts:
            continue
        for word in re.findall(r'"([A-Z][A-Za-z0-9]+)"', path.read_text(encoding="utf-8")):
            if word in classes:
                wanted.add(word)
    for name in list(wanted):
        while name in classes:
            wanted.add(name)
            name = classes[name]["Superclass"]

    out: dict = {}
    for name in sorted(wanted):
        entry = classes[name]
        props, methods, events, callbacks = {}, {}, {}, {}
        for member in entry["Members"]:
            tags = [t for t in (member.get("Tags") or []) if isinstance(t, str)]
            locked_read, locked_write = security(member)
            flags = ""
            flags += "r" if "ReadOnly" in tags else ""
            flags += "n" if "NotScriptable" in tags else ""
            flags += "x" if locked_read else ""
            flags += "w" if locked_write else ""
            flags += "d" if "Deprecated" in tags else ""
            flags += "k" if "NotReplicated" in tags else ""
            flags += "y" if "Yields" in tags or member["MemberType"] == "YieldFunction" else ""
            kind = member["MemberType"]
            if kind == "Property":
                value = member["ValueType"]
                props[member["Name"]] = [value["Category"], value["Name"], flags]
            elif kind == "Event":
                events[member["Name"]] = flags
            elif kind == "Callback":
                callbacks[member["Name"]] = flags
            else:
                params = [
                    [
                        p["Name"],
                        p["Type"]["Category"],
                        p["Type"]["Name"],
                        1 if "Default" in p or (member["Name"], p["Name"]) in OPTIONAL else 0,
                    ]
                    for p in member.get("Parameters", [])
                ]
                methods[member["Name"]] = [params, flags]
        packed: dict = {"s": entry["Superclass"], "t": [t for t in entry.get("Tags") or [] if isinstance(t, str)]}
        for key, table in (("p", props), ("m", methods), ("e", events), ("c", callbacks)):
            if table:
                packed[key] = table
        out[name] = packed
    lines = ",\n".join(f'"{name}":' + json.dumps(value, separators=(",", ":")) for name, value in out.items())
    OUT.write_text("{\n" + lines + "\n}\n", encoding="utf-8")
    print(f"{len(out)} clases, {OUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
