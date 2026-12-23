#!/usr/bin/env python3
"""Curation helper: search USDA descriptions.

  python3 -I Tools/foods/find.py <usda_dir> [-p] word [word ...] [-x word ...]

Every word must occur in the description (case-insensitive); words after -x
must not. -p also prints the portion table. Output: fdc_id, kcal, description.
"""
import os
import sys

sys.dont_write_bytecode = True   # no __pycache__ next to the sources
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fdc  # noqa: E402


def main(argv):
    if len(argv) < 3:
        sys.exit(__doc__)
    directory, args = argv[1], argv[2:]
    show_portions = "-p" in args
    args = [a for a in args if a != "-p"]
    cut = args.index("-x") if "-x" in args else len(args)
    wanted = [a.lower() for a in args[:cut]]
    banned = [a.lower() for a in args[cut + 1:]]
    hits = [(i, d) for i, d in fdc.foods(directory).items()
            if all(w in d.lower() for w in wanted) and not any(b in d.lower() for b in banned)]
    ids = {i for i, _ in hits}
    values = fdc.nutrients(directory, ids)
    sizes = fdc.portions(directory, ids) if show_portions else {}
    for i, d in sorted(hits, key=lambda h: (len(h[1]), h[1])):
        print(i, round(values.get(i, {}).get(1008, -1)), d, sep="\t")
        for amount, modifier, grams in sizes.get(i, []):
            print(f"\t\t{amount:g} {modifier} = {grams:g} g")


if __name__ == "__main__":
    main(sys.argv)
