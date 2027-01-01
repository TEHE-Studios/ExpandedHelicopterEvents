#!/usr/bin/env python3
"""
EHE Timeline Generator
Parses EHE_presets.lua (and any additional preset files) and outputs
a standalone timeline.html visualizer.

Usage (from tools/ directory):
    python generate.py
    python generate.py --extra ../Contents/media/lua/shared/SWH_presets.lua

Output: tools/timeline.html  (open directly in any browser, no server needed)
"""

import re
import json
import math
import argparse
import sys
import textwrap
from pathlib import Path

# Optional: Lua-based simulation for accurate initial counts in the HTML
def _try_install_lupa():
    try:
        import lupa  # noqa: F401
        return True
    except ImportError:
        pass
    try:
        import subprocess
        subprocess.check_call(
            [sys.executable, "-m", "pip", "install", "lupa", "--break-system-packages", "-q"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        return True
    except Exception:
        return False

try:
    _try_install_lupa()
    from simulate import run_simulation as _lua_simulate
    from simulate import compute_average_weather as _compute_avg_weather
    _LUA_SIM_AVAILABLE = True
except ImportError:
    _LUA_SIM_AVAILABLE = False
    _compute_avg_weather = None

SCRIPT_DIR  = Path(__file__).parent
OUTPUT_FILE = SCRIPT_DIR / "timeline.html"

# Glob patterns for preset discovery, relative to SCRIPT_DIR (tools/).
# The version folder (e.g. "42.15", "common") is matched with *.
# All matching files are collected; later files extend earlier ones.
DEFAULT_PRESET_GLOBS = [
    "../Contents/mods/*/*/media/lua/shared/EHE_presets.lua",
    "../Contents/mods/*/*/media/lua/shared/SWH_presets.lua",
]

# Keep this for validate.py import compatibility
DEFAULT_PRESET_PATHS = DEFAULT_PRESET_GLOBS


def resolve_default_paths():
    """
    Expand DEFAULT_PRESET_GLOBS against the filesystem.
    Returns an ordered list of resolved Path objects, deduplicated.
    Returns an empty list if nothing matches (caller handles the error).
    """
    found = []
    for pattern in DEFAULT_PRESET_GLOBS:
        for m in sorted(SCRIPT_DIR.glob(pattern)):
            if m not in found:
                found.append(m)
    return found

# ── GLOBAL DEFAULTS (populated at runtime from EHE_heliVariables.lua) ──
DEFAULTS = {}

# ── SANDBOX FREQUENCY VARS ─────────────────────────────────────────────
# Populated at runtime by load_sandbox_freq_vars() in main().
SANDBOX_FREQ_VARS = []

MAIN_VARIABLES_GLOBS = [
    "../Contents/mods/*/*/media/lua/server/EHE_heliVariables.lua",
    "../Contents/mods/*/*/media/lua/shared/EHE_heliVariables.lua",
    "../Contents/mods/*/*/media/lua/client/EHE_heliVariables.lua",
    "../Contents/mods/*/media/lua/server/EHE_heliVariables.lua",
    "../Contents/mods/*/media/lua/shared/EHE_heliVariables.lua",
]

SANDBOX_FILE_GLOBS = [
    "../Contents/mods/*/*/media/sandbox-options.txt",
    "../Contents/mods/*/sandbox-options.txt",
]

TRANSLATE_FILE_GLOBS = [
    "../Contents/mods/*/*/media/lua/shared/Translate/EN/*.txt",
    "../Contents/mods/*/*/media/lua/shared/Translate/EN.txt",
    "../Contents/mods/*/media/lua/shared/Translate/EN/*.txt",
]

# Fallback labels used when no translation file is found.
_FREQ_LABEL_FALLBACK = {
    1: "Never",
    2: "Rarely",
    3: "Sometimes",
    4: "Often",
    5: "Very Often",
    6: "Insane",
}


def load_freq_enum_labels(value_translation_key="ExpandedHeli_Frequency"):
    """
    Parse the frequency enum labels from translation files.
    Looks for lines like:
        ExpandedHeli_Frequency_1 = "Never",
        ExpandedHeli_Frequency_2 = "Uncommon",
        ...
    Returns a dict {1: "Never", 2: "Uncommon", ...}.
    Falls back to _FREQ_LABEL_FALLBACK if nothing is found.
    """
    labels = {}
    pat = re.compile(
        rf'{re.escape(value_translation_key)}_(\d+)\s*=\s*"([^"]+)"'
    )
    found_files = []
    for pattern in TRANSLATE_FILE_GLOBS:
        for m in sorted(SCRIPT_DIR.glob(pattern)):
            if m not in found_files:
                found_files.append(m)
    for path in found_files:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except Exception:
            continue
        for m in pat.finditer(text):
            idx = int(m.group(1))
            labels[idx] = m.group(2)
    if labels:
        print(f"  Loaded {len(labels)} frequency labels from translation files.")
        return labels
    return dict(_FREQ_LABEL_FALLBACK)


def _parse_lua_value(s):
    """
    Parse a single Lua scalar or table literal from string s.
    Returns a Python value, or the raw string if unparseable.
    """
    s = s.strip().rstrip(",")
    if s == "true":  return True
    if s == "false": return False
    if s == "nil":   return None
    if (s.startswith('"') and s.endswith('"')) or \
       (s.startswith("'") and s.endswith("'")):
        return s[1:-1]
    if s.startswith("{") and s.endswith("}"):
        inner = s[1:-1].strip()
        if not inner:
            return {}
        # Named fields: {r=1,g=0,b=0}
        if re.match(r'\w+\s*=', inner):
            result = {}
            for m in re.finditer(r'(\w+)\s*=\s*([^,}]+)', inner):
                result[m.group(1)] = _parse_lua_value(m.group(2))
            return result
        # Array: {1, 2, 3} or {"a","b"}
        parts = [p.strip() for p in inner.split(",") if p.strip()]
        return [_parse_lua_value(p) for p in parts]
    try:
        if "." in s:
            return float(s)
        return int(s)
    except ValueError:
        return s


def load_main_variable_defaults():
    """
    Read eHelicopter default fields from EHE_heliVariables.lua.
    Handles both table-literal style ({ key = val }) and
    dot-assignment style (eHelicopter.key = val), including multi-line values.
    """
    found_files = []
    for pattern in MAIN_VARIABLES_GLOBS:
        for path in sorted(SCRIPT_DIR.glob(pattern)):
            if path not in found_files:
                found_files.append(path)

    for path in found_files:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except Exception:
            continue

        result = {}

        # Strategy 1: dot-assignment  eHelicopter.key = value
        # Values may span multiple lines (nested tables), so we scan
        # character-by-character from the `=` to find the complete value.
        skip_keys = {"variableBackUp", "initialVars", "temporaryVariables"}
        header_pat = re.compile(r'^(?:eHelicopter|vars)\.(\w+)\s*=\s*', re.MULTILINE)
        for hm in header_pat.finditer(text):
            key = hm.group(1)
            if key in skip_keys:
                continue
            val_start = hm.end()
            # Collect the full value: track brace/bracket depth and string state
            pos   = val_start
            depth = 0
            n     = len(text)
            in_str, str_char = False, None
            while pos < n:
                ch = text[pos]
                if in_str:
                    if ch == "\\" :
                        pos += 2
                        continue
                    if ch == str_char:
                        in_str = False
                elif ch in ('"', "'"):
                    in_str, str_char = True, ch
                elif ch in ("{", "["):
                    depth += 1
                elif ch in ("}", "]"):
                    depth -= 1
                    if depth < 0:
                        break
                elif ch in (",", "\n") and depth == 0:
                    break
                pos += 1
            val_str = text[val_start:pos].strip()
            # Strip trailing line comment
            val_str = re.sub(r'\s*--[^\n]*$', '', val_str, flags=re.MULTILINE).strip()
            if val_str:
                result[key] = _parse_lua_value(val_str)

        # Strategy 2: table-literal fallback  eHelicopter = { ... }
        if not result:
            tm = re.search(r'\beHelicopter\s*=\s*\{', text)
            if tm:
                try:
                    table, _ = parse_table(text, tm.end() - 1)
                    if isinstance(table, dict):
                        result = table
                except Exception:
                    pass

        if result:
            print(f"  Loaded {len(result)} eHelicopter defaults from: {path.name}")
            return {k: v for k, v in result.items() if not k.startswith("_")}

    return {}


def refresh_defaults():
    """Populate DEFAULTS from EHE_heliVariables.lua. Call before build_groups()."""
    loaded = load_main_variable_defaults()
    if loaded:
        DEFAULTS.update(loaded)
    else:
        print("  [WARN] EHE_heliVariables.lua not found or yielded no defaults — DEFAULTS will be empty.")


def load_sandbox_defaults():
    """Parse default values for every option in sandbox-options.txt files."""
    found_files = []
    for pattern in SANDBOX_FILE_GLOBS:
        for m in sorted(SCRIPT_DIR.glob(pattern)):
            if m not in found_files:
                found_files.append(m)
    defaults = {}
    for path in found_files:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except Exception:
            continue
        for m in re.finditer(r'option\s+\w+\.(\w+)\s*\{([^}]*)\}', text, re.DOTALL):
            key = m.group(1)
            body = m.group(2)
            dm = re.search(r'\bdefault\s*=\s*([^\s,\n]+)', body)
            tm = re.search(r'\btype\s*=\s*(\w+)', body)
            if not dm:
                continue
            raw = dm.group(1)
            typ = tm.group(1).lower() if tm else "integer"
            if raw == "true":
                defaults[key] = True
            elif raw == "false":
                defaults[key] = False
            elif typ in ("integer", "enum"):
                try:
                    defaults[key] = int(raw)
                except ValueError:
                    pass
            elif typ == "double":
                try:
                    defaults[key] = float(raw)
                except ValueError:
                    pass
    return defaults


def load_sandbox_freq_vars():
    import re as _re
    found_files = []
    for pattern in SANDBOX_FILE_GLOBS:
        for m in sorted(SCRIPT_DIR.glob(pattern)):
            if m not in found_files:
                found_files.append(m)
    if not found_files:
        return []
    vars_seen = {}
    order = []
    for path in found_files:
        text = path.read_text(encoding='utf-8', errors='replace')
        for m in _re.finditer(
            r'option\s+\w+\.Frequency_(\w+)\s*\{[^}]*type\s*=\s*enum',
            text, _re.DOTALL
        ):
            key = m.group(1)
            if key not in vars_seen:
                label = key.replace('_', ' ').replace('-', ' ').title()
                vars_seen[key] = {"key": key, "label": label, "affectsIDs": [key]}
                order.append(key)
        print(f"  Loaded sandbox options from: {path.name} ({len(order)} freq vars)")
    return [vars_seen[k] for k in order]


def build_freq_affects(all_presets):
    """
    Extend affectsIDs for frequency vars using the optional frequencyKey field.
    Presets that declare frequencyKey = "someKey" are appended to that sandbox
    var's affectsIDs list. Presets without frequencyKey rely on the direct key
    match already seeded in load_sandbox_freq_vars (affectsIDs starts as [key]).
    """
    key_to_sv = {sv["key"]: sv for sv in SANDBOX_FREQ_VARS}
    for pid, data in all_presets.items():
        if not data.get("forScheduling"):
            continue
        freq_key = data.get("frequencyKey")
        if not freq_key:
            continue
        sv = key_to_sv.get(freq_key)
        if sv and pid not in sv["affectsIDs"]:
            sv["affectsIDs"].append(pid)


# ── GROUP DEFINITIONS ──────────────────────────────────────────────────
# Order matters for display. Each rule: (id_prefix_or_exact, group_id)
SOURCE_COLORS = [
    "#4fc35a",  # first file  (green)
    "#c060e0",  # second file (purple)
    "#40e8e0",  # third file  (teal)
    "#e06030",  # fourth file (orange)
    "#8080ff",  # fifth file  (blue)
    "#e0c020",  # sixth file  (yellow)
    "#a8a8a8",  # fallback    (grey)
]

# Module-level store for raw source text, populated by main() before
# build_groups() is called, so build_preset_entry() can do raw-text checks.
_raw_source_texts = {}  # filename -> raw text


# ═══════════════════════════════════════════════════════════════════════
# LUA PARSER
# ═══════════════════════════════════════════════════════════════════════

def skip(s, i):
    """Skip whitespace and Lua comments."""
    n = len(s)
    while i < n:
        if s[i] in " \t\n\r":
            i += 1
        elif s[i:i+4] == "--[[":
            end = s.find("]]", i + 4)
            i = (end + 2) if end >= 0 else n
        elif s[i:i+2] == "--":
            end = s.find("\n", i)
            i = (end + 1) if end >= 0 else n
        else:
            break
    return i


def parse_value(s, i):
    """Parse any Lua value; return (value, new_pos)."""
    i = skip(s, i)
    n = len(s)
    if i >= n:
        return None, i

    c = s[i]

    if c == "{":
        return parse_table(s, i)

    if c == '"':
        j = i + 1
        while j < n and s[j] != '"':
            if s[j] == "\\":
                j += 1
            j += 1
        return s[i + 1:j], j + 1

    if c == "'":
        j = i + 1
        while j < n and s[j] != "'":
            if s[j] == "\\":
                j += 1
            j += 1
        return s[i + 1:j], j + 1

    # Keywords
    for kw, val in [("true", True), ("false", False), ("nil", None)]:
        end = i + len(kw)
        if s[i:end] == kw and (end >= n or not (s[end].isalnum() or s[end] == "_")):
            return val, end

    # Number
    m = re.match(r"-?(?:0x[0-9a-fA-F]+|[0-9]+\.?[0-9]*(?:[eE][+-]?[0-9]+)?)", s[i:])
    if m:
        tok = m.group(0)
        try:
            v = int(tok, 16) if "0x" in tok else (float(tok) if ("." in tok or "e" in tok.lower()) else int(tok))
        except ValueError:
            v = 0
        return v, i + len(tok)

    # Identifier or dotted name (function refs treated as opaque strings)
    m = re.match(r"[a-zA-Z_][a-zA-Z0-9_.]*", s[i:])
    if m:
        return m.group(0), i + len(m.group(0))

    return None, i + 1


def parse_table(s, i):
    """Parse a Lua table constructor { ... }; return (value, new_pos)."""
    assert s[i] == "{"
    i += 1
    arr, dct = [], {}

    while True:
        i = skip(s, i)
        if i >= len(s) or s[i] == "}":
            i += 1
            break
        if s[i] == ",":
            i += 1
            continue

        # ["key"] = value
        if s[i] == "[":
            i += 1
            key, i = parse_value(s, i)
            i = skip(s, i)
            if i < len(s) and s[i] == "]":
                i += 1
            i = skip(s, i)
            if i < len(s) and s[i] == "=":
                i += 1
            val, i = parse_value(s, i)
            if key is not None:
                dct[str(key)] = val
            continue

        # identifier = value  (but NOT ==)
        m = re.match(r"([a-zA-Z_][a-zA-Z0-9_]*)\s*=(?!=)", s[i:])
        if m:
            key = m.group(1)
            i += m.end()
            val, i = parse_value(s, i)
            dct[key] = val
            continue

        # positional array value
        val, i = parse_value(s, i)
        if val is not None:
            arr.append(val)

    if arr and not dct:
        return arr, i
    if dct and not arr:
        return dct, i
    merged = dict(dct)
    for idx, v in enumerate(arr):
        merged[idx + 1] = v
    return merged, i


def parse_preset_file(path):
    """
    Read a Lua file and extract preset definitions. Supports both syntaxes:
      B42.16+:  presetCore.registerPreset("id", { ... })
      Legacy:   eHelicopter_PRESETS["id"] = { ... }
    Returns dict of {preset_id: {fields...}}.
    """
    try:
        text = Path(path).read_text(encoding="utf-8", errors="replace")
    except FileNotFoundError:
        print(f"  [SKIP] Not found: {path}")
        return {}

    # Collect (text_pos, preset_id, body_start_pos) from both syntaxes.
    all_matches = []

    for m in re.finditer(
        r'presetCore\.registerPreset\(\s*"([^"]+)"\s*,\s*\{',
        text, re.MULTILINE
    ):
        all_matches.append((m.start(), m.group(1), m.end() - 1))

    for m in re.finditer(
        r'eHelicopter_PRESETS\["([^"]+)"\]\s*=\s*\{',
        text, re.MULTILINE
    ):
        all_matches.append((m.start(), m.group(1), m.end() - 1))

    all_matches.sort(key=lambda x: x[0])

    presets = {}
    for text_pos, preset_id, body_start in all_matches:
        try:
            data, _ = parse_table(text, body_start)
        except Exception as e:
            print(f"  [WARN] Parse error in '{preset_id}': {e}")
            data = {}

        if not isinstance(data, dict):
            data = {}

        preceding = text[max(0, text_pos - 300) : text_pos]
        comment_matches = re.findall(r"--\s*([^\n\-][^\n]*)", preceding)
        description = comment_matches[-1].strip() if comment_matches else ""

        data["_id"]          = preset_id
        data["_description"] = description
        data["_source"]      = Path(path).name
        presets[preset_id]   = data

    print(f"  Parsed {len(presets)} presets from {Path(path).name}")
    return presets


# ═══════════════════════════════════════════════════════════════════════
# DATA BUILDING
# ═══════════════════════════════════════════════════════════════════════

def lua_color_to_hex(color):
    """Convert {r=0.37, g=1.00, b=0.27} dict to '#rrggbb'."""
    if not isinstance(color, dict):
        return None
    r = int(min(color.get("r", 1.0), 1.0) * 255)
    g = int(min(color.get("g", 1.0), 1.0) * 255)
    b = int(min(color.get("b", 1.0), 1.0) * 255)
    return f"#{r:02x}{g:02x}{b:02x}"


# infer_group removed -- grouping is now by source file, not by prefix rules.


def get_freq_key(preset_id):
    for sv in SANDBOX_FREQ_VARS:
        if preset_id in sv["affectsIDs"]:
            return sv["key"]
    return None


def parse_random_selection(raw):
    """Parse presetRandomSelection array into [{id, weight}]."""
    if isinstance(raw, dict):
        # Mixed table: collect numeric-keyed entries in order
        raw = [raw[k] for k in sorted(raw.keys(), key=lambda x: int(x) if str(x).isdigit() else 9999)]
    if not isinstance(raw, list):
        return []
    result = []
    i = 0
    while i < len(raw):
        if isinstance(raw[i], str):
            pid = raw[i]
            weight = 1
            if i + 1 < len(raw) and isinstance(raw[i + 1], (int, float)):
                weight = int(raw[i + 1])
                i += 1
            result.append({"id": pid, "weight": weight})
        i += 1
    return result


def parse_progression(raw):
    """Parse presetProgression dict into sorted [{id, factor}]."""
    if not isinstance(raw, dict):
        return []
    items = []
    for pid, factor in raw.items():
        if isinstance(factor, (int, float)):
            items.append({"id": pid, "factor": float(factor)})
    items.sort(key=lambda x: x["factor"])
    return items


def interpolate_color(hex_start, hex_end, t):
    """Interpolate between two hex colors, t in [0,1]."""
    def hx(h):
        h = h.lstrip("#")
        return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))
    r1, g1, b1 = hx(hex_start)
    r2, g2, b2 = hx(hex_end)
    r = int(r1 + (r2 - r1) * t)
    g = int(g1 + (g2 - g1) * t)
    b = int(b1 + (b2 - b1) * t)
    return f"#{r:02x}{g:02x}{b:02x}"


def resolve_color(pid, all_presets, group_color, _visited=None):
    """
    Return the hex color for a preset, walking its inherit chain until a
    markerColor is found. Falls back to group_color if none exists anywhere
    in the chain.
    """
    if _visited is None:
        _visited = set()
    if pid in _visited:
        return group_color
    _visited.add(pid)

    data = all_presets.get(pid, {})
    mc = data.get("markerColor")
    if isinstance(mc, dict):
        c = lua_color_to_hex(mc)
        if c:
            return c

    inherit_raw = data.get("inherit")
    if isinstance(inherit_raw, list):
        parents = inherit_raw
    elif isinstance(inherit_raw, dict):
        parents = list(inherit_raw.values())
    else:
        parents = []

    for parent_id in parents:
        if isinstance(parent_id, str):
            c = resolve_color(parent_id, all_presets, group_color, _visited)
            if c != group_color:
                return c

    return group_color


def build_preset_entry(pid, data, all_presets, group_color):
    """Build a single preset dict for the JS data structure."""
    f   = lambda key, default=None: data.get(key, DEFAULTS.get(key, default))

    start_factor  = float(f("eventStartDayFactor",  0))
    cutoff_factor = float(f("eventCutOffDayFactor",  0.34))
    _wraw = f("eventSpawnWeight", 10)
    if isinstance(_wraw, list):
        spawn_weight   = int(_wraw[0])   if len(_wraw)>0 else 10
        weight_dropoff = float(_wraw[1]) if len(_wraw)>1 else None
        weight_min     = float(_wraw[2]) if len(_wraw)>2 else 1
        weight_span    = float(_wraw[3]) if len(_wraw)>3 else None
    else:
        spawn_weight   = int(_wraw) if _wraw is not None else 10
        weight_dropoff = None
        weight_min     = 1
        weight_span    = None

    _sfraw = f("schedulingFactor", 1)
    if isinstance(_sfraw, list):
        sched_factor   = float(_sfraw[0]) if len(_sfraw)>0 else 1
        sf_dropoff     = float(_sfraw[1]) if len(_sfraw)>1 else None
        sf_min         = float(_sfraw[2]) if len(_sfraw)>2 else 1
        sf_span        = float(_sfraw[3]) if len(_sfraw)>3 else None
    else:
        sched_factor   = float(_sfraw) if _sfraw is not None else 1
        sf_dropoff     = None
        sf_min         = 1
        sf_span        = None
    ignore_cont   = bool(f("ignoreContinueScheduling", False))
    for_sched     = bool(f("forScheduling",            False))
    marker_color  = f("markerColor")
    flight_hours  = f("flightHours")
    description   = data.get("_description", "")

    color = resolve_color(pid, all_presets, group_color)

    # Notes / warnings
    notes = []
    bug_notes = []

    # Check for schedulingFactor sentinel (one-time events)
    is_one_time = (sched_factor >= 99990)

    freq_key = get_freq_key(pid)
    freq_sv = next((sv for sv in SANDBOX_FREQ_VARS if sv["key"] == freq_key), None) if freq_key else None
    if freq_sv and not freq_sv["hasMatch"]:
        notes.append(f"Frequency_{freq_key} sandbox var does not match preset ID '{pid}' — freq control may not apply.")

    # Build progression
    progression = None
    is_random   = False

    raw_prog = data.get("presetProgression")
    raw_rand = data.get("presetRandomSelection")

    if isinstance(raw_prog, dict) and raw_prog:
        items = parse_progression(raw_prog)

        # Detect duplicate keys via raw text — Lua silently drops earlier entries,
        # so our parser only sees the last value and factor collisions are invisible.
        # Scan the raw source text for repeated ["key"] = entries in this preset's block.
        src = data.get("_source", "")
        raw_src_text = _raw_source_texts.get(src, "")
        if raw_src_text:
            import re as _re
            # Find this preset's presetProgression block in the raw text
            pat = _re.compile(
                rf'eHelicopter_PRESETS\["{_re.escape(pid)}"\].*?presetProgression\s*=\s*\{{([^}}]+)\}}',
                _re.DOTALL
            )
            pm = pat.search(raw_src_text)
            if pm:
                block = pm.group(1)
                keys_found = _re.findall(r'\["([^"]+)"\]\s*=', block)
                seen_keys = {}
                for k in keys_found:
                    if k in seen_keys:
                        bug_notes.append(
                            f'Duplicate key in presetProgression: ["{k}"] '
                            f'appears twice — earlier entry (={seen_keys[k]}) silently overwritten'
                        )
                    else:
                        val_m = _re.search(rf'\["{_re.escape(k)}"\]\s*=\s*([^,\n}}]+)', block)
                        seen_keys[k] = val_m.group(1).strip() if val_m else "?"

        # Assign colors to each segment
        n = len(items)
        for idx, item in enumerate(items):
            child = all_presets.get(item["id"], {})
            item["color"] = resolve_color(item["id"], all_presets, color)
            item["label"] = item["id"].replace("_", " ").title()
            item["note"]  = child.get("_description", "")

        progression = items

    elif isinstance(raw_rand, (list, dict)) and raw_rand:
        items = parse_random_selection(raw_rand)
        n = len(items)
        if n == 1:
            notes.append(f"presetRandomSelection has only one entry — always resolves to '{items[0]['id']}'.")
        for idx, item in enumerate(items):
            child = all_presets.get(item["id"], {})
            item["color"] = resolve_color(item["id"], all_presets, color)
            item["label"] = item["id"].replace("_", " ").title()
            item["note"]  = child.get("_description", "")
        progression = items
        is_random   = True

    entry = {
        "id":                     pid,
        "label":                  pid,
        "description":            description,
        "startFactor":            start_factor,
        "cutoffFactor":           cutoff_factor,
        "spawnWeight":            spawn_weight,
        "schedulingFactor":       sched_factor,
        "ignoreContinueScheduling": ignore_cont,
        "isOneTime":              is_one_time,
        "freqSandboxKey":         freq_key,
        "color":                  color,
        "weightDropOff":          weight_dropoff,
        "weightMinimum":          weight_min,
        "sfDropOff":              sf_dropoff,
        "sfMinimum":              sf_min,
        "weightSpan":             weight_span,
        "sfSpan":                 sf_span,
        "source":                 data.get("_source", ""),
        "notes":                  notes,
        "bugNotes":               bug_notes,
        "isSub":                  False,
        "progression":            progression,
        "progressionIsRandom":    is_random,
    }

    if isinstance(flight_hours, list) and len(flight_hours) >= 2:
        entry["flightHours"] = [int(flight_hours[0]), int(flight_hours[1])]

    return entry


def build_groups(all_presets):
    """
    Take all parsed presets, filter to forScheduling=true,
    group by source file, and build sub-variant rows.
    """
    schedulable = {
        pid: d for pid, d in all_presets.items()
        if d.get("forScheduling") is True
    }

    # Group by source file -- the only real grouping that exists
    source_order = []
    grouped = {}
    for pid, data in schedulable.items():
        src = data.get("_source", "unknown")
        if src not in source_order:
            source_order.append(src)
        grouped.setdefault(src, []).append(pid)

    groups = []
    # Compute hasMatch dynamically: True if the sandbox key == an actual preset ID
    all_preset_ids = set(all_presets.keys())
    for sv in SANDBOX_FREQ_VARS:
        sv["hasMatch"] = sv["key"] in all_preset_ids

    issues = []

    for i, src in enumerate(source_order):
        pids  = grouped[src]
        color = SOURCE_COLORS[i % len(SOURCE_COLORS)]
        label = src.replace(".lua", "")
        meta  = {"label": label, "color": color}

        # Sort: parent presets first (no isSub), then subs
        # Heuristic: presets that appear in other presets' progressions/random are sub-presets
        all_parent_children = set()
        for pid in pids:
            d = all_presets[pid]
            rp = d.get("presetProgression")
            rr = d.get("presetRandomSelection")
            if isinstance(rp, dict):
                all_parent_children.update(rp.keys())
            items = parse_random_selection(rr) if isinstance(rr, (list, dict)) and rr else []
            all_parent_children.update(x["id"] for x in items)

        parents = [p for p in pids if p not in all_parent_children]
        subs    = [p for p in pids if p in all_parent_children]

        # Sort parents by start factor
        parents.sort(key=lambda p: float(all_presets[p].get("eventStartDayFactor", 0)))
        subs.sort(key=lambda p: float(all_presets[p].get("eventStartDayFactor", 0)))

        preset_rows = []
        for pid in parents + subs:
            entry = build_preset_entry(pid, all_presets[pid], all_presets, meta["color"])
            entry["isSub"] = pid in all_parent_children
            preset_rows.append(entry)

            # Collect issues
            for note in entry["bugNotes"]:
                issues.append({"type": "bug", "msg": f"{pid}: {note}"})
            for note in entry["notes"]:
                if "sandbox var does not match" in note:
                    issues.append({"type": "warn", "msg": f"{pid}: {note}"})

        groups.append({
            "id":      src,
            "label":   meta["label"],
            "color":   meta["color"],
            "presets": preset_rows,
        })

    return groups, issues


# ═══════════════════════════════════════════════════════════════════════
# HTML TEMPLATE
# ═══════════════════════════════════════════════════════════════════════

HTML_TEMPLATE = r"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>EHE Timeline Visualizer · B42</title>
<style>
@import url('https://fonts.googleapis.com/css2?family=Share+Tech+Mono&family=Barlow+Condensed:wght@300;400;500;600;700&family=Barlow:wght@300;400;500&display=swap');
:root {
  --bg:#0b0c10;--bg2:#12141a;--bg3:#1a1d25;--panel:#161820;--border:#2a2d3a;
  --border2:#3a3e50;--text:#cdd2e0;--text-dim:#6a7090;--text-muted:#45485a;
  --accent:#4fa3e0;--accent2:#3e8ac4;--warn:#e0a030;--danger:#e04040;
  --mono:'Share Tech Mono',monospace;--sans:'Barlow Condensed',sans-serif;
  --body:'Barlow',sans-serif;--row-h:30px;--label-w:230px;
}
*,*::before,*::after{box-sizing:border-box;margin:0;padding:0;}
body{background:var(--bg);color:var(--text);font-family:var(--body);font-size:13px;
  display:flex;flex-direction:column;height:100vh;overflow:hidden;}
header{background:var(--panel);border-bottom:1px solid var(--border);padding:10px 18px;
  display:flex;align-items:center;gap:14px;flex-shrink:0;}
header h1{font-family:var(--sans);font-weight:700;font-size:20px;letter-spacing:.04em;
  text-transform:uppercase;color:var(--accent);white-space:nowrap;}
.badge{font-family:var(--mono);font-size:10px;background:var(--bg3);border:1px solid var(--border2);
  color:var(--text-dim);padding:2px 7px;border-radius:3px;letter-spacing:.05em;white-space:nowrap;}
.badge.warn{border-color:var(--warn);color:var(--warn);}
header .spacer{flex:1;}
.app-body{display:flex;flex:1;overflow:hidden;}
#sidebar{width:264px;min-width:264px;background:var(--panel);border-right:1px solid var(--border);
  overflow-y:auto;display:flex;flex-direction:column;}
.cs{border-bottom:1px solid var(--border);padding:12px 14px 12px 14px;padding-right:16px;}
.cs-title{font-family:var(--sans);font-size:11px;font-weight:600;letter-spacing:.1em;
  text-transform:uppercase;color:var(--text-dim);margin-bottom:9px;}
.cr{display:flex;align-items:center;gap:8px;margin-bottom:7px;}
.cr:last-child{margin-bottom:0;}
.cl{font-size:12px;color:var(--text);min-width:115px;flex-shrink:0;}
input[type=number]{background:var(--bg3);border:1px solid var(--border2);color:var(--text);
  font-family:var(--mono);font-size:11px;padding:3px 6px;border-radius:3px;width:62px;
  text-align:right;outline:none;-moz-appearance:textfield;}
input[type=number]::-webkit-outer-spin-button,
input[type=number]::-webkit-inner-spin-button{-webkit-appearance:none;margin:0;}
input[type=number]:focus{border-color:var(--accent);}
input[type=range]{-webkit-appearance:none;flex:1;height:4px;background:var(--border2);
  border-radius:2px;outline:none;cursor:pointer;}
input[type=range]::-webkit-slider-thumb{-webkit-appearance:none;width:13px;height:13px;
  border-radius:50%;background:var(--accent);cursor:pointer;border:2px solid var(--bg);}
select{background:var(--bg3);border:1px solid var(--border2);color:var(--text);
  font-family:var(--body);font-size:11px;padding:3px 6px;border-radius:3px;cursor:pointer;flex:1;}
.tr{display:flex;align-items:center;gap:8px;margin-bottom:6px;}
.tr label{font-size:12px;cursor:pointer;user-select:none;}
input[type=checkbox]{accent-color:var(--accent);width:13px;height:13px;cursor:pointer;}
.frow{display:flex;align-items:center;gap:6px;margin-bottom:5px;}
.frow:last-child{margin-bottom:0;}
.fdot{width:8px;height:8px;border-radius:50%;flex-shrink:0;}
.flbl{font-size:11px;flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}
.fwarn{font-size:9px;color:var(--warn);font-family:var(--mono);flex-shrink:0;}
.li{display:flex;align-items:center;gap:7px;margin-bottom:5px;font-size:11px;color:var(--text-dim);}
.ls{width:20px;height:8px;border-radius:2px;flex-shrink:0;}
#main{flex:1;overflow:auto;display:flex;flex-direction:column;}
.tl-top{position:sticky;top:0;z-index:50;background:var(--bg);border-bottom:1px solid var(--border);
  display:flex;align-items:stretch;}
.tl-lh{width:var(--label-w);min-width:var(--label-w);flex-shrink:0;background:var(--bg2);
  border-right:1px solid var(--border);display:flex;align-items:center;padding:0 10px;height:36px;}
.tl-lh span{font-family:var(--sans);font-size:10px;letter-spacing:.08em;text-transform:uppercase;color:var(--text-muted);}
.tl-aw{flex:1;position:relative;height:36px;overflow:hidden;}
#axis-canvas{position:absolute;top:0;left:0;width:100%;height:100%;}
.tl-body{display:flex;flex-direction:column;flex:1;}
.preset-row{display:flex;align-items:stretch;border-bottom:1px solid var(--border);min-height:var(--row-h);}
.preset-row:hover{background:rgba(255,255,255,.015);}
.rl{width:var(--label-w);min-width:var(--label-w);border-right:1px solid var(--border);
  padding:0 8px;display:flex;align-items:center;gap:5px;background:var(--bg2);cursor:default;flex-shrink:0;}
.rid{font-family:var(--mono);font-size:10px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:var(--text);}
.rbadge{font-size:8px;font-family:var(--sans);letter-spacing:.05em;padding:1px 4px;border-radius:2px;
  background:var(--bg3);border:1px solid var(--border2);color:var(--text-muted);white-space:nowrap;flex-shrink:0;}
.rbadge.rw{border-color:var(--warn);color:var(--warn);}
.rbadge.rs{border-color:var(--accent);color:var(--accent);}
.rt{flex:1;position:relative;min-height:var(--row-h);}
.eb{position:absolute;top:5px;height:calc(var(--row-h) - 10px);border-radius:3px;cursor:pointer;
  transition:filter .12s;overflow:hidden;display:flex;}
.eb:hover{filter:brightness(1.3);z-index:10;}
.eb.off{opacity:.1;pointer-events:none;}
.ps{height:100%;border-right:none;flex-shrink:0;cursor:pointer;position:absolute;top:0;}
.ps::after{content:'';position:absolute;right:0;top:0;bottom:0;width:2px;background:repeating-linear-gradient(to bottom,var(--bg) 0px,var(--bg) 2px,transparent 2px,transparent 4px);pointer-events:none;}
.ps:last-child{border-right:none;}
.ps:hover{filter:brightness(1.15);}
#tooltip{display:none;position:fixed;background:var(--bg2);border:1px solid var(--border2);
  border-left:3px solid var(--accent);padding:10px 13px;border-radius:4px;max-width:320px;min-width:220px;
  pointer-events:none;z-index:9999;box-shadow:0 8px 24px rgba(0,0,0,.6);font-size:12px;line-height:1.5;}
.tt-id{font-family:var(--mono);font-size:11px;color:var(--accent);margin-bottom:5px;}
.tt-r{display:flex;gap:8px;margin-bottom:3px;}
.tt-k{color:var(--text-dim);min-width:90px;flex-shrink:0;font-size:11px;}
.tt-v{color:var(--text);font-family:var(--mono);font-size:11px;}
.tt-hr{border:none;border-top:1px solid var(--border);margin:5px 0;}
.tt-w{color:var(--warn);font-size:10px;margin-top:3px;}
.tt-n{color:var(--text-dim);font-size:10px;margin-top:3px;font-style:italic;}
#issues{border-top:1px solid var(--border);background:var(--panel);padding:5px 14px;
  display:flex;align-items:center;gap:12px;font-size:11px;flex-shrink:0;flex-wrap:wrap;min-height:28px;}
.it{display:flex;align-items:center;gap:5px;}
::-webkit-scrollbar{width:6px;height:6px;}
::-webkit-scrollbar-track{background:var(--bg);}
::-webkit-scrollbar-thumb{background:var(--border2);border-radius:3px;}
::-webkit-scrollbar-thumb:hover{background:var(--accent2);}
.src-tag{font-size:9px;font-family:var(--mono);color:var(--text-muted);flex-shrink:0;}
.sim-count{
  font-family:var(--mono);font-size:10px;font-weight:700;
  margin-left:auto;padding:1px 5px;border-radius:3px;
  background:rgba(0,0,0,.35);white-space:nowrap;letter-spacing:.03em;flex-shrink:0;
}
/* Random-selection segments: dashed outline instead of solid fill */
/* random-selection: vertical strips scaled to fit normal bar height */
.eb.rand-container{
  display:flex;
  flex-direction:column;
  overflow:hidden;
  padding:0;
}
.ps.rand{
  position:relative !important;
  top:auto !important; left:auto !important;
  width:100% !important;
  /* flex-grow set inline per-variant to reflect selection weight */
  flex-grow:1;
  flex-shrink:0;
  min-height:0;
  border-right:none;
  border-bottom:1px solid rgba(0,0,0,.2);
}
.ps.rand:last-child{border-bottom:none;}


.sim-note{font-size:10px;color:var(--text-muted);margin-top:6px;line-height:1.5;}
.tab-bar{display:flex;gap:0;border-bottom:1px solid var(--border);background:var(--panel);flex-shrink:0;}
.tab-btn{background:none;border:none;color:var(--text-dim);font-family:var(--sans);font-size:12px;
  font-weight:600;letter-spacing:.07em;text-transform:uppercase;padding:8px 18px;cursor:pointer;
  border-bottom:2px solid transparent;margin-bottom:-1px;transition:color .15s,border-color .15s;}
.tab-btn:hover{color:var(--text);}
.tab-btn.active{color:var(--accent);border-bottom-color:var(--accent);}
.tab-panel{display:none;flex:1;overflow:auto;flex-direction:column;}
.tab-panel.active{display:flex;}
#panel-heatmap{flex-direction:column;overflow:auto;}
.hm-wrap{display:flex;flex:1;overflow:auto;}
.hm-labels{width:var(--label-w);min-width:var(--label-w);flex-shrink:0;background:var(--bg2);
  border-right:1px solid var(--border);overflow:hidden;}
.hm-label-row{height:14px;display:flex;align-items:center;padding:0 8px;gap:5px;}
.hm-label-row span{font-family:var(--mono);font-size:9px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:var(--text-dim);}
.hm-canvas-wrap{flex:1;overflow:auto;position:relative;}
#hm-axis-canvas{display:block;height:26px;width:100%;background:var(--bg);}
#hm-canvas{display:block;}
#panel-weather{flex-direction:column;padding:16px 20px;gap:16px;overflow:auto;}
.wx-title{font-family:var(--sans);font-size:11px;font-weight:600;letter-spacing:.09em;
  text-transform:uppercase;color:var(--text-muted);margin-bottom:6px;}
.wx-canvas-wrap{position:relative;width:100%;background:var(--bg2);border:1px solid var(--border);
  border-radius:4px;overflow:hidden;}
#wx-canvas{display:block;width:100%;}
.wx-legend{display:flex;gap:18px;flex-wrap:wrap;margin-top:6px;}
.wx-li{display:flex;align-items:center;gap:6px;font-size:11px;color:var(--text-dim);}
.wx-dot{width:10px;height:10px;border-radius:2px;flex-shrink:0;}
.wx-stats{display:flex;gap:24px;flex-wrap:wrap;margin-top:4px;}
.wx-stat{font-family:var(--mono);font-size:11px;color:var(--text-dim);}
.wx-stat span{color:var(--text);}
.wx-note{font-size:10px;color:var(--text-muted);margin-top:4px;}
</style>
</head>
<body>
<header>
  <h1>EHE Timeline Visualizer</h1>
  <span class="badge">B42.16+</span>
  <span class="badge" id="hdr-dur">SchedulerDuration: 90d</span>
  <span class="badge warn" id="hdr-issues" style="display:none"></span>
  <div class="spacer"></div>
  <span style="font-size:11px;color:var(--text-muted);font-family:var(--mono);" id="hdr-total"></span>
</header>
<div class="app-body">
<div id="sidebar">
  <div class="cs">
    <div class="cs-title">Sandbox Settings</div>
    <div class="cr"><span class="cl">Scheduler Duration</span>
      <input type="number" id="c-dur" min="10" max="999" value="90" step="1"><span style="font-size:11px;color:var(--text-dim);margin-left:4px;">d</span></div>
    <div class="cr"><span class="cl">Start Day Offset</span>
      <input type="number" id="c-sd" min="0" max="999" value="0" step="1"><span style="font-size:11px;color:var(--text-dim);margin-left:4px;">d</span></div>
    <div class="tr" style="margin-top:6px;">
      <input type="checkbox" id="c-cont" checked>
      <label for="c-cont">Continue Scheduling (post-cutoff)</label></div>
    <div class="tr">
      <input type="checkbox" id="c-air" checked>
      <label for="c-air">Air Raid Siren Event enabled</label></div>
  </div>
  <div class="cs">
    <div class="cs-title">Event Frequency</div>
    <div style="font-size:10px;color:var(--text-muted);margin-bottom:8px;">
      Sandbox key → preset ID mapping. <span style="color:var(--warn);">⚠ = key mismatch.</span>
    </div>
    <div id="freq-ctrls"></div>
  </div>
  <div class="cs">
    <div class="cs-title">Simulation</div>
    <div class="cr"><span class="cl">Runs (avg of)</span>
      <input type="number" id="c-runs" min="10" max="2000" value="100" step="10"></div>
    <div class="sim-note">
      Mirrors the Lua scheduler: 24 ticks/day (once per in-game hour),
      global weight=10, insane=10× events. Count = avg fired per playthrough.
    </div>
  </div>
  <div class="cs">
    <div class="cs-title">Legend</div>
    <div id="legend"></div>
    <div style="margin-top:8px;font-size:10px;color:var(--text-muted);line-height:1.7;">
      <div>Bar = eligible spawn window</div>
      <div>Segments = active progression stage</div>
      <div>Badge = avg events / playthrough</div>
      <div style="color:var(--accent);">│ Blue line = SchedulerDuration end</div>
    </div>
  </div>
</div>
<div id="main">
  <div class="tab-bar">
    <button class="tab-btn active" data-tab="timeline" onclick="switchTab('timeline')">Timeline</button>
    <button class="tab-btn" data-tab="heatmap" onclick="switchTab('heatmap')">Heatmap</button>
    <button class="tab-btn" data-tab="weather" onclick="switchTab('weather')">Weather</button>
  </div>
  <div id="panel-timeline" class="tab-panel active">
    <div class="tl-top">
      <div class="tl-lh"><span>Preset ID</span></div>
      <div class="tl-aw"><canvas id="axis-canvas"></canvas></div>
    </div>
    <div class="tl-body" id="tl-body"></div>
  </div>
  <div id="panel-heatmap" class="tab-panel">
    <div class="hm-canvas-wrap">
      <canvas id="hm-axis-canvas"></canvas>
      <div class="hm-wrap">
        <div class="hm-labels" id="hm-labels"></div>
        <canvas id="hm-canvas"></canvas>
      </div>
    </div>
  </div>
  <div id="panel-weather" class="tab-panel">
    <div>
      <div class="wx-title">Average Weather Phenomena · per day across simulation runs</div>
      <div class="wx-canvas-wrap"><canvas id="wx-canvas" height="180"></canvas></div>
      <div class="wx-legend">
        <div class="wx-li"><div class="wx-dot" style="background:#4a90d4;opacity:.8;"></div>Precipitation</div>
        <div class="wx-li"><div class="wx-dot" style="background:#7a8090;opacity:.8;"></div>Wind (norm.)</div>
        <div class="wx-li"><div class="wx-dot" style="background:#c8a000;opacity:.9;"></div>Fog</div>
        <div class="wx-li"><div class="wx-dot" style="background:#e05020;opacity:.9;"></div>Thunder prob.</div>
      </div>
      <div class="wx-stats" id="wx-stats"></div>
      <div class="wx-note" id="wx-note"></div>
    </div>
  </div>
</div>
</div>
<div id="issues"></div>
<div id="tooltip"></div>

<script>
// ── GENERATED DATA ────────────────────────────────────────────────────
/*PRESETS_DATA*/

// ── FREQ ENUM ─────────────────────────────────────────────────────────
/*FREQ_ENUM*/

// ── STATE ─────────────────────────────────────────────────────────────
const S = {
  dur:90, startDay:0,
  cont:true, airRaid:true,
  freq:{}, density:true, prog:true, contBar:false,
  showSim:true, simRuns:100,
};
// Initial counts from Lua simulation embedded at HTML build time.
let _simCache = EHE_DATA.initialSimCounts || {};
EHE_DATA.sandboxFreqVars.forEach(v=>{ S.freq[v.key]=3; });

// ── MATH ──────────────────────────────────────────────────────────────
function computeDays(sf,cf,dur,sd0){
  let sd=Math.floor(sf*dur+.5); sd=Math.max(sd,sd0);
  let cod=Math.floor(cf*(sd+dur)+.5);
  return {sd,cod};
}
function freqCalc(key,def=2){
  if(!key)return def;
  const v=S.freq[key]??3;
  if(v===1)return 0;
  const fc=v-1; return fc===5?50:fc;
}
function taperValue(base,dropOff,min,span,day,sd,cod){
  if(dropOff==null)return base;
  const len=(span!=null)?span:(cod-sd);
  const progress=(len>0)?Math.max(0,Math.min(1,(day-sd)/len)):0;
  return Math.max(base-base*dropOff*progress, min??1);
}
function taperedSF(preset,day,sd,cod){
  return taperValue(preset.schedulingFactor??1,preset.sfDropOff,preset.sfMinimum,preset.sfSpan,day,sd,cod);
}
function taperedWeight(preset,day,sd,cod){
  return taperValue(preset.spawnWeight??10,preset.weightDropOff,preset.weightMinimum,preset.weightSpan,day,sd,cod);
}
function isTapering(preset,day,sd){
  return (preset.sfSpan!=null && day-sd<preset.sfSpan) || (preset.weightSpan!=null && day-sd<preset.weightSpan);
}
function relProb(preset,day){
  const {sd,cod}=computeDays(preset.startFactor,preset.cutoffFactor,S.dur,S.startDay);
  if(day<sd||day>cod)return 0;
  const freq=freqCalc(preset.freqSandboxKey,2);
  if(freq===0)return 0;
  const sf=taperedSF(preset,day,sd,cod);
  const w=taperedWeight(preset,day,sd,cod)*freq;
  const denom=(10-freq)*2500+1000*(day/S.dur);
  const num=Math.floor(freq*sf+.5);
  return w*num/Math.max(denom,1);
}
function maxProb(preset){
  const {sd,cod}=computeDays(preset.startFactor,preset.cutoffFactor,S.dur,S.startDay);
  if(sd>=cod)return .0001;
  let mx=0;
  for(let i=0;i<=20;i++){
    const d=sd+(cod-sd)*(i/20);
    mx=Math.max(mx,relProb(preset,d));
  }
  return mx||.0001;
}
const TIMELINE_PAD = 0.08; // 8% right padding so bars never touch the edge
function totalDays(){
  let mx=S.dur;
  for(const g of EHE_DATA.groups)for(const p of g.presets){
    const {cod}=computeDays(p.startFactor,p.cutoffFactor,S.dur,S.startDay);
    mx=Math.max(mx,cod);
  }
  return Math.ceil(mx*(1+TIMELINE_PAD));
}
function isActive(p){
  if(p.id==='air_raid'&&!S.airRaid)return false;
  return freqCalc(p.freqSandboxKey,2)>0;
}

// ── SIMULATION ────────────────────────────────────────────────────────
// Mirrors EHE_eventScheduler.lua: each day the scheduler builds a weighted
// pool of eligible preset IDs, then picks one at random to schedule.
// ZombRand(n) returns 0..n-1; the check is ZombRand(denom) <= numer.
function runSimulation(){
  const numRuns = S.simRuns;
  const counts  = {};

  // Build a lookup: presetId -> raw sandbox freq value (1-6)
  // Used to detect insane mode (rawFreq==6 → schedules 10 events per pick)
  const rawFreqOf = {};
  for(const group of EHE_DATA.groups)
    for(const p of group.presets)
      rawFreqOf[p.id] = p.freqSandboxKey ? (S.freq[p.freqSandboxKey] ?? 3) : 3;

  // Only top-level schedulable presets
  const schedulable = [];
  for(const group of EHE_DATA.groups)
    for(const preset of group.presets)
      if(!preset.isSub) schedulable.push(preset);

  // ── Key facts from EHE_eventScheduler.lua ─────────────────────────────
  // 1. eHeliEvent_OnHour fires on OnTick but only when the in-game hour
  //    changes → the scheduler runs ONCE PER IN-GAME HOUR = 24×/day.
  // 2. Weight uses eHelicopter.eventSpawnWeight (global default = 10),
  //    NOT the preset's own eventSpawnWeight field — that field is never
  //    read during pool-building.
  // 3. Insane (raw sandbox value == 6, fc = 50): denominator becomes
  //    (10-50)*2500 = -100000 (negative), which in practice means all
  //    slots always pass. Additionally, the selected preset is scheduled
  //    10 times instead of 1.
  const GLOBAL_WT = 10;  // eHelicopter.eventSpawnWeight

  for(let run=0; run<numRuns; run++){
    // 24 ticks per day (one per in-game hour)
    const totalTicks = Math.ceil(S.dur * 24);
    let scheduledToday = new Set();
    let currentDay = -1;
    for(let tick=0; tick<totalTicks; tick++){
      const day = Math.floor(tick / 24);
      if(day!==currentDay){ currentDay=day; scheduledToday=new Set(); }
      const options = [];

      for(const preset of schedulable){
        if(!isActive(preset)) continue;

        const {sd,cod}=computeDays(preset.startFactor,preset.cutoffFactor,S.dur,S.startDay);
        const dayInRange = day>=sd && day<=cod;
        const startValid = day>=sd;
        const notIgnore  = !preset.ignoreContinueScheduling;
        const contValid  = S.cont && notIgnore;

        const available = dayInRange || (startValid && contValid);
        if(!available) continue;

        if(scheduledToday.has(preset.id) && !isTapering(preset,day,sd)) continue;

        const freq = freqCalc(preset.freqSandboxKey, 2);
        if(freq===0) continue;

        const sf = taperedSF(preset,day,sd,cod);
        const wt = Math.floor(taperedWeight(preset,day,sd,cod) * freq + 0.5);

        if(freq >= 50){
          // Insane: negative denominator → all slots always pass
          for(let i=0; i<wt; i++) options.push(preset.id);
        } else {
          // denom grows over time, making events slightly less frequent later
          const denom = Math.max(1, (10-freq)*2500 + 1000*(day/Math.max(S.dur,1)));
          const numer = Math.floor(freq*sf + 0.5);
          for(let i=0; i<wt; i++){
            if(Math.floor(Math.random()*denom) <= numer) options.push(preset.id);
          }
        }
      }

      if(options.length>0){
        const picked = options[Math.floor(Math.random()*options.length)];
        scheduledToday.add(picked);
        // Insane mode schedules 10 events per selection instead of 1
        const isInsane = rawFreqOf[picked] === 6;
        const n = isInsane ? 10 : 1;

        // Resolve which progression stage is active on this day.
        // progressionSelectPreset is deterministic: highest pCutOff <= DaysOverCutOff.
        // _simCache keys are "presetId" for non-progression or "presetId::segId" for stages.
        const pickedPreset = EHE_DATA.groups.flatMap(g=>g.presets).find(p=>p.id===picked);
        if(pickedPreset && pickedPreset.progression && !pickedPreset.progressionIsRandom){
          const {sd:psd, cod:pcod} = computeDays(
            pickedPreset.startFactor, pickedPreset.cutoffFactor, S.dur, S.startDay);
          const daysOverCutOff = pcod > 0 ? day / pcod : 0;
          let activeSegId = null;
          let bestFactor = -1;
          for(const seg of pickedPreset.progression){
            if(seg.factor <= daysOverCutOff && seg.factor > bestFactor){
              bestFactor = seg.factor;
              activeSegId = seg.id;
            }
          }
          const key = activeSegId ? picked+'::'+activeSegId : picked;
          counts[key] = (counts[key]||0) + n;
        } else {
          counts[picked] = (counts[picked]||0) + n;
        }
      }
    }
  }

  const avg = {};
  for(const [id,total] of Object.entries(counts)) avg[id] = total/numRuns;
  _simCache = avg;
  return avg;
}

function simCountColor(n){
  // colour-coded by expected events per playthrough
  if(n<=0)   return '#555';
  if(n<1)    return '#705030';
  if(n<5)    return '#a08020';
  if(n<15)   return '#70b030';
  if(n<40)   return '#40c060';
  return '#20d080';
}

// ── TOOLTIP ───────────────────────────────────────────────────────────
const TT=document.getElementById('tooltip');
function showTT(html,x,y,color){
  TT.innerHTML=html; TT.style.display='block';
  TT.style.borderLeftColor=color||'var(--accent)';
  let tx=x+16,ty=y-10;
  const r=TT.getBoundingClientRect();
  if(tx+r.width>window.innerWidth-10)tx=x-r.width-10;
  if(ty+r.height>window.innerHeight-10)ty=window.innerHeight-r.height-10;
  TT.style.left=tx+'px'; TT.style.top=ty+'px';
}
function hideTT(){TT.style.display='none';}

function ttHtml(preset,groupColor,seg){
  const {sd,cod}=computeDays(preset.startFactor,preset.cutoffFactor,S.dur,S.startDay);
  const simCount = _simCache[preset.id];
  const freq=freqCalc(preset.freqSandboxKey,2);
  const freqLbl=FREQ_ENUM.find(f=>f.fc===freq)?.label??`calc:${freq}`;
  let h=`<div class="tt-id">${seg?'↳ '+seg.id:preset.id}</div>`;
  // For a progression segment, look up the per-segment key; otherwise use parent total
  const displayCount = seg
    ? (_simCache[preset.id+'::'+seg.id] ?? null)
    : simCount;
  if(displayCount!=null)h+=`<div class="tt-r"><span class="tt-k">Avg events</span><span class="tt-v" style="color:${simCountColor(displayCount)};">${displayCount.toFixed(1)} per playthrough · ${S.simRuns} runs</span></div>`;

  // Per-variant breakdown when hovering the parent bar (not a specific segment)
  if(!seg && preset.progression && preset.progression.length>0){
    const isRand = preset.progressionIsRandom;
    const typeLabel = isRand ? 'random selection' : 'progression';
    h+=`<div class="tt-r" style="margin-top:4px;"><span class="tt-k" style="color:var(--text-muted);">${typeLabel}</span><span class="tt-v" style="color:var(--text-muted);">${preset.progression.length} variant${preset.progression.length!==1?'s':''}</span></div>`;
    if(isRand){
      // Each firing picks exactly one variant. Distribute parent total by selection weight.
      const totalWeight = preset.progression.reduce((s,v)=>s+(v.weight??1),0);
      const parentTotal = _simCache[preset.id] ?? null;
      for(const s of preset.progression){
        const share = totalWeight>0 ? (s.weight??1)/totalWeight : 1/preset.progression.length;
        const c = parentTotal!=null ? parentTotal*share : null;
        const bar2 = c!=null && c>=0.05
          ? `<span style="color:${simCountColor(c)};font-family:var(--mono);">${c.toFixed(2)}</span>`
          : `<span style="color:var(--text-muted)">—</span>`;
        const dot2 = `<span style="display:inline-block;width:6px;height:6px;border-radius:50%;background:${s.color||'#888'};margin-right:5px;flex-shrink:0;"></span>`;
        const wTag = (s.weight??1)!==1 ? ` <span style="color:var(--text-muted);font-size:9px;">(w:${s.weight??1})</span>` : '';
        h+=`<div class="tt-r" style="padding-left:8px;">${dot2}<span class="tt-k">${s.id}</span>${wTag}<span class="tt-v">${bar2}</span></div>`;
      }
    } else {
      for(const s of preset.progression){
        const key = preset.id+'::'+s.id;
        const c = _simCache[key];
        const bar2 = c!=null && c>=0.05
          ? `<span style="color:${simCountColor(c)};font-family:var(--mono);">${c.toFixed(1)}</span>`
          : `<span style="color:var(--text-muted)">—</span>`;
        const dot2 = `<span style="display:inline-block;width:6px;height:6px;border-radius:50%;background:${s.color||'#888'};margin-right:5px;flex-shrink:0;"></span>`;
        h+=`<div class="tt-r" style="padding-left:8px;">${dot2}<span class="tt-k">${s.id}</span><span class="tt-v">${bar2}</span></div>`;
      }
    }
  }
  if(preset.description)h+=`<div style="color:var(--text-dim);font-size:11px;margin-bottom:5px;">${preset.description}</div>`;
  if(seg){
    const segDay=(seg.factor*cod).toFixed(1);
    h+=`<div class="tt-r"><span class="tt-k">Stage</span><span class="tt-v">${seg.label}</span></div>`;
    h+=`<div class="tt-r"><span class="tt-k">Active from</span><span class="tt-v">day ${segDay} (${(seg.factor*100).toFixed(2)}%)</span></div>`;
    if(seg.note)h+=`<div class="tt-n">ℹ ${seg.note}</div>`;
    h+='<hr class="tt-hr">';
  }
  h+=`<div class="tt-r"><span class="tt-k">Start Day</span><span class="tt-v">day ${sd} (×${preset.startFactor})</span></div>`;
  h+=`<div class="tt-r"><span class="tt-k">Cutoff Day</span><span class="tt-v">day ${cod} (×${preset.cutoffFactor})</span></div>`;
  h+=`<div class="tt-r"><span class="tt-k">Window</span><span class="tt-v">${cod-sd}d</span></div>`;
  h+=`<div class="tt-r"><span class="tt-k">SpawnWeight</span><span class="tt-v">${preset.spawnWeight}×freq</span></div>`;
  h+=`<div class="tt-r"><span class="tt-k">SchedFactor</span><span class="tt-v">${preset.schedulingFactor}</span></div>`;
  const sv=EHE_DATA.sandboxFreqVars.find(v=>v.key===preset.freqSandboxKey);
  if(preset.freqSandboxKey){
    const ok=sv&&sv.hasMatch?'✓':'⚠';
    h+=`<div class="tt-r"><span class="tt-k">Freq var</span><span class="tt-v">Frequency_${preset.freqSandboxKey} ${ok} (${freqLbl})</span></div>`;
  } else {
    h+=`<div class="tt-r"><span class="tt-k">Freq var</span><span class="tt-v" style="color:var(--text-muted)">none — default freq</span></div>`;
  }
  const fh=preset.flightHours;
  function fmtHour(h){ const w=h>24?h-24:h; return (w<10?'0':'')+w+':00'+(h>24?' (+1d)':''); }
  h+=`<div class="tt-r"><span class="tt-k">Flight hrs</span><span class="tt-v">${fh?fmtHour(fh[0])+' – '+fmtHour(fh[1]):'05:00 – 22:00 (default)'}</span></div>`;
  if(preset.source)h+=`<div class="tt-r"><span class="tt-k">Source</span><span class="tt-v">${preset.source}</span></div>`;
  if(preset.ignoreContinueScheduling)h+=`<div class="tt-w">⚠ ignoreContinueScheduling — will NOT continue past cutoff.</div>`;
  if(preset.isOneTime)h+=`<div class="tt-w">⚠ One-time event (schedulingFactor=${preset.schedulingFactor})</div>`;
  if(preset.progressionIsRandom&&preset.progression)h+=`<div class="tt-n">ℹ Random selection from ${preset.progression.length} variants.</div>`;
  for(const n of (preset.bugNotes||[]))h+=`<div class="tt-w">🐛 ${n}</div>`;
  for(const n of (preset.notes||[]))h+=`<div class="tt-n">📎 ${n}</div>`;
  return h;
}

// ── RENDER ────────────────────────────────────────────────────────────
function drawAxis(td){
  const cv=document.getElementById('axis-canvas');
  const p=cv.parentElement;
  cv.width=p.offsetWidth; cv.height=p.offsetHeight;
  const ctx=cv.getContext('2d');
  const W=cv.width,H=cv.height;
  ctx.clearRect(0,0,W,H);
  const ppd=W/td;
  let iv=1;
  for(const c of [1,2,5,10,15,20,25,30,50,60,90,100,180,365]){
    if(c*ppd>=45){iv=c;break;}
  }
  // scheduler end line
  const sx=(S.dur/td)*W;
  ctx.fillStyle='rgba(79,163,224,.45)';
  ctx.fillRect(sx-1,0,2,H);
  ctx.font='10px "Share Tech Mono"';
  ctx.fillStyle='rgba(79,163,224,.8)';
  ctx.textAlign='right';
  ctx.fillText(`d${S.dur}`,sx-3,12);
  ctx.textAlign='center';
  for(let d=0;d<=td;d+=iv){
    const x=(d/td)*W;
    const major=(d%(iv*5)===0);
    ctx.fillStyle=major?'#5a6080':'#3a3e55';
    ctx.fillRect(x,H-(major?10:5),1,major?10:5);
    if(major||ppd*iv>30){
      ctx.fillStyle='#6a7090';
      ctx.fillText(`d${d}`,x,H-12);
    }
  }
}

function bgStyle(td){
  const main=document.getElementById('main');
  const lw=parseInt(getComputedStyle(document.documentElement).getPropertyValue('--label-w'))||230;
  const pw=Math.max(main.offsetWidth-lw-2,100);
  const ppd=pw/td;
  const ip=Math.max(ppd*10,15);
  return `repeating-linear-gradient(90deg,transparent 0px,transparent ${ip-1}px,rgba(255,255,255,.025) ${ip-1}px,rgba(255,255,255,.025) ${ip}px)`;
}

function schedLine(td){
  const d=document.createElement('div');
  d.style.cssText=`position:absolute;top:0;left:${S.dur/td*100}%;width:2px;height:100%;background:rgba(79,163,224,.2);pointer-events:none;`;
  return d;
}

function buildBar(preset,group,td,track){
  const {sd,cod}=computeDays(preset.startFactor,preset.cutoffFactor,S.dur,S.startDay);
  const active=isActive(preset);
  if(cod<=sd)return;
  const lp=(sd/td)*100, wp=((cod-sd)/td)*100;
  const bar=document.createElement('div');
  // Use the preset's own markerColor for the bar; fall back to source-file colour
  const barColor = preset.color || group.color;
  bar.className='eb'+(active?'':' off');
  bar.style.left=lp+'%';
  bar.style.width=Math.max(wp,.1)+'%';
  bar.style.background=barColor+'55';
  bar.style.border=`1px solid ${barColor}88`;

  if(S.prog&&preset.progression&&!preset.progressionIsRandom){
    const segs=preset.progression;
    segs.forEach((seg,i)=>{
      const nextF=i<segs.length-1?segs[i+1].factor:1;
      const segSD=seg.factor*cod, segED=nextF*cod;
      const dur2=cod-sd;
      const sl=dur2>0?((segSD-sd)/dur2)*100:0;
      const sw=dur2>0?((segED-segSD)/dur2)*100:.2;
      const el=document.createElement('div');
      el.className='ps';
      el.style.cssText=`left:${sl}%;width:${Math.max(sw,.15)}%;background:${seg.color};`;
      el.addEventListener('mousemove',e=>{e.stopPropagation();showTT(ttHtml(preset,group.color,seg),e.clientX,e.clientY,seg.color);});
      el.addEventListener('mouseleave',hideTT);
      bar.appendChild(el);
    });
  } else if(S.prog&&preset.progression&&preset.progressionIsRandom){
    const segs=preset.progression;
    // Vertical stacking — strip height proportional to selection weight
    bar.classList.add('rand-container');
    segs.forEach((seg,i)=>{
      const el=document.createElement('div');
      el.className='ps rand';
      el.style.background=seg.color+'bb';
      el.style.flexGrow=String(seg.weight??1);
      el.addEventListener('mousemove',e=>{e.stopPropagation();showTT(ttHtml(preset,group.color,seg),e.clientX,e.clientY,seg.color);});
      el.addEventListener('mouseleave',hideTT);
      bar.appendChild(el);
    });
  } else {
    bar.style.background=barColor+'aa';
  }

  // density canvas
  if(S.density&&active){
    const cv=document.createElement('canvas');
    cv.width=200;cv.height=1;
    const ctx=cv.getContext('2d');
    const mx=maxProb(preset);
    for(let i=0;i<200;i++){
      const d=sd+(cod-sd)*(i/200);
      const norm=Math.min(relProb(preset,d)/mx,1);
      ctx.fillStyle=`rgba(255,255,255,${norm})`;
      ctx.fillRect(i,0,1,1);
    }
    cv.style.cssText='position:absolute;top:0;left:0;right:0;bottom:0;width:100%;height:100%;image-rendering:pixelated;opacity:.35;mix-blend-mode:overlay;pointer-events:none;';
    bar.appendChild(cv);
  }

  // continue zone
  if(S.contBar&&S.cont&&!preset.ignoreContinueScheduling&&active){
    const cz=document.createElement('div');
    const cStart=cod/td*100;
    const cW=(S.dur*0.4/td)*100;
    cz.style.cssText=`position:absolute;top:5px;height:calc(100% - 10px);left:${cStart}%;width:${cW}%;border-radius:0 3px 3px 0;border:1px dashed ${group.color};opacity:.18;pointer-events:none;`;
    track.appendChild(cz);
  }

  bar.addEventListener('mousemove',e=>{
    if(e.target===bar)showTT(ttHtml(preset,barColor,null),e.clientX,e.clientY,barColor);
  });
  bar.addEventListener('mouseleave',hideTT);

  // (count badge is now in the label column, not on the bar)

  track.appendChild(bar);
}

function render(){
  if(S.showSim) runSimulation();

  const td=totalDays();
  const bg=bgStyle(td);

  document.getElementById('hdr-dur').textContent=`SchedulerDuration: ${S.dur}d`;
  document.getElementById('hdr-total').textContent=`Timeline: ${td}d`;

  const body=document.getElementById('tl-body');
  body.innerHTML='';
  drawAxis(td);

  // Collect schedulable (non-sub) presets across all groups, sorted by start day
  const rows=[];
  for(const group of EHE_DATA.groups)
    for(const preset of group.presets)
      if(!preset.isSub) rows.push({preset,group});

  rows.sort((a,b)=>{
    const sdA=computeDays(a.preset.startFactor,a.preset.cutoffFactor,S.dur,S.startDay).sd;
    const sdB=computeDays(b.preset.startFactor,b.preset.cutoffFactor,S.dur,S.startDay).sd;
    return sdA-sdB;
  });

  for(const {preset,group} of rows){
    const row=document.createElement('div');
    row.className='preset-row';

    const rl=document.createElement('div');
    rl.className='rl';

    // Colour dot replacing group header
    const dot=document.createElement('span');
    dot.style.cssText=`display:inline-block;width:7px;height:7px;border-radius:50%;background:${preset.color||group.color};margin-right:7px;flex-shrink:0;`;
    rl.appendChild(dot);

    const rid=document.createElement('span');
    rid.className='rid'; rid.title=preset.id; rid.textContent=preset.id;
    rl.appendChild(rid);

    // Tooltip on the whole label area
    rl.style.cursor='help';
    rl.addEventListener('mousemove',e=>{
      const barColor=preset.color||group.color;
      showTT(ttHtml(preset,barColor,null),e.clientX,e.clientY,barColor);
    });
    rl.addEventListener('mouseleave',hideTT);

    // Total-count badge in the label — summed across progression stages
    if(S.showSim){
      let total = _simCache[preset.id] ?? 0;
      if(preset.progression && !preset.progressionIsRandom){
        for(const seg of preset.progression)
          total += _simCache[preset.id+'::'+seg.id] ?? 0;
      }
      if(total >= 0.05){
        const cb = document.createElement('span');
        cb.className = 'sim-count';
        cb.textContent = total.toFixed(1);
        cb.style.color = simCountColor(total);
        rl.appendChild(cb);
      }
    }

    if(preset.source&&preset.source!==EHE_DATA.groups[0]?.presets[0]?.source){
      const st=document.createElement('span');
      st.className='src-tag'; st.textContent=preset.source.replace('.lua','');
      rl.appendChild(st);
    }
    if(preset.isOneTime){
      const b=document.createElement('span');b.className='rbadge rs';b.textContent='1×';rl.appendChild(b);
    }
    if(preset.ignoreContinueScheduling){
      const b=document.createElement('span');b.className='rbadge rw';b.textContent='no-cont';rl.appendChild(b);
    }
    const sv=EHE_DATA.sandboxFreqVars.find(v=>v.key===preset.freqSandboxKey);
    if(sv&&!sv.hasMatch){
      const b=document.createElement('span');b.className='rbadge rw';b.textContent='⚠freq';rl.appendChild(b);
    }
    row.appendChild(rl);

    const rt=document.createElement('div');
    rt.className='rt';
    rt.style.background=bg;
    rt.appendChild(schedLine(td));
    buildBar(preset,group,td,rt);
    row.appendChild(rt);
    body.appendChild(row);
  }
  if(_activeTab==='heatmap') renderHeatmap();
  if(_activeTab==='weather') renderWeather();
}

// ── CONTROLS ──────────────────────────────────────────────────────────
function buildFreqCtrls(){
  const el=document.getElementById('freq-ctrls');
  el.innerHTML=EHE_DATA.sandboxFreqVars.map(sv=>{
    const allPresets=EHE_DATA.groups.flatMap(g=>g.presets);
    const dotColor=allPresets.find(p=>sv.affectsIDs.includes(p.id))?.color||'#808080';
    const warnTag=!sv.hasMatch?`<span class="fwarn">⚠ ID mismatch</span>`:'';
    const noPreset=sv.affectsIDs.length===0?`<span class="fwarn">⚠ no preset</span>`:'';
    return `<div class="frow">
      <div class="fdot" style="background:${dotColor}"></div>
      <span class="flbl" title="${sv.affectsIDs.join(', ')}">${sv.label}</span>
      ${warnTag}${noPreset}
      <select id="f-${sv.key}" data-key="${sv.key}">
        ${FREQ_ENUM.map(f=>`<option value="${f.val}"${f.val===3?' selected':''}>${f.label}</option>`).join('')}
      </select></div>`;
  }).join('');
  el.querySelectorAll('select').forEach(s=>{
    s.addEventListener('change',()=>{ S.freq[s.dataset.key]=parseInt(s.value); render(); });
  });
}

function buildLegend(){
  const el=document.getElementById('legend');
  // Dots match the per-row source indicators
  el.innerHTML=EHE_DATA.groups.map(g=>`
    <div class="li">
      <span style="display:inline-block;width:7px;height:7px;border-radius:50%;background:${g.color};margin-right:7px;flex-shrink:0;"></span>
      <span>${g.label}</span>
    </div>`).join('');
}

function buildIssues(){
  const el=document.getElementById('issues');
  const issues=EHE_DATA.issues;
  const warns=issues.filter(i=>i.type==='warn').length;
  const bugs=issues.filter(i=>i.type==='bug').length;
  const hdr=document.getElementById('hdr-issues');
  if(warns+bugs>0){
    hdr.style.display='';
    hdr.textContent=`${warns} ⚠  ${bugs} 🐛`;
  }
  el.innerHTML=`
    <span style="font-family:var(--sans);font-size:10px;letter-spacing:.08em;text-transform:uppercase;color:var(--text-muted);">QA Notes</span>
    ${issues.map(i=>`<span class="it" style="color:${i.type==='bug'?'var(--danger)':i.type==='warn'?'var(--warn)':'var(--text-dim)'};font-size:10px;font-family:var(--mono);">${i.msg}</span>`).join('')}
  `;
}

function wire(id,cb){const el=document.getElementById(id);if(el){el.addEventListener('input',cb);el.addEventListener('change',cb);}}
function wireChk(id,cb){const el=document.getElementById(id);if(el)el.addEventListener('change',cb);}

wire('c-dur',  e=>{ const v=parseInt(e.target.value); if(v>=10&&v<=999){S.dur=v;render();} });
wire('c-sd',   e=>{ const v=parseInt(e.target.value); if(v>=0&&v<=999){S.startDay=v;render();} });
wireChk('c-cont', e=>{ S.cont=e.target.checked; render(); });
wireChk('c-air',  e=>{ S.airRaid=e.target.checked; render(); });
wire('c-runs', e=>{ const v=parseInt(e.target.value); if(v>=10){S.simRuns=v;render();} });

let rt; window.addEventListener('resize',()=>{ clearTimeout(rt); rt=setTimeout(()=>{render();if(_activeTab==='heatmap')renderHeatmap();if(_activeTab==='weather')renderWeather();},120); });

// ── GENERATED WEATHER DATA ────────────────────────────────────────────
/*WEATHER_DATA*/

// ── TAB SWITCHING ─────────────────────────────────────────────────────
let _activeTab = 'timeline';
function switchTab(tab) {
  _activeTab = tab;
  document.querySelectorAll('.tab-btn').forEach(b => b.classList.toggle('active', b.dataset.tab === tab));
  document.querySelectorAll('.tab-panel').forEach(p => {
    const id = p.id.replace('panel-', '');
    p.classList.toggle('active', id === tab);
  });
  if (tab === 'heatmap') renderHeatmap();
  if (tab === 'weather') renderWeather();
}

// ── HEATMAP (SCALED DIAMONDS) ─────────────────────────────────────────
function renderHeatmap() {
  const axCv  = document.getElementById('hm-axis-canvas');
  const hmCv  = document.getElementById('hm-canvas');
  const labels = document.getElementById('hm-labels');
  if (!axCv || !hmCv || !labels) return;

  const rows = [];
  for (const group of EHE_DATA.groups)
    for (const preset of group.presets)
      if (!preset.isSub) rows.push({preset, group});

  rows.sort((a, b) => {
    const sdA = computeDays(a.preset.startFactor, a.preset.cutoffFactor, S.dur, S.startDay).sd;
    const sdB = computeDays(b.preset.startFactor, b.preset.cutoffFactor, S.dur, S.startDay).sd;
    return sdA - sdB;
  });

  const td       = totalDays();
  const CELL_H   = 14;
  const CELL_W   = 10;
  const lw       = parseInt(getComputedStyle(document.documentElement).getPropertyValue('--label-w')) || 230;
  const wrapW    = (hmCv.parentElement.offsetWidth || 800);
  const numCols  = Math.max(Math.floor(wrapW / CELL_W), 10);
  const canvasW  = numCols * CELL_W;
  const canvasH  = rows.length * CELL_H;

  axCv.width  = lw + canvasW;
  axCv.height = 26;
  hmCv.width  = canvasW;
  hmCv.height = canvasH;

  // Build label rows
  labels.innerHTML = '';
  labels.style.height = canvasH + 'px';
  for (const {preset, group} of rows) {
    const div = document.createElement('div');
    div.className = 'hm-label-row';
    div.style.height = CELL_H + 'px';
    const dot = document.createElement('span');
    dot.style.cssText = `display:inline-block;width:6px;height:6px;border-radius:50%;background:${preset.color||group.color};flex-shrink:0;`;
    const lbl = document.createElement('span');
    lbl.textContent = preset.id;
    div.appendChild(dot);
    div.appendChild(lbl);
    labels.appendChild(div);
  }

  // Draw axis
  const axCtx = axCv.getContext('2d');
  axCtx.clearRect(0, 0, axCv.width, axCv.height);
  axCtx.font = '9px "Share Tech Mono"';
  axCtx.fillStyle = '#5a6080';
  const dayStep = td / numCols;
  let prevLabel = -999;
  for (let ci = 0; ci < numCols; ci++) {
    const day = Math.round(ci * dayStep);
    const x   = lw + ci * CELL_W + CELL_W / 2;
    if (day % 10 === 0 && day - prevLabel > 8) {
      axCtx.fillStyle = '#5a6080';
      axCtx.fillRect(x - 0.5, 18, 1, 5);
      axCtx.fillStyle = '#6a7090';
      axCtx.textAlign = 'center';
      axCtx.fillText('d' + day, x, 14);
      prevLabel = day;
    }
  }
  // scheduler end line on axis
  const sx = lw + (S.dur / td) * canvasW;
  axCtx.fillStyle = 'rgba(79,163,224,.6)';
  axCtx.fillRect(sx - 1, 0, 2, 26);

  // Draw diamonds
  const ctx = hmCv.getContext('2d');
  ctx.clearRect(0, 0, canvasW, canvasH);

  // Scheduler-end line on heatmap
  ctx.fillStyle = 'rgba(79,163,224,.12)';
  ctx.fillRect(sx - lw - 1, 0, 2, canvasH);

  for (let ri = 0; ri < rows.length; ri++) {
    const {preset, group} = rows[ri];
    if (!isActive(preset)) continue;

    const color  = preset.color || group.color;
    const maxP   = maxProb(preset);
    const cy     = ri * CELL_H + CELL_H / 2;

    for (let ci = 0; ci < numCols; ci++) {
      const day  = ci * dayStep;
      const p    = relProb(preset, day);
      const norm = maxP > 0 ? p / maxP : 0;
      if (norm < 0.015) continue;

      const cx   = ci * CELL_W + CELL_W / 2;
      const half = Math.max(1, norm * CELL_H * 0.46);

      // Parse hex color for alpha compositing
      const alpha = Math.round(40 + norm * 215);
      ctx.fillStyle = color + alpha.toString(16).padStart(2, '0');
      ctx.beginPath();
      ctx.moveTo(cx,        cy - half);
      ctx.lineTo(cx + half, cy);
      ctx.lineTo(cx,        cy + half);
      ctx.lineTo(cx - half, cy);
      ctx.closePath();
      ctx.fill();
    }
  }
}

// ── WEATHER CHART ─────────────────────────────────────────────────────
function renderWeather() {
  const cv = document.getElementById('wx-canvas');
  if (!cv) return;
  if (!EHE_WEATHER || !EHE_WEATHER.length) {
    document.getElementById('wx-note').textContent =
      'No weather data — re-run generate.py without --skip-sim to embed weather averages.';
    return;
  }

  const parent = cv.parentElement;
  const W      = parent.offsetWidth || 800;
  const H      = 180;
  cv.width     = W;
  cv.height    = H;

  const maxDay = Math.min(S.dur, EHE_WEATHER.length - 1);
  const PAD    = { l: 36, r: 16, t: 12, b: 22 };
  const cw     = W - PAD.l - PAD.r;
  const ch     = H - PAD.t - PAD.b;

  const ctx = cv.getContext('2d');
  ctx.clearRect(0, 0, W, H);

  function dayX(d) { return PAD.l + (d / maxDay) * cw; }
  function valY(v) { return PAD.t + ch - v * ch; }

  // Grid
  ctx.strokeStyle = 'rgba(255,255,255,.04)';
  ctx.lineWidth   = 1;
  for (let v = 0; v <= 1; v += 0.25) {
    ctx.beginPath(); ctx.moveTo(PAD.l, valY(v)); ctx.lineTo(PAD.l + cw, valY(v)); ctx.stroke();
  }
  for (let d = 0; d <= maxDay; d += 10) {
    ctx.beginPath(); ctx.moveTo(dayX(d), PAD.t); ctx.lineTo(dayX(d), PAD.t + ch); ctx.stroke();
  }

  // Scheduler end line
  const sx = dayX(S.dur);
  ctx.strokeStyle = 'rgba(79,163,224,.4)';
  ctx.lineWidth   = 1.5;
  ctx.setLineDash([4, 3]);
  ctx.beginPath(); ctx.moveTo(sx, PAD.t); ctx.lineTo(sx, PAD.t + ch); ctx.stroke();
  ctx.setLineDash([]);

  // Y axis labels
  ctx.font      = '9px "Share Tech Mono"';
  ctx.fillStyle = '#5a6080';
  ctx.textAlign = 'right';
  ['0%', '25%', '50%', '75%', '100%'].forEach((lbl, i) => {
    ctx.fillText(lbl, PAD.l - 4, valY(i * 0.25) + 3);
  });

  // X axis labels
  ctx.textAlign = 'center';
  for (let d = 0; d <= maxDay; d += Math.ceil(maxDay / 9 / 5) * 5) {
    ctx.fillText('d' + d, dayX(d), H - 6);
  }

  function drawArea(key, color, alpha) {
    ctx.beginPath();
    ctx.moveTo(dayX(0), valY(0));
    for (let d = 0; d <= maxDay; d++) {
      const w = EHE_WEATHER[d];
      if (!w) continue;
      d === 0
        ? ctx.moveTo(dayX(d), valY(w[key] || 0))
        : ctx.lineTo(dayX(d), valY(w[key] || 0));
    }
    ctx.lineTo(dayX(maxDay), valY(0));
    ctx.closePath();
    ctx.fillStyle = color + Math.round(alpha).toString(16).padStart(2, '0');
    ctx.fill();
  }

  function drawLine(key, color, lw2) {
    ctx.beginPath();
    let first = true;
    for (let d = 0; d <= maxDay; d++) {
      const w = EHE_WEATHER[d];
      if (!w) continue;
      const v = w[key] || 0;
      if (first) { ctx.moveTo(dayX(d), valY(v)); first = false; }
      else ctx.lineTo(dayX(d), valY(v));
    }
    ctx.strokeStyle = color;
    ctx.lineWidth   = lw2;
    ctx.stroke();
  }

  drawArea('windNorm',      '#7a8090', 100);
  drawArea('precipitation', '#4a90d4', 140);
  drawLine('fog',           '#c8a000cc', 1.5);
  drawLine('thunderProb',   '#e05020bb', 1.5);

  // Summary stats
  let sumRain = 0, sumFog = 0, sumThunder = 0, sumWind = 0;
  for (let d = 0; d <= maxDay; d++) {
    const w = EHE_WEATHER[d] || {};
    sumRain    += (w.precipitation || 0) > 0.01 ? 1 : 0;
    sumFog     += (w.fog           || 0) > 0.05 ? 1 : 0;
    sumThunder += (w.thunderProb   || 0) > 0.05 ? 1 : 0;
    sumWind    += w.windNorm       || 0;
  }
  const n = maxDay + 1;
  document.getElementById('wx-stats').innerHTML =
    `<div class="wx-stat">Rain days: <span>${sumRain}</span>/${n}</div>` +
    `<div class="wx-stat">Fog days: <span>${sumFog}</span>/${n}</div>` +
    `<div class="wx-stat">Thunder days: <span>${sumThunder}</span>/${n}</div>` +
    `<div class="wx-stat">Avg wind: <span>${Math.round(sumWind/n*120)}kph</span></div>`;
  document.getElementById('wx-note').textContent =
    `Averaged over ${EHE_WEATHER._runs||'?'} simulation runs · scheduler duration: ${S.dur}d`;
}

buildFreqCtrls();
buildLegend();
buildIssues();
render();
</script>
</body>
</html>
"""


# ═══════════════════════════════════════════════════════════════════════
# MAIN
# ═══════════════════════════════════════════════════════════════════════

def main():
    parser = argparse.ArgumentParser(description="Generate EHE Timeline Visualizer HTML.")
    parser.add_argument(
        "--presets", nargs="*", metavar="FILE",
        help="Additional preset Lua files to include (relative to tools/ directory)."
    )
    parser.add_argument(
        "--runs", type=int, default=100, metavar="N",
        help="Number of simulation runs for initial counts (default: 100)."
    )
    parser.add_argument(
        "--out", default=str(OUTPUT_FILE), metavar="FILE",
        help="Output HTML path (default: tools/timeline.html)."
    )
    parser.add_argument(
        "--skip-sim", action="store_true",
        help="Skip the Lua simulation step (generates HTML with JS-only simulation)."
    )
    args = parser.parse_args()

    print("EHE Timeline Generator")
    print("=" * 40)

    refresh_defaults()

    if args.presets:
        paths = [(SCRIPT_DIR / p).resolve() for p in args.presets]
    else:
        paths = resolve_default_paths()

    if not paths:
        print("  [ERROR] No preset files found.")
        print("  Expected: Contents/mods/<mod>/<version>/media/lua/shared/EHE_presets.lua")
        sys.exit(1)

    all_presets = {}
    for abs_path in paths:
        print(f"Parsing: {abs_path}")
        parsed = parse_preset_file(abs_path)
        all_presets.update(parsed)
        try:
            _raw_source_texts[abs_path.name] = abs_path.read_text(encoding="utf-8", errors="replace")
        except Exception:
            pass

    print(f"\nTotal presets parsed: {len(all_presets)}")
    schedulable = [pid for pid, d in all_presets.items() if d.get("forScheduling") is True]
    print(f"Schedulable (forScheduling=true): {len(schedulable)}")

    global SANDBOX_FREQ_VARS
    SANDBOX_FREQ_VARS = load_sandbox_freq_vars()
    if not SANDBOX_FREQ_VARS:
        print("  [INFO] No sandbox-options.txt found — frequency controls will be empty.")
    build_freq_affects(all_presets)
    groups, issues = build_groups(all_presets)

    initial_sim_counts = {}
    if _LUA_SIM_AVAILABLE and not args.skip_sim:
        print(f"\nRunning Lua simulation for initial counts ({args.runs} runs)...")
        sb = load_sandbox_defaults()
        default_sandbox = {k: v for k, v in sb.items() if k.startswith("Frequency_")}
        default_sandbox["SchedulerDuration"] = sb.get("SchedulerDuration", 90)
        default_sandbox["StartDay"] = sb.get("StartDay", 0)
        default_sandbox["ContinueSchedulingEvents"] = sb.get("ContinueSchedulingEvents", 1)
        default_sandbox["AirRaidSirenEvent"] = sb.get("AirRaidSirenEvent", True)
        try:
            raw = _lua_simulate(list(paths), default_sandbox, num_runs=args.runs)
            initial_sim_counts = {k: round(v, 2) for k, v in raw.items()}
            total = sum(initial_sim_counts.values())
            print(f"  Done. Total avg events/playthrough: {total:.1f}")
        except Exception as e:
            print(f"  [WARN] Lua simulation failed: {e}")
    elif args.skip_sim:
        print("\n[INFO] --skip-sim set — skipping Lua simulation.")
    else:
        print("\n[INFO] simulate.py / lupa not available — HTML will use JS simulation only.")

    weather_data = []
    if _compute_avg_weather and not args.skip_sim:
        sb = load_sandbox_defaults()
        wx_dur = sb.get("SchedulerDuration", 90)
        print(f"\nComputing average weather ({args.runs} runs, {wx_dur}d)...")
        try:
            weather_data = _compute_avg_weather(wx_dur, num_runs=min(args.runs, 80))
            print(f"  Done. {len(weather_data)} days of weather data embedded.")
        except Exception as e:
            print(f"  [WARN] Weather computation failed: {e}")

    data = {
        "groups":           groups,
        "sandboxFreqVars":  SANDBOX_FREQ_VARS,
        "issues":           issues,
        "initialSimCounts": initial_sim_counts,
    }

    data_js = "const EHE_DATA = " + json.dumps(data, indent=2) + ";"

    freq_labels = load_freq_enum_labels()
    fc_values = {1: 0, 2: 1, 3: 2, 4: 3, 5: 4, 6: 50}
    freq_enum_js = "const FREQ_ENUM = [\n" + ",\n".join(
        f"  {{val:{v},label:{json.dumps(freq_labels.get(v, str(v)))},fc:{fc_values.get(v, v-1)}}}"
        for v in sorted(fc_values)
    ) + "\n];"

    # Embed weather data. Attach _runs count as a non-index property via Object.assign.
    if weather_data:
        weather_js = (
            "const EHE_WEATHER = Object.assign("
            + json.dumps(weather_data, separators=(",", ":"))
            + ", {_runs:" + str(min(args.runs, 80)) + "});"
        )
    else:
        weather_js = "const EHE_WEATHER = [];"

    html_out = (HTML_TEMPLATE
        .replace("/*PRESETS_DATA*/", data_js)
        .replace("/*FREQ_ENUM*/", freq_enum_js)
        .replace("/*WEATHER_DATA*/", weather_js)
    )

    out_path = Path(args.out)
    out_path.write_text(html_out, encoding="utf-8")
    print(f"\nOutput: {out_path.resolve()}")
    print("Open timeline.html in a browser to view.\n")

    # Summary of issues
    warns = [i for i in issues if i["type"] == "warn"]
    bugs  = [i for i in issues if i["type"] == "bug"]
    if warns or bugs:
        print(f"QA Notes: {len(warns)} warnings, {len(bugs)} bugs detected.")
        for i in bugs:
            print(f"  🐛 {i['msg']}")
        for i in warns[:5]:  # cap output
            print(f"  ⚠  {i['msg']}")
        if len(warns) > 5:
            print(f"  ... and {len(warns)-5} more (see timeline for full list)")


if __name__ == "__main__":
    main()
