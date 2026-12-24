#!/usr/bin/env python3
"""Check the bundled food database. Exit code 1 when anything is wrong.

  python3 -I Tools/foods/validate.py

Reads CalorieTracker/Resources/Foods/foods.json and every food-names-*.json
next to it, and the app's nutrient ids from Core/NutrientCatalog.swift.
Fails on: duplicate ids or names, a nutrient id the app does not have, missing
calories / macros, impossible values, and energy far from 4P + 9F + 4C unless
the food is listed in energy-exceptions.tsv (alcohol, vinegar, cocoa).
"""
import json
import os
import pathlib
import sys
import unicodedata

HERE = pathlib.Path(os.path.abspath(__file__)).parent
sys.dont_write_bytecode = True   # no __pycache__ next to the sources
sys.path.insert(0, str(HERE))
import mapping  # noqa: E402

ROOT = HERE.parent.parent
FOODS = ROOT / "CalorieTracker" / "Resources" / "Foods"
CATALOG = ROOT / "CalorieTracker" / "Core" / "NutrientCatalog.swift"
LANGS = ["ar", "bn", "cs", "da", "de", "el", "es-ES", "fi", "fr", "he", "hi", "hr", "hu",
         "id", "it", "ja", "ko", "ms", "nb", "nl", "pl", "pt-BR", "pt-PT", "ro", "ru", "sk",
         "sl", "sv", "th", "tr", "uk", "ur", "vi", "zh-Hans", "zh-Hant"]
errors = []


def error(text):
    errors.append(text)
    print("ERROR  " + text)


# Letters the app's search treats as another one (FoodSearchText.looseLetters).
LOOSE = str.maketrans({"đ": "d", "ı": "i", "ł": "l", "ø": "o", "æ": "ae", "œ": "oe", "ß": "ss",
                       "ة": "ه", "ى": "ي", "ی": "ي", "ک": "ك"})
FULL_WIDTH = {code: code - 0xFEE0 for code in range(0xFF01, 0xFF5F)}
HIRAGANA_TO_KATAKANA = {code: code + 0x60 for code in range(0x3041, 0x3097)}


def is_dropped_mark(ch):
    """Accents (Latin, Greek, Cyrillic) and Arabic / Hebrew marks. The vowel
    signs of Hindi, Bengali and Thai and the Japanese voicing marks stay."""
    return ("\u0300" <= ch <= "\u036f" or ch == "\u0640"
            or "\u0590" <= ch <= "\u06ff" and unicodedata.category(ch) == "Mn")


def folded(text):
    """The key the app's search compares: keep in step with FoodSearchText.swift."""
    plain = unicodedata.normalize("NFD", text.translate(FULL_WIDTH).casefold())
    plain = "".join(ch for ch in plain if not is_dropped_mark(ch))
    plain = unicodedata.normalize("NFC", plain).translate(HIRAGANA_TO_KATAKANA).translate(LOOSE)
    # Letters, digits, their marks and joiners stay; anything else separates words.
    return " ".join("".join(ch if unicodedata.category(ch)[0] in "LNM" or ch in "\u200c\u200d" else " "
                            for ch in plain).split())


def labels(value):
    """A names-file value: "Name" or ["Name", "alias", ...] -> list, or None."""
    if isinstance(value, str):
        value = [value]
    if isinstance(value, list) and value and all(isinstance(v, str) and v.strip() for v in value):
        return value
    return None


def check_foods(data, app_ids):
    order = data.get("micros", [])
    for nid in order:
        if nid not in app_ids:
            error(f"foods.json: nutrient id {nid!r} is not in the app's catalog")
    index = {nid: i for i, nid in enumerate(order)}
    seen = set()
    for food in data.get("foods", []):
        fid = food.get("id", "?")
        if fid in seen:
            error(f"{fid}: duplicate id")
        seen.add(fid)
        if any(not isinstance(food.get(k), (int, float)) or food[k] < 0 for k in ("kcal", "p", "f", "c")):
            error(f"{fid}: calories / protein / fat / carbs missing or negative")
            continue
        if food.get("b") not in ("g", "ml"):
            error(f"{fid}: basis must be g or ml")
        if "s" in food and not (isinstance(food["s"], (int, float)) and food["s"] > 0):
            error(f"{fid}: serving must be a positive number")
        micros = food.get("m", [])
        if len(micros) != len(order):
            error(f"{fid}: {len(micros)} micronutrient values, the header lists {len(order)}")
            continue
        if any(v is not None and (not isinstance(v, (int, float)) or v < 0) for v in micros):
            error(f"{fid}: negative or non-numeric micronutrient")
        value = lambda nid: micros[index[nid]] if nid in index else None  # noqa: E731
        if food["p"] + food["f"] + food["c"] > 108:   # per 100 ml can pass 100 for dense liquids
            error(f"{fid}: protein + fat + carbs = {food['p'] + food['f'] + food['c']:.1f} per 100")
        for part, whole in (("fiber", "c"), ("sugar", "c"), ("saturatedFat", "f"), ("transFat", "f"),
                            ("omega3", "f"), ("omega6", "f")):
            if value(part) is not None and value(part) > food[whole]:
                error(f"{fid}: {part} {value(part)} is more than {whole} {food[whole]}")
    return seen


def check_energy(data, names, exceptions):
    """Print every outlier; only the unexplained ones are errors."""
    fibre_at = data["micros"].index("fiber") if "fiber" in data["micros"] else None
    for food in data["foods"]:
        if not all(isinstance(food.get(k), (int, float)) for k in ("kcal", "p", "f", "c")):
            continue
        high = 4 * food["p"] + 9 * food["f"] + 4 * food["c"]
        fibre = (food["m"][fibre_at] or 0) if fibre_at is not None and len(food.get("m", [])) > fibre_at else 0
        low = high - 4 * fibre                      # fibre gives 0-2 kcal/g, not 4
        kcal = food["kcal"]
        off = kcal - high if kcal > high else kcal - low if kcal < low else 0
        if abs(off) <= max(12, 0.12 * max(kcal, high)):
            continue
        fid = food["id"]
        name = (labels(names.get(fid)) or ["?"])[0]
        text = f"{fid} {name}: {kcal} kcal, 4P+9F+4C = {low:.0f}..{high:.0f} ({off:+.0f})"
        if fid in exceptions:
            print(f"energy  {text} — accepted: {exceptions[fid]}")
        else:
            error("energy  " + text)


def check_names(path, ids, required):
    try:
        table = json.loads(path.read_text(encoding="utf-8"))
    except ValueError as problem:
        error(f"{path.name}: not valid JSON ({problem})")
        return {}
    if not isinstance(table, dict):
        error(f"{path.name}: must be an object of id -> name")
        return {}
    taken = {}
    for fid, value in table.items():
        if fid not in ids:
            error(f"{path.name}: {fid} is not a food id")
        parts = labels(value)
        if parts is None:
            error(f'{path.name}: {fid} must be "Name" or ["Name", "alias", ...]')
            continue
        key = folded(parts[0])
        if key in taken:
            error(f"{path.name}: name {parts[0]!r} is used by {taken[key]} and {fid}")
        taken[key] = fid
    missing = [fid for fid in ids if fid not in table]
    if missing and required:
        error(f"{path.name}: {len(missing)} foods have no name, e.g. {missing[:3]}")
    elif missing:
        print(f"note   {path.name}: {len(missing)} of {len(ids)} foods fall back to English")
    return table


def main():
    data = json.loads((FOODS / "foods.json").read_text(encoding="utf-8"))
    ids = check_foods(data, set(mapping.app_nutrients(CATALOG)))
    english = check_names(FOODS / "food-names-en.json", ids, required=True)
    exceptions = dict(line.split("\t", 1) for line in
                      (HERE / "energy-exceptions.tsv").read_text(encoding="utf-8").splitlines()
                      if line and not line.startswith("#"))
    for fid in exceptions:
        if fid not in ids:
            error(f"energy-exceptions.tsv: {fid} is not a food id")
    check_energy(data, english, exceptions)
    for path in sorted(FOODS.glob("food-names-*.json")):
        code = path.stem[len("food-names-"):]
        if code == "en":
            continue
        if code not in LANGS:
            error(f"{path.name}: {code!r} is not an app language (see README.md)")
        check_names(path, ids, required=False)
    size = (FOODS / "foods.json").stat().st_size
    print(f"{len(ids)} foods, {len(data['micros'])} micronutrients, foods.json {size / 1024:.0f} KB")
    if errors:
        sys.exit(f"validate.py: {len(errors)} problem(s)")
    print("validate.py: OK")


if __name__ == "__main__":
    main()
