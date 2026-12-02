"""Check the offline iOS catalog, bundled files and Xcode target on Windows or Mac."""

import json
import math
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit


ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "ios" / "SuzhouWalk"
PROJECT = APP.with_suffix(".xcodeproj") / "project.pbxproj"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def fields(record, keys, where):
    require(isinstance(record, dict), f"{where}: expected object")
    for key in keys.split():
        value = record.get(key)
        require(isinstance(value, str) and value.strip(), f"{where}: missing text {key}")


def source(record, key, where):
    fields(record, key, where)
    url = urlsplit(record[key])
    require(url.scheme in {"https", "http"} and url.hostname, f"{where}: invalid {key}")


def records(owner, key, where):
    value = owner.get(key)
    require(isinstance(value, list), f"{where}: expected array {key}")
    return value


def unique(seen, value, where):
    require(value not in seen, f"{where}: duplicate {value}")
    seen.add(value)


def check_catalog(places, periods):
    require(isinstance(places, list) and places, "places.json: empty or invalid catalog")
    place_ids, encounter_ids = set(), set()
    story_count = 0
    for index, place in enumerate(places):
        fields(place, "id name district question fieldNote", f"places[{index}]")
        site = place["id"]
        unique(place_ids, site, "places")
        for key, limit in [("latitude", 90), ("longitude", 180)]:
            coord = place.get(key)
            require(type(coord) in (int, float) and math.isfinite(coord) and abs(coord) <= limit,
                    f"{site}: invalid {key}")
        source(place, "historySource", site)
        covered = set()
        stories = records(place, "stories", site)
        require(stories, f"{site}: no historical stories")
        for story in stories:
            fields(story, "period label headline account", site)
            require(story["period"] in periods, f"{site}: unknown period {story['period']}")
            unique(covered, story["period"], site)
            source(story, "source", site)
        story_count += len(stories)
        works = records(place, "works", site)
        if works or place.get("literarySource") is not None:
            source(place, "literarySource", site)
        for work in works:
            fields(work, "author era title excerpt relation context", site)
            require(work["era"] in covered, f"{site}: work has no period story")
        encounter = place.get("encounter")
        if encounter is None:
            continue
        fields(encounter, "id period title scene prompt historicalNote", site)
        unique(encounter_ids, encounter["id"], "encounters")
        require(encounter["period"] in covered, f"{site}: encounter has no period story")
        source(encounter, "source", site)
        choices = records(encounter, "choices", site)
        require(len(choices) >= 2, f"{site}: encounter needs two branches")
        ids = set()
        for choice in choices:
            fields(choice, "id label outcome", site)
            unique(ids, choice["id"], f"{site} choices")
    return len(place_ids), story_count, len(encounter_ids)


def check_target():
    # This project uses explicit PBX file references and build phases.
    project = re.sub(r"/\*.*?\*/", "", PROJECT.read_text(encoding="utf-8"), flags=re.S)
    blocks = dict(re.findall(r"^\t\t([A-F0-9]{24})\s*=\s*\{(.*?)^\t\t\};", project, re.M | re.S))
    for phase, expected in [
        ("Sources", {p.name for p in APP.glob("*.swift")}),
        ("Resources", {"places.json", "Assets.xcassets"}),
    ]:
        block, = [v for v in blocks.values() if f"isa = PBX{phase}BuildPhase;" in v]
        match = re.search(r"files\s*=\s*\((.*?)\);", block, re.S)
        require(match, f"{phase}: no file list")
        paths = []
        for build_id in re.findall(r"[A-F0-9]{24}", match.group(1)):
            ref = re.search(r"fileRef\s*=\s*([A-F0-9]{24})\s*;", blocks[build_id])
            require(ref, f"Invalid build file {build_id}")
            path = re.search(r"path\s*=\s*([^;]+);", blocks[ref.group(1)])
            require(path, f"Invalid file reference {ref.group(1)}")
            paths.append(path.group(1).strip('"'))
        require(sorted(paths) == sorted(expected), f"{phase}: expected {sorted(expected)}, found {paths}")
        require(all((APP / path).exists() for path in paths), f"{phase}: file missing on disk")


def check_assets():
    assets = APP / "Assets.xcassets"
    home = (APP / "WalkHome.swift").read_text(encoding="utf-8")
    for name in re.findall(r'mapPlate\(asset: "([^"]+)"', home):
        require((assets / f"{name}.imageset" / "Contents.json").is_file(), f"Missing map {name}")
    for manifest in assets.rglob("Contents.json"):
        catalog = read_json(manifest)
        for entry in catalog.get("images", []) + catalog.get("data", []):
            if "filename" in entry:
                path = manifest.parent / entry["filename"]
                require(path.is_file() and path.stat().st_size > 0, f"Missing asset {path.name}")


def check_map():
    features = read_json(APP / "Assets.xcassets/GusuStreets.dataset/streets.json")
    kinds = set()
    for kind, name, coordinates in features:
        require(isinstance(name, str) and len(coordinates) >= 2, f"Invalid feature: {name}")
        require(all(len(pair) == 2 and -180 <= pair[0] <= 180 and -90 <= pair[1] <= 90
                    for pair in coordinates), f"Invalid coordinates: {name}")
        kinds.add(kind)
    require({"building", "water", "park", "residential"} <= kinds, "Incomplete map geometry")
    project = PROJECT.read_text(encoding="utf-8")
    for settings in re.findall(r"buildSettings = \{(.*?)\};", project, re.S):
        if "GENERATE_INFOPLIST_FILE = YES" in settings:
            require("INFOPLIST_KEY_NSLocationWhenInUseUsageDescription" in settings, "Missing location purpose")
    preview = (ROOT / "previews/city-map.html").read_text(encoding="utf-8")
    for key, expected in [("geodata", features), ("place-data", read_json(APP / "places.json")),
                          ("route-data", read_json(APP / "Assets.xcassets/GusuRoutes.dataset/routes.json"))]:
        snapshot = re.search(fr'<script id="{key}" type="application/json">(.*?)</script>', preview, re.S)
        require(snapshot and json.loads(snapshot.group(1)) == expected, f"Update desktop preview: {key}")
    print(f"Map data OK: {len(features)} features; preview and location configuration checked")


def check_suggestions(places):
    known = {place["id"] for place in places}
    suggestions = read_json(APP / "Assets.xcassets/GusuRoutes.dataset/routes.json")
    require(suggestions, "No themed routes found")
    for route in suggestions:
        fields(route, "name", "themed route")
        ids = records(route, "ids", route["name"])
        require(len(ids) >= 2 and len(ids) == len(set(ids)) and set(ids) <= known,
                f"{route['name']}: missing or duplicate place in suggested route")
    print(f"Themed routes OK: {len(suggestions)} valid routes with matching preview stops")


def main():
    model = (APP / "Place.swift").read_text(encoding="utf-8")
    periods = set(re.findall(r'^\s*case (?!all\b)\w+ = "([^"]+)"', model, re.M))
    places = read_json(APP / "places.json")
    counts = check_catalog(places, periods)
    print("Catalog OK: {} places, {} period stories, {} encounters".format(*counts))
    check_target()
    print("Xcode target file lists OK")
    check_assets()
    print("Bundled asset references OK")
    check_map()
    check_suggestions(places)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError) as error:
        print(f"Check failed: {error}", file=sys.stderr)
        sys.exit(1)
