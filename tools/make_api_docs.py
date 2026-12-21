# Writes docs/API.md from the /// comments and structs of the library's scripts. Run it after changing them:
#   python tools/make_api_docs.py
import os, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
S = "source/GMTiled_gml/scripts/"
FILES = [
    ("GMTiled", "Maps, layers, objects and tiles", "Script `GMTiled`."),
    ("GMTiled_draw", "Drawing", "Script `GMTiled_draw`."),
    ("GMTiled_place", "GameMaker layers and instances", "Script `GMTiled_place`."),
    ("GMTiled_solid", "What is solid", "Script `GMTiled_solid`."),
    ("GMTiled_world", "Worlds of many maps", "Script `GMTiled_world`."),
]
cell = lambda s: s.replace("|", "\\|")
out = ["# GMTiled API", "", "Written by `tools/make_api_docs.py` from the comments in the scripts; edit those, not this file.", "", "Parameters in [brackets] can be left out.", ""]
missing = []


def entry(doc, title, call, new=False):
    """One function: its text, parameters and what it returns."""
    desc, params, ret, where = [], [], "", "desc"
    for d in doc:
        if d.startswith("@func"):
            call = d[5:].strip()
        elif d.startswith("@desc"):
            desc.append(d[5:].strip())
        elif p := re.match(r"@param \{(.+?)\} (\S+)\s*(.*)", d):
            params.append([p[2], p[1], p[3]])
            where = "param"
        elif r := re.match(r"@returns \{(.+?)\}\s*(.*)", d):
            ret = f"`{r[1]}` {r[2]}".strip()
            where = "ret"
        elif where == "desc":
            desc.append(d)
        elif where == "param":
            params[-1][2] += " " + d
        else:
            ret += " " + d
    if not desc and not ret:
        missing.append(title)
    out.extend([f"### {title}", "", f"`{'new ' if new else ''}{call}`", ""])
    if desc:
        out.extend([re.sub(r" ?\n(- [^\n]*)", r"\n\1", "".join(("\n" if d.startswith("- ") else " ") + d for d in desc).strip()), ""])
    for p in params:
        out.append(f"- `{p[0]}` ({p[1]}) {p[2]}".rstrip())
    if params:
        out.append("")
    if ret:
        out.extend([f"Returns {ret}", ""])


for path, name, intro in FILES:
    lines = open(os.path.join(ROOT, S + path + "/" + path + ".gml"), encoding="utf-8").read().splitlines()
    out += [f"## {name}", "", intro, ""]
    doc, inside = [], ""
    for i, line in enumerate(lines):
        text = line.strip()
        if text.startswith("///"):
            doc.append(text[3:].strip())
            continue
        if line == "}":
            inside = ""
        f = re.match(r"function (\w+)\((.*)\)( constructor)?", line)
        m = re.match(r"    static (\w+) = function\(", line)
        if f and not f[1].startswith("__") and "@ignore" not in " ".join(doc):
            inside = f[1] if f[3] else ""
            entry(doc, ("struct " if f[3] else "") + f[1], f"{f[1]}({f[2]})", bool(f[3]) and bool(f[2]))
            if f[3]:
                fields = []
                for l in lines[i + 1:]:
                    if l.startswith("}") or "function" in l:
                        break
                    if g := re.match(r"    (?:self\.)?([a-z]\w*) = (.+?);\s*(?://\s*(.*))?$", l):
                        fields.append(f"| `{g[1]}` | `{cell(g[2])}` | {cell(g[3] or '')} |")
                if fields:
                    out += ["| Field | Starts as | |", "|---|---|---|"] + fields + [""]
        elif m and inside and not m[1].startswith("__") and "@ignore" not in " ".join(doc):
            entry(doc, f"{inside}.{m[1]}", m[1])
        doc = []

os.makedirs(os.path.join(ROOT, "docs"), exist_ok=True)
open(os.path.join(ROOT, "docs/API.md"), "w", encoding="utf-8", newline="\n").write("\n".join(out).rstrip() + "\n")
print("docs/API.md:", sum(l.startswith("### ") for l in out), "entries; undocumented:", missing)
