#!/usr/bin/env python3
"""Construye un único archivo HTML autocontenido a partir de src/."""
import pathlib

root = pathlib.Path(__file__).parent
src = root / "src"
tpl = (src / "template.html").read_text(encoding="utf-8")
css = (src / "style.css").read_text(encoding="utf-8")
core = (src / "core.js").read_text(encoding="utf-8")
ui = (src / "ui.js").read_text(encoding="utf-8")

out = tpl.replace("/*__CSS__*/", css).replace("/*__CORE__*/", core).replace("/*__UI__*/", ui)
dest = root.parent / "TheLoopler.html"
dest.write_text(out, encoding="utf-8")
print(f"OK -> {dest}  ({len(out)/1024:.1f} KB)")
