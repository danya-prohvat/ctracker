# Built-in food database

The app ships about 500 everyday foods (calories, macros, vitamins, minerals)
that work offline. This folder holds the curated list and the scripts that turn
USDA data into the two kinds of files the app reads from its bundle:

| File | What it is |
| --- | --- |
| `CalorieTracker/Resources/Foods/foods.json` | Every food's numbers. Generated — do not edit by hand. |
| `CalorieTracker/Resources/Foods/food-names-en.json` | English names and search aliases. Generated from `selection.tsv`. |
| `CalorieTracker/Resources/Foods/food-names-<lang>.json` | Names in one more app language. Written by translators. |

The Swift side is `CalorieTracker/Core/Foods/` (`FoodCatalog` is the entry point).

## Source data

USDA FoodData Central, **SR Legacy** (April 2018) — US Government work, public
domain (CC0). The raw download is never committed.

```sh
mkdir -p build/usda/zip build/usda/sr_legacy          # build/ is git-ignored
curl -o build/usda/zip/sr_legacy.zip \
  https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_csv_2018-04.zip
unzip -j build/usda/zip/sr_legacy.zip -d build/usda/sr_legacy
```

The zip is 6,074,592 bytes, sha256
`b80817294b8850530aaedf2e515c02593b1824f763a0ff356e5c2081643e6fd0`.
Treat it as untrusted input: keep it in its own folder, pass the folder as an
argument and run Python with `-I` (as below).

## Rebuilding

```sh
python3 -I Tools/foods/build.py build/usda/sr_legacy      # writes foods.json + food-names-en.json
python3 -I Tools/foods/validate.py                        # must end with "validate.py: OK"
```

`build.py --review` also prints one line per food (values, serving, density).
`find.py build/usda/sr_legacy [-p] word …` searches USDA descriptions when you
look for a food to add (`-p` shows its portion table).

In the app, the DEBUG launch argument `-foodCatalogSelfCheck 1` prints the
food count and the results of a few searches (lines starting with
`[FoodCatalog]`); add `-AppleLanguages '(uk)'` to check another language.

## `selection.tsv` — the curated list

One food per line, tab-separated, `#` starts a comment:

| Column | Meaning |
| --- | --- |
| `fdc_id` | USDA FoodData Central id. The app id is `usda-<fdc_id>` and must never change once released (it is stored in `Product.catalogFoodID`). |
| `tier` | 1 = eaten daily by most people … 4 = occasional. Drives the popularity rank. |
| `category` | `fruit`, `vegetable`, `grain`, `poultry`, `egg`, `dairy`, `meat`, `fish`, `legume`, `nut`, `drink`, `fat`, `sweet`, `sauce`, `snack`, `dish`. |
| `name` | Short English name, unique. No brands. |
| `aliases` | Other English words people search by, `;`-separated. Never shown. |
| `basis` | `g` = per 100 g. `ml@<USDA portion>` = per 100 ml, with the density taken from that portion of the food (`ml@1 cup`: the grams USDA gives for one cup ÷ 236.588 ml). |
| `portion` | The typical serving: a USDA portion of the food written as `<amount> <modifier>` exactly as in `food_portion.csv` (`1 medium (3" dia)`), optionally multiplied (`0.5x 1 cup`), or `=240` for a literal amount, or empty for none. |
| `usda_description` | USDA's description — `build.py` stops if it does not match the id. |

**Popularity rank** = the order in `foods.json`: tier by tier, and inside a tier
one food from each category in turn (file order inside a category). The app
uses it to order equal search matches and to pick the suggestions.

**Per 100 ml** is used only for liquids whose USDA household weight gives a
believable density (0.90–1.08 g/ml): milks, cream, oils, juices, soft drinks,
coffee, tea, beer, wine, spirits. The build fails outside that range; such a
food stays per 100 g (almond milk, sweetened iced tea and milk coffee do — USDA
lists an impossible 262–271 g per cup for them). Servings of per-100-ml foods
are rounded to a usual size (240, 355, 150, 45, 15 ml …).

## Nutrient mapping

`mapping.py` maps USDA nutrient ids to the app's ids
(`CalorieTracker/Core/NutrientCatalog.swift`) and checks the units. A nutrient
USDA has no value for is **left out, never written as 0**. Where USDA itself
prints a 0 that cannot be true, list the food in `NOT_REALLY_ZERO` in `build.py`.

| App nutrient | USDA nutrient (id) | Note |
| --- | --- | --- |
| calories, protein, fat, carbs | Energy kcal (1008), Protein (1003), Total lipid (1004), Carbohydrate by difference (1005) | Carbs include fibre, as on US labels. |
| calcium, phosphorus, magnesium, sodium, potassium, iron, zinc, copper, manganese, selenium | 1087, 1091, 1090, 1093, 1092, 1089, 1095, 1098, 1101, 1103 | |
| fluoride | Fluoride (1099) | µg → mg. USDA has it for about one food in five. |
| vitaminA | Vitamin A, RAE (1106) | µg retinol activity equivalents. |
| vitaminC | 1162 | |
| vitaminD | Vitamin D (D2 + D3) µg (1114) | Falls back to IU (1110) ÷ 40. |
| vitaminE | Alpha-tocopherol (1109) | Other tocopherols are not counted (same as the daily value). |
| vitaminK | Phylloquinone, K1 (1185) | Menaquinones (K2) are not counted. |
| vitaminB1, B2, B5, B6, B12 | 1165, 1166, 1170, 1175, 1178 | |
| vitaminB3 | Niacin (1167) | Preformed niacin, not niacin equivalents. |
| vitaminB9 | Folate, DFE (1190) | Falls back to food folate + 1.7 × folic acid, or to total folate when no folic acid is added. |
| fiber | Fiber, total dietary (1079) | |
| sugar | Sugars, total (2000) | Total sugars — USDA SR has no "added sugars". Capped at carbs (USDA measures sugar but derives carbs, so milk can come out 0.3 g over). |
| saturatedFat, transFat, cholesterol | 1258, 1257, 1253 | Trans fat is missing for about 40% of foods. |
| omega3 | ALA (1404) + 18:4 (1276) + EPA (1278) + DPA (1280) + DHA (1272) + 20:3 n-3 (1405) | Where only undifferentiated 18:3 (1270) exists it counts as ALA after taking off GLA (1321) and trans 18:3 (1409). |
| omega6 | LA (1316) + GLA (1321) + 20:2 n-6 (1313) + arachidonic (1406, else 1271) + 22:4 (1411) | Where only undifferentiated 18:2 (1269) exists it counts as LA after taking off CLA and trans isomers (1311, 1306, 1310, 1307). |
| choline, caffeine | 1180, 1057 | |
| chloride, iodine, chromium, molybdenum, vitaminB7 | — | Not in SR Legacy. Never written; the app shows "—". |

Alcohol (1018) is not an app nutrient; it is why beer, wine and spirits are
listed in `energy-exceptions.tsv` (foods whose calories are legitimately far
from 4·protein + 9·fat + 4·carbs — `validate.py` accepts only those).

## File formats

### `foods.json`

```json
{"version":1,"source":"…","micros":["calcium","phosphorus", …],"foods":[
{"id":"usda-171688","cat":"fruit","b":"g","kcal":52,"p":0.26,"f":0.17,"c":13.81,"s":182,"m":[6,11,5,1,107, …]},
…
]}
```

- `foods` is in popularity order. `b` is the basis: `g` (per 100 g) or `ml`
  (per 100 ml). `kcal`, `p`, `f`, `c` are per 100 of that unit.
- `s` is the typical serving in g or ml; absent when there is none.
- `m` holds the micronutrients in the order of the top-level `micros` list;
  `null` means "no data" (it is not zero).

### `food-names-<lang>.json` — what translators deliver

One flat JSON object per language, UTF-8. Key: the food id. Value: the name, or
a list whose first item is the name and the rest are search-only aliases.

```json
{
"usda-171688": "Яблуко",
"usda-169228": ["Баклажан", "синенькі"],
"usda-171477": "Куряча грудка, готова"
}
```

- Start from `food-names-en.json` (same keys) and translate the values.
- The name is what the user sees: short, everyday, unique within the file,
  capitalised like a list item in that language. Keep the detail that tells
  two foods apart ("cooked" / "raw" / "dry", "canned in oil").
- Aliases are optional. Do not translate the English ones word for word — add
  the other words people in that language really type (regional names,
  common misspellings, the generic word such as "сир" for a cheese). Drop them
  when there are none: `"usda-…": "Name"`.
- A food left out of the file is shown in English, so a partial file is fine.
- Search ignores case, accents and Arabic/Hebrew vowel marks, and always also
  matches the English name — no need to add those variants.
- Arabic: Western digits (0–9), like the rest of the app's Arabic texts.
- Check with `python3 -I Tools/foods/validate.py` (unknown ids, duplicate
  names, wrong shapes) — it reads every `food-names-*.json` it finds.

The file name must use the app's language code exactly, because the files are
copied flat into the app bundle and looked up by that code:

`food-names-ar.json`, `food-names-bn.json`, `food-names-cs.json`,
`food-names-da.json`, `food-names-de.json`, `food-names-el.json`,
`food-names-es-ES.json`, `food-names-fi.json`, `food-names-fr.json`,
`food-names-he.json`, `food-names-hi.json`, `food-names-hr.json`,
`food-names-hu.json`, `food-names-id.json`, `food-names-it.json`,
`food-names-ja.json`, `food-names-ko.json`, `food-names-ms.json`,
`food-names-nb.json`, `food-names-nl.json`, `food-names-pl.json`,
`food-names-pt-BR.json`, `food-names-pt-PT.json`, `food-names-ro.json`,
`food-names-ru.json`, `food-names-sk.json`, `food-names-sl.json`,
`food-names-sv.json`, `food-names-th.json`, `food-names-tr.json`,
`food-names-uk.json`, `food-names-ur.json`, `food-names-vi.json`,
`food-names-zh-Hans.json`, `food-names-zh-Hant.json`
(35 files; English is `food-names-en.json`).

New files under `CalorieTracker/Resources/Foods/` are picked up by Xcode
automatically — no project change is needed.

## Things to know about the data

- Values are for generic US foods. Bread and breakfast cereals are the US
  commercial kind (enriched flour, so more B vitamins and iron than in most
  countries); milk, rice, pasta and flour were picked **without** added
  vitamins because the app is used worldwide.
- SR Legacy has no sound generic entry for five foods, so a branded record stands
  in under a generic name: Kefir (fdc 170904), Cornflakes (174648), Muesli
  (169076), Energy drink (173210; the generic one has half the usual caffeine) and
  Margarine (171432; the generic ones are old recipes with 6–15 % trans fat, or
  give none. This one has no vitamins, minerals, sugar or fibre except sodium
  and vitamin E).
- Adding a food: find it with `find.py`, add a line to `selection.tsv`, rebuild,
  validate, and add its name to every `food-names-<lang>.json` (until then it
  shows in English there). Removing a released food breaks nothing in the diary
  (entries are snapshots), but a product created from it keeps a
  `catalogFoodID` that no longer resolves — prefer not to remove.
