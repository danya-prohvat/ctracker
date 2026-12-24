#!/usr/bin/env python3
"""Round-trip-safe edits of the app's String Catalog.

Writes the file exactly the way Xcode does, so a run that changes nothing
leaves no diff. One writer at a time: only the integrator runs `merge`.

  xcstrings.py check                 exit 1 when any key lacks a language
  xcstrings.py sync DIR [--prune]    add keys the last build extracted (DIR =
                                     build/DerivedData/Build/Intermediates.noindex),
                                     list keys no source uses (--prune: delete)
  xcstrings.py missing [out.json]    keys that still need translating
  xcstrings.py merge frag.json ...   apply {key: {lang: text}} fragments; a
                                     plural is {lang: {"one": …, "other": …}}
  xcstrings.py remove KEY ...        delete keys nothing uses any more

`--file PATH` before the command works on another catalog (InfoPlist.xcstrings).
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "CalorieTracker" / "Localizable.xcstrings"
LANGS = [
    "ar", "bn", "cs", "da", "de", "el", "es-ES", "fi", "fr", "he", "hi", "hr",
    "hu", "id", "it", "ja", "ko", "ms", "nb", "nl", "pl", "pt-BR", "pt-PT",
    "ro", "ru", "sk", "sl", "sv", "th", "tr", "uk", "ur", "vi", "zh-Hans",
    "zh-Hant",
]
# Plural categories each language needs (CLDR, as the catalog already uses them).
PLURALS = {
    "ar": ["zero", "one", "two", "few", "many", "other"],
    "cs": ["one", "few", "many", "other"], "sk": ["one", "few", "many", "other"],
    "pl": ["one", "few", "many", "other"], "ru": ["one", "few", "many", "other"],
    "uk": ["one", "few", "many", "other"], "he": ["one", "two", "many", "other"],
    "sl": ["one", "two", "few", "other"], "hr": ["one", "few", "other"],
    "ro": ["one", "few", "other"],
    **{lang: ["other"] for lang in
       ["id", "ja", "ko", "ms", "th", "vi", "zh-Hans", "zh-Hant"]},
}


def plural_forms(lang):
    return PLURALS.get(lang, ["one", "other"])


SPEC = re.compile(r"%(?:\d+\$)?(?:lld|ld|d|@|\.?\d*f|%)")


def load():
    return json.loads(CATALOG.read_text(encoding="utf-8"))


def save(data):
    text = json.dumps(data, ensure_ascii=False, indent=2, separators=(",", " : "))
    CATALOG.write_text(text + "\n", encoding="utf-8")


def specs(text):
    """Format specifiers without positions, sorted: '%1$@ of %2$lld' -> ['%@', '%lld']."""
    found = [re.sub(r"\d+\$", "", s) for s in SPEC.findall(text)]
    return sorted(s for s in found if s != "%%")


def needs_translation(key, entry):
    if entry.get("shouldTranslate") is False:
        return False
    return any(ch.isalpha() for ch in SPEC.sub("", key))


def missing_langs(entry):
    locs = entry.get("localizations") or {}
    out = []
    for lang in LANGS:
        loc = locs.get(lang)
        unit = (loc or {}).get("stringUnit")
        if loc is None or (unit is not None and unit.get("state") != "translated"):
            out.append(lang)
    return out


def is_plural(entry):
    return any("variations" in loc for loc in (entry.get("localizations") or {}).values())


def cmd_missing(args):
    data = load()
    result = {}
    for key, entry in data["strings"].items():
        if not needs_translation(key, entry):
            continue
        langs = missing_langs(entry)
        if langs:
            result[key] = {"comment": entry.get("comment", ""), "missing": langs}
            if is_plural(entry):
                english = entry["localizations"].get("en", {}).get("variations", {}).get("plural", {})
                result[key]["plural"] = {form: unit["stringUnit"]["value"]
                                         for form, unit in english.items()}
    text = json.dumps(result, ensure_ascii=False, indent=2)
    if args:
        pathlib.Path(args[0]).write_text(text + "\n", encoding="utf-8")
        print(f"{len(result)} keys need translating -> {args[0]}")
    else:
        print(text)


def cmd_check(_):
    data = load()
    bad = {k: missing_langs(e) for k, e in data["strings"].items()
           if needs_translation(k, e) and missing_langs(e)}
    for key, langs in bad.items():
        print(f"MISSING {len(langs):2d} langs: {key!r}")
    print(f"{len(data['strings'])} keys, {len(bad)} incomplete")
    sys.exit(1 if bad else 0)


def localization(value):
    """A plain string, or {"one": ..., "other": ...} for a plural."""
    if isinstance(value, dict):
        forms = {form: {"stringUnit": {"state": "translated", "value": text}}
                 for form, text in value.items()}
        return {"variations": {"plural": forms}}
    return {"stringUnit": {"state": "translated", "value": value}}


def cmd_merge(args):
    data = load()
    strings = data["strings"]
    applied, problems = 0, []
    for path in args:
        fragment = json.loads(pathlib.Path(path).read_text(encoding="utf-8"))
        for key, by_lang in fragment.items():
            entry = strings.setdefault(key, {})
            locs = entry.setdefault("localizations", {})
            for lang, value in by_lang.items():
                if lang not in LANGS and lang != "en":
                    problems.append(f"{path}: unknown language {lang!r} for {key!r}")
                    continue
                if isinstance(value, dict) and set(plural_forms(lang)) - set(value):
                    problems.append(f"{path}: {lang} plural of {key!r} needs {plural_forms(lang)}")
                    continue
                texts = value.values() if isinstance(value, dict) else [value]
                if any(not t.strip() for t in texts):
                    problems.append(f"{path}: empty {lang} text for {key!r}")
                    continue
                if any(specs(t) != specs(key) for t in texts):
                    problems.append(f"{path}: placeholders differ in {lang} for {key!r}")
                    continue
                locs[lang] = localization(value)
                applied += 1
    save(data)
    for line in problems:
        print("SKIPPED", line)
    print(f"applied {applied} translations, skipped {len(problems)}")
    sys.exit(1 if problems else 0)


def debug_only_lines(source):
    """1-based numbers of the lines inside an `#if DEBUG` branch."""
    lines, stack = set(), []
    for number, line in enumerate(pathlib.Path(source).read_text(encoding="utf-8").splitlines(), 1):
        text = line.strip()
        if text.startswith("#if"):
            stack.append(text.split()[1:2] == ["DEBUG"])
        elif text.startswith("#else") and stack:
            stack[-1] = False
        elif text.startswith("#endif") and stack:
            stack.pop()
        elif any(stack):
            lines.add(number)
    return lines


def extracted_keys(intermediates):
    """Keys the app's own sources use outside `#if DEBUG`, read from the
    newest simulator build's .stringsdata (one per source file)."""
    source_root = str(ROOT / "CalorieTracker") + "/"
    newest = {}
    for path in pathlib.Path(intermediates).rglob("Debug-iphonesimulator/**/*.stringsdata"):
        info = json.loads(path.read_text(encoding="utf-8"))
        source = info.get("source", "")
        if not source.startswith(source_root) or not pathlib.Path(source).exists():
            continue
        if source not in newest or path.stat().st_mtime > newest[source][0]:
            newest[source] = (path.stat().st_mtime, info)
    keys = {}
    for source, (_, info) in newest.items():
        debug = debug_only_lines(source)
        for item in info.get("tables", {}).get("Localizable", []):
            if item["location"]["startingLine"] not in debug:
                keys.setdefault(item["key"], source[len(source_root):])
    return keys


def cmd_sync(args):
    prune = "--prune" in args
    found = extracted_keys(next(a for a in args if a != "--prune"))
    if len(found) < 100:
        sys.exit(f"only {len(found)} keys extracted - wrong directory or no build yet")
    data = load()
    strings = data["strings"]
    for key in sorted(set(found) - set(strings)):
        strings[key] = {}     # appended: the catalog's order is left alone
        print(f"ADDED  {key!r}  ({found[key]})")
    stale = [k for k, e in strings.items()
             if k not in found and e.get("extractionState") != "manual"]
    for key in stale:
        print(f"{'PRUNED' if prune else 'STALE '} {key!r}")
        if prune:
            del strings[key]
    save(data)
    print(f"{len(found)} keys in code, {len(strings)} in the catalog")


def cmd_remove(args):
    data = load()
    for key in args:
        if data["strings"].pop(key, None) is None:
            print(f"not found: {key!r}")
        else:
            print(f"removed: {key!r}")
    save(data)


if __name__ == "__main__":
    commands = {"check": cmd_check, "missing": cmd_missing, "sync": cmd_sync,
                "merge": cmd_merge, "remove": cmd_remove}
    argv = sys.argv[1:]
    if argv[:1] == ["--file"]:
        CATALOG = pathlib.Path(argv[1]).resolve()
        argv = argv[2:]
    if not argv or argv[0] not in commands:
        sys.exit(__doc__)
    commands[argv[0]](argv[1:])
