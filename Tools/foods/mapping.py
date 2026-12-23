"""USDA nutrient ids -> the app's nutrient ids (CalorieTracker/Core/NutrientCatalog.swift).

Every value is per 100 g in the app's unit. A nutrient USDA has no value for is
left out — never written as 0 (CLAUDE.md: missing is not zero).
"""
import csv
import pathlib
import re

MACROS = {"kcal": 1008, "p": 1003, "f": 1004, "c": 1005}   # Energy kcal, protein, fat, carbohydrate by difference

# app id -> (usda nutrient id, factor to the app's unit)
DIRECT = {
    "calcium": (1087, 1), "phosphorus": (1091, 1), "magnesium": (1090, 1), "sodium": (1093, 1),
    "potassium": (1092, 1), "iron": (1089, 1), "zinc": (1095, 1), "copper": (1098, 1),
    "manganese": (1101, 1), "selenium": (1103, 1),
    "fluoride": (1099, 0.001),          # USDA µg -> app mg
    "vitaminA": (1106, 1),              # µg RAE (the 900 µg daily value is RAE)
    "vitaminC": (1162, 1),
    "vitaminE": (1109, 1),              # alpha-tocopherol only, like the 15 mg daily value
    "vitaminK": (1185, 1),              # phylloquinone (K1); menaquinones are not counted
    "vitaminB1": (1165, 1), "vitaminB2": (1166, 1),
    "vitaminB3": (1167, 1),             # preformed niacin, not niacin equivalents
    "vitaminB5": (1170, 1), "vitaminB6": (1175, 1), "vitaminB12": (1178, 1),
    "fiber": (1079, 1),
    "sugar": (2000, 1),                 # total sugars (USDA SR has no "added sugars")
    "saturatedFat": (1258, 1), "transFat": (1257, 1), "cholesterol": (1253, 1),
    "choline": (1180, 1), "caffeine": (1057, 1),
}
# In the app's catalog but absent from SR Legacy: chloride, iodine, chromium,
# molybdenum, vitaminB7 (biotin). They are never written.

UNIT = {"G": "g", "MG": "mg", "UG": "mcg"}
FACTOR_UNIT = {("mcg", 0.001): "mg"}


def _vitamin_d(n):
    if 1114 in n:                       # D2 + D3, µg
        return n[1114]
    return n[1110] / 40 if 1110 in n else None   # IU -> µg


def _folate(n):
    """µg DFE. Without a DFE value: food folate + 1.7 x folic acid, else total
    folate when the food has no added folic acid (then total = DFE)."""
    if 1190 in n:
        return n[1190]
    if 1187 in n and 1186 in n:
        return n[1187] + 1.7 * n[1186]
    if 1177 in n and not n.get(1186):
        return n[1177]
    return None


def _total(parts):
    known = [p for p in parts if p is not None]
    return sum(known) if known else None


def _omega3(n):
    """ALA + SDA + EPA + DPA + DHA (+ 20:3 n-3), g. Where USDA gives only the
    undifferentiated 18:3, it counts as ALA minus the n-6 and trans isomers."""
    ala = n.get(1404)
    if ala is None and 1270 in n:
        ala = max(0.0, n[1270] - n.get(1321, 0) - n.get(1409, 0))
    return _total([ala, n.get(1276), n.get(1278), n.get(1280), n.get(1272), n.get(1405)])


def _omega6(n):
    """Linoleic + gamma-linolenic + 20:2 n-6 + arachidonic + 22:4, g. Where USDA
    gives only the undifferentiated 18:2, CLA and trans isomers are taken off."""
    la = n.get(1316)
    if la is None and 1269 in n:
        la = max(0.0, n[1269] - n.get(1311, 0) - n.get(1306, 0) - n.get(1310, 0) - n.get(1307, 0))
    aa = n[1406] if 1406 in n else n.get(1271)
    return _total([la, n.get(1321), n.get(1313), aa, n.get(1411)])


DERIVED = {"vitaminD": _vitamin_d, "vitaminB9": _folate, "omega3": _omega3, "omega6": _omega6}
DERIVED_UNIT = {"vitaminD": "mcg", "vitaminB9": "mcg", "omega3": "g", "omega6": "g"}


def micros(n):
    """{app nutrient id: amount per 100 g} for one food's USDA values `n`."""
    out = {}
    for app_id, (usda_id, factor) in DIRECT.items():
        if usda_id in n:
            out[app_id] = n[usda_id] * factor
    for app_id, derive in DERIVED.items():
        value = derive(n)
        if value is not None:
            out[app_id] = value
    return out


def app_nutrients(catalog_path):
    """Nutrient ids of the app in catalog order, with their units."""
    text = pathlib.Path(catalog_path).read_text(encoding="utf-8")
    found = re.findall(r'NutrientDef\(id: "(\w+)".*?unit: \.(\w+)', text)
    if len(found) < 30:
        raise SystemExit(f"could not read the nutrient catalog at {catalog_path}")
    return dict(found)


def check_units(usda_dir, catalog_path):
    """Fail when a mapped USDA nutrient is not in the unit the app expects."""
    app = app_nutrients(catalog_path)
    with open(pathlib.Path(usda_dir) / "nutrient.csv", newline="", encoding="utf-8") as handle:
        usda_units = {int(r["id"]): r["unit_name"] for r in csv.DictReader(handle)}
    for app_id in list(DIRECT) + list(DERIVED):
        if app_id not in app:
            raise SystemExit(f"mapping.py: {app_id} is not in the app's nutrient catalog")
    for app_id, (usda_id, factor) in DIRECT.items():
        unit = UNIT.get(usda_units.get(usda_id, ""), "?")
        unit = FACTOR_UNIT.get((unit, factor), unit if factor == 1 else "?")
        if unit != app[app_id]:
            raise SystemExit(f"mapping.py: {app_id} is {app[app_id]} in the app, USDA {usda_id} gives {unit}")
    for app_id, unit in DERIVED_UNIT.items():
        if app[app_id] != unit:
            raise SystemExit(f"mapping.py: {app_id} is {app[app_id]} in the app, the mapping gives {unit}")
    expected = {1114: "UG", 1190: "UG", 1177: "UG", 1187: "UG", 1186: "UG", 1404: "G", 1270: "G", 1316: "G", 1269: "G"}
    for usda_id, unit in expected.items():
        if usda_units.get(usda_id) != unit:
            raise SystemExit(f"mapping.py: USDA nutrient {usda_id} is not in {unit}")
    if usda_units.get(1008) != "KCAL":
        raise SystemExit("mapping.py: USDA nutrient 1008 is not kcal")
