#!/usr/bin/env python3
"""Work packs for translators of the app's String Catalog.

    python3 -I Tools/l10n_pack.py notes NOTES.json     write {key: note} into the catalog's comments
    python3 -I Tools/l10n_pack.py pack OUTDIR GROUP... one pack per group of languages,
                                                       a group is "uk,ru,pl,cs,sk"

A pack (`pack-<first language>.json`) lists every key that still lacks one of
the group's languages, with its translator note, whether it needs plural
forms (the English entry has them), the plural categories each language
needs, and the group's existing translations of the app's core terms so new
strings reuse them. Translators answer with a fragment for
`xcstrings.py merge`: {key: {lang: "text"}} or {key: {lang: {"one": …, "other": …}}}.
"""
import json
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import xcstrings  # noqa: E402  (the catalog reader/writer next to this file)

# Terms the app already uses everywhere; new strings must say them the same way.
GLOSSARY = [
    "Today", "Calendar", "Settings", "Goal", "Calories", "Protein", "Fat", "Carbs",
    "Weight", "Reminders", "Nutrients", "Add food", "My products", "New product",
    "Recent", "Upgrade", "on target", "under", "over", "kcal", "Activity", "Limit",
    "Scan a barcode", "Avg calories", "daily goal", "Lunch", "Dinner",
    "Locked, available with Premium", "Unlock history", "Goals & nutrients",
    "Save", "Delete", "Edit", "Done", "Continue", "iCloud sync", "Language",
]


def text_of(localization):
    if not localization:
        return None
    if "stringUnit" in localization:
        return localization["stringUnit"]["value"]
    plural = localization.get("variations", {}).get("plural", {})
    return {form: unit["stringUnit"]["value"] for form, unit in plural.items()} or None


def cmd_notes(path):
    notes = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
    data = xcstrings.load()
    unknown = [key for key in notes if key not in data["strings"]]
    for key, note in notes.items():
        if key in data["strings"]:
            entry = data["strings"][key]
            # Xcode writes an entry's fields in alphabetical order.
            data["strings"][key] = dict(sorted({**entry, "comment": note}.items()))
    xcstrings.save(data)
    for key in unknown:
        print("NOT IN CATALOG", repr(key))
    print(f"{len(notes) - len(unknown)} notes written")


def cmd_pack(out_dir, groups):
    strings = xcstrings.load()["strings"]
    out = pathlib.Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    for group in groups:
        langs = group.split(",")
        todo = []
        for key, entry in strings.items():
            if not xcstrings.needs_translation(key, entry):
                continue
            locs = entry.get("localizations", {})
            missing = [lang for lang in langs if lang not in locs]
            if not missing:
                continue
            english = text_of(locs.get("en"))
            todo.append({
                "key": key,
                "english": english or key,
                "note": entry.get("comment", ""),
                "plural": isinstance(english, dict),
                "languages": missing,
            })
        pack = {
            "languages": langs,
            "plural_categories": {lang: xcstrings.plural_forms(lang) for lang in langs},
            "glossary": {
                term: {lang: text_of(strings[term].get("localizations", {}).get(lang))
                       for lang in langs}
                for term in GLOSSARY if term in strings
            },
            "strings": todo,
        }
        path = out / f"pack-{langs[0]}.json"
        path.write_text(json.dumps(pack, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(f"{path}: {len(todo)} strings for {', '.join(langs)}")


def main():
    args = sys.argv[1:]
    if len(args) == 2 and args[0] == "notes":
        cmd_notes(args[1])
    elif len(args) >= 3 and args[0] == "pack":
        cmd_pack(args[1], args[2:])
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
