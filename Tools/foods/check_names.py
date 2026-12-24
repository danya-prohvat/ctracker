#!/usr/bin/env python3
"""Checks one translated food-names file against the English one.

    python3 -I Tools/foods/check_names.py <food-names-en.json> <food-names-xx.json>

Fails (exit 1) on: broken JSON, a missing or unknown food id, an empty or
badly shaped value, stray whitespace, a duplicate name. Prints warnings for
things a translator should look at again (untranslated names, very long
names). See Tools/foods/README.md for the file format.
"""
import json
import sys
import unicodedata

NON_LATIN = {"ar", "bn", "el", "he", "hi", "ja", "ko", "ru", "th", "uk", "ur",
             "zh-Hans", "zh-Hant"}


def fold(text):
    text = unicodedata.normalize("NFKD", text.casefold())
    return "".join(ch for ch in text if not unicodedata.combining(ch)).strip()


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    english_path, path = sys.argv[1], sys.argv[2]
    code = path.rsplit("food-names-", 1)[-1].removesuffix(".json")
    with open(english_path, encoding="utf-8") as handle:
        english = json.load(handle)
    try:
        with open(path, encoding="utf-8") as handle:
            names = json.load(handle)
    except (OSError, ValueError) as error:
        sys.exit(f"FAIL {path}: {error}")
    if not isinstance(names, dict):
        sys.exit(f"FAIL {path}: the top level must be an object")

    errors, warnings = [], []
    missing = [key for key in english if key not in names]
    unknown = [key for key in names if key not in english]
    if missing:
        errors.append(f"{len(missing)} foods missing, first: {missing[:5]}")
    if unknown:
        errors.append(f"{len(unknown)} unknown ids, first: {unknown[:5]}")

    seen, same, long_names = {}, [], []
    for key, value in names.items():
        parts = value if isinstance(value, list) else [value]
        if not parts or not all(isinstance(part, str) for part in parts):
            errors.append(f"{key}: must be a string or a list of strings")
            continue
        for part in parts:
            if not part.strip():
                errors.append(f"{key}: empty text")
            elif part != part.strip() or "\n" in part or "  " in part:
                errors.append(f"{key}: stray whitespace in {part!r}")
        name = parts[0]
        folded = fold(name)
        if folded in seen:
            errors.append(f"duplicate name {name!r}: {seen[folded]} and {key}")
        seen[folded] = key
        source = english.get(key)
        source_name = source[0] if isinstance(source, list) else source
        if source_name and fold(source_name) == folded:
            same.append(name)
        if len(name) > 38:
            long_names.append(name)
        if len(set(fold(part) for part in parts)) != len(parts):
            warnings.append(f"{key}: an alias repeats the name or another alias")
        if code in NON_LATIN and name.isascii():
            warnings.append(f"{key}: name is plain Latin text: {name!r}")

    limit = 12 if code in NON_LATIN else 60
    if len(same) > limit:
        warnings.append(f"{len(same)} names equal the English ones, e.g. {same[:8]}")
    if long_names:
        warnings.append(f"{len(long_names)} names over 38 characters, e.g. {long_names[:5]}")

    for line in warnings[:40]:
        print("warning:", line)
    if len(warnings) > 40:
        print(f"warning: … and {len(warnings) - 40} more")
    if errors:
        for line in errors[:40]:
            print("error:", line)
        sys.exit(f"FAIL {path}: {len(errors)} errors")
    print(f"OK {path}: {len(names)} foods, {len(warnings)} warnings")


if __name__ == "__main__":
    main()
