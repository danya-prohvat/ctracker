#!/usr/bin/env python3
"""Build the bundled food database from the curated selection + USDA SR Legacy.

  python3 -I Tools/foods/build.py <usda_dir> [--review]

<usda_dir> holds the extracted CSV files of the FoodData Central "SR Legacy"
download (food.csv, food_nutrient.csv, food_portion.csv, nutrient.csv).
Writes CalorieTracker/Resources/Foods/foods.json and food-names-en.json.
--review prints one line per food (values, serving, density) for proofreading.
See README.md in this folder for the formats.
"""
import json
import os
import pathlib
import re
import sys

HERE = pathlib.Path(os.path.abspath(__file__)).parent
sys.dont_write_bytecode = True   # no __pycache__ next to the sources
sys.path.insert(0, str(HERE))
import fdc  # noqa: E402
import mapping  # noqa: E402

ROOT = HERE.parent.parent
OUT = ROOT / "CalorieTracker" / "Resources" / "Foods"
CATALOG = ROOT / "CalorieTracker" / "Core" / "NutrientCatalog.swift"
SOURCE = "USDA FoodData Central, SR Legacy (April 2018), public domain"

# Popularity rank = tier first; inside a tier the categories take turns in this
# order (file order inside a category), so the top of the list is a varied mix.
CATEGORIES = ["fruit", "vegetable", "grain", "poultry", "egg", "dairy", "meat", "fish",
              "legume", "nut", "drink", "fat", "sweet", "sauce", "snack", "dish"]
VOLUME_ML = {"cup": 236.588, "fl oz": 29.5735, "tbsp": 14.7868, "tablespoon": 14.7868, "tsp": 4.92892}
USUAL_ML = [5, 15, 30, 45, 60, 100, 120, 150, 180, 200, 240, 250, 330, 355, 500]
DENSITY_RANGE = (0.90, 1.08)   # oils .. sweet juices; outside = USDA weight not trusted
# USDA prints 0 for these although the food has the nutrient, so the 0 means "no
# data" and the value is left out: fdc id -> app nutrients.
NOT_REALLY_ZERO = {
    171880: {"saturatedFat"},   # milk coffee: 1.38 g fat, only 0.33 g of it accounted for
}
PART_OF = {"fiber": "c", "sugar": "c", "saturatedFat": "f", "transFat": "f", "omega3": "f", "omega6": "f"}


def fail(message):
    sys.exit("build.py: " + message)


def read_selection():
    rows = []
    for line in (HERE / "selection.tsv").read_text(encoding="utf-8").splitlines():
        if not line or line.startswith("#"):
            continue
        cells = line.split("\t")
        if len(cells) != 8:
            fail(f"selection.tsv: expected 8 columns: {line}")
        fid, tier, cat, name, aliases, basis, portion, desc = cells
        if cat not in CATEGORIES:
            fail(f"unknown category {cat!r} for {name}")
        rows.append(dict(fid=int(fid), tier=int(tier), cat=cat, name=name, basis=basis,
                         aliases=[a.strip() for a in aliases.split(";") if a.strip()],
                         portion=portion, desc=desc))
    return rows


def ranked(rows):
    """Tier by tier; within a tier one food per category in turn."""
    out = []
    for tier in sorted({r["tier"] for r in rows}):
        queues = [[r for r in rows if r["tier"] == tier and r["cat"] == c] for c in CATEGORIES]
        while any(queues):
            for queue in queues:
                if queue:
                    out.append(queue.pop(0))
    return out


def find_portion(row, table, reference):
    """'1 cup' or '0.5x 1 cup' -> (multiplier, amount, modifier, grams)."""
    multiplier = 1.0
    match = re.match(r"^([0-9.]+)x (.*)$", reference)
    if match:
        multiplier, reference = float(match.group(1)), match.group(2)
    for amount, modifier, grams in table.get(row["fid"], []):
        if f"{amount:g} {modifier}" == reference:
            return multiplier, amount, modifier, grams
    fail(f"{row['name']}: USDA has no portion {reference!r}")


def stated_ml(amount, modifier):
    """Volume a portion names ('1 cup', '1 can (12 fl oz)'), or None."""
    inner = re.search(r"([0-9.]+)\s*fl oz", modifier)
    if inner:
        return amount * float(inner.group(1)) * VOLUME_ML["fl oz"]
    for unit, ml in VOLUME_ML.items():
        if modifier == unit or modifier.startswith(unit + " ") or modifier.startswith(unit + ","):
            return amount * ml
    return None


def usual_ml(ml):
    nearest = min(USUAL_ML, key=lambda size: abs(size - ml))
    return nearest if abs(nearest - ml) <= 0.04 * ml else max(5, 5 * round(ml / 5))


def tidy(value):
    digits = 3 if abs(value) < 10 else 2 if abs(value) < 100 else 1
    value = round(value, digits)
    return int(value) if value == int(value) else value


def serving_grams(grams):
    return int(grams + 0.5) if grams >= 10 else tidy(round(grams, 1))


def build_food(row, usda, portions):
    density, serving = 1.0, None
    if row["basis"].startswith("ml@"):
        _, amount, modifier, grams = find_portion(row, portions, row["basis"][3:])
        volume = stated_ml(amount, modifier)
        if volume is None:
            fail(f"{row['name']}: density portion {modifier!r} names no volume")
        density = grams / volume
        if not DENSITY_RANGE[0] <= density <= DENSITY_RANGE[1]:
            fail(f"{row['name']}: density {density:.3f} g/ml is not plausible, keep it per 100 g")
    elif row["basis"] != "g":
        fail(f"{row['name']}: basis must be g or ml@<portion>")
    if row["portion"].startswith("="):
        # A literal amount, for the few foods whose USDA household weight is wrong.
        serving = serving_grams(float(row["portion"][1:]))
    elif row["portion"]:
        multiplier, amount, modifier, grams = find_portion(row, portions, row["portion"])
        if row["basis"] != "g":
            volume = stated_ml(amount, modifier) or grams / density
            serving = usual_ml(multiplier * volume)
        else:
            serving = serving_grams(multiplier * grams)
    for key in mapping.MACROS.values():
        if key not in usda:
            fail(f"{row['name']}: USDA has no value for nutrient {key}")
    food = {"id": f"usda-{row['fid']}", "cat": row["cat"], "b": "ml" if row["basis"] != "g" else "g"}
    for name, key in mapping.MACROS.items():
        food[name] = tidy(round(usda[key] * density, 1 if name == "kcal" else 2))
    if serving is not None:
        food["s"] = serving
    micros = {k: tidy(v * density) for k, v in mapping.micros(usda).items()
              if k not in NOT_REALLY_ZERO.get(row["fid"], ())}
    for part, whole in PART_OF.items():
        # USDA measures sugar but derives carbohydrate "by difference", so a part
        # can come out slightly above its whole (milk). The whole wins.
        if micros.get(part, 0) > food[whole]:
            print(f"note: {row['name']}: {part} {micros[part]} capped at {whole} {food[whole]}")
            micros[part] = food[whole]
    return food, micros, density


def main(argv):
    if len(argv) < 2:
        sys.exit(__doc__)
    usda_dir, review = argv[1], "--review" in argv
    rows = ranked(read_selection())
    ids = {r["fid"] for r in rows}
    if len(ids) != len(rows):
        fail("selection.tsv lists an fdc_id twice")
    descriptions = fdc.foods(usda_dir)
    for r in rows:
        if descriptions.get(r["fid"]) != r["desc"]:
            fail(f"{r['name']}: fdc {r['fid']} is {descriptions.get(r['fid'])!r}, not {r['desc']!r}")
    mapping.check_units(usda_dir, CATALOG)
    values, portions = fdc.nutrients(usda_dir, ids), fdc.portions(usda_dir, ids)

    built = [(r,) + build_food(r, values[r["fid"]], portions) for r in rows]
    order = [nid for nid in mapping.app_nutrients(CATALOG) if any(nid in b[2] for b in built)]
    lines = []
    for row, food, micros, density in built:
        food["m"] = [micros.get(nid) for nid in order]
        lines.append(json.dumps(food, ensure_ascii=False, separators=(",", ":")))
        if review:
            print(f"{row['name']}\t{food['b']}\t{food['kcal']}\tP{food['p']} F{food['f']} C{food['c']}"
                  f"\tserving {food.get('s', '-')}\tdensity {density:.3f}\tmicros {len(micros)}")
    head = json.dumps({"version": 1, "source": SOURCE, "micros": order}, separators=(",", ":"))
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "foods.json").write_text(head[:-1] + ',"foods":[\n' + ",\n".join(lines) + "\n]}\n", encoding="utf-8")

    names = [json.dumps(f"usda-{r['fid']}") + ": "
             + json.dumps([r["name"]] + r["aliases"] if r["aliases"] else r["name"], ensure_ascii=False)
             for r in rows]
    (OUT / "food-names-en.json").write_text("{\n" + ",\n".join(names) + "\n}\n", encoding="utf-8")
    print(f"{len(rows)} foods, {len(order)} micronutrients -> {OUT}")


if __name__ == "__main__":
    main(sys.argv)
