#!/usr/bin/env python3
"""Round-trip-safe edits of the app's String Catalog.

Writes the file exactly the way Xcode does, so a run that changes nothing
leaves no diff. One writer at a time: only the integrator runs `merge`.

  xcstrings.py check                 exit 1 when any key lacks a language
  xcstrings.py missing [out.json]    keys that still need translating
  xcstrings.py merge frag.json ...   apply {key: {lang: text}} fragments
  xcstrings.py remove KEY ...        delete keys nothing uses any more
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


def cmd_missing(args):
    data = load()
    result = {}
    for key, entry in data["strings"].items():
        if not needs_translation(key, entry):
            continue
        langs = missing_langs(entry)
        if langs:
            result[key] = {"comment": entry.get("comment", ""), "missing": langs}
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
                if lang not in LANGS:
                    problems.append(f"{path}: unknown language {lang!r} for {key!r}")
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
    data["strings"] = dict(sorted(strings.items(), key=lambda kv: kv[0].lower()))
    save(data)
    for line in problems:
        print("SKIPPED", line)
    print(f"applied {applied} translations, skipped {len(problems)}")
    sys.exit(1 if problems else 0)


def cmd_remove(args):
    data = load()
    for key in args:
        if data["strings"].pop(key, None) is None:
            print(f"not found: {key!r}")
        else:
            print(f"removed: {key!r}")
    save(data)


if __name__ == "__main__":
    commands = {"check": cmd_check, "missing": cmd_missing,
                "merge": cmd_merge, "remove": cmd_remove}
    if len(sys.argv) < 2 or sys.argv[1] not in commands:
        sys.exit(__doc__)
    commands[sys.argv[1]](sys.argv[2:])
