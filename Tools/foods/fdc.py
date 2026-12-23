"""Reader for the USDA FoodData Central CSV download (SR Legacy).

The download is untrusted input: scripts take its directory as an argument
and are run with `python3 -I`, so nothing is imported from the data folder.
"""
import csv
import pathlib


def _rows(directory, name):
    path = pathlib.Path(directory) / name
    with open(path, newline="", encoding="utf-8") as handle:
        yield from csv.DictReader(handle)


def foods(directory):
    """fdc_id -> USDA description."""
    return {int(r["fdc_id"]): r["description"].strip() for r in _rows(directory, "food.csv")}


def nutrients(directory, only=None):
    """fdc_id -> {usda_nutrient_id: amount per 100 g}. `only` limits the foods."""
    table = {}
    for r in _rows(directory, "food_nutrient.csv"):
        fdc = int(r["fdc_id"])
        if only is not None and fdc not in only:
            continue
        table.setdefault(fdc, {})[int(r["nutrient_id"])] = float(r["amount"])
    return table


def portions(directory, only=None):
    """fdc_id -> [(amount, modifier, gram_weight)] in USDA's own order."""
    table = {}
    rows = sorted(_rows(directory, "food_portion.csv"),
                  key=lambda r: (int(r["fdc_id"]), int(r["seq_num"] or 0)))
    for r in rows:
        fdc = int(r["fdc_id"])
        if only is not None and fdc not in only:
            continue
        table.setdefault(fdc, []).append(
            (float(r["amount"] or 1), r["modifier"].strip(), float(r["gram_weight"])))
    return table
