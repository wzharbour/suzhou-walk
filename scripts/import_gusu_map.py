"""Build the app's compact vector layer from OSM API .osm extracts in a directory."""

import collections
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
WEST, SOUTH, EAST, NORTH = 120.565, 31.282, 120.643, 31.352


def classify(tags, closed):
    if closed:
        if tags.get("natural") == "water" or tags.get("waterway") == "riverbank":
            return "water"
        if tags.get("leisure") in {"garden", "park"} or tags.get("landuse") in {"grass", "forest"}:
            return "park"
        if tags.get("building") not in (None, "no"):
            return "building"
    if tags.get("waterway") in {"canal", "river", "stream"}:
        return "channel"
    road = tags.get("highway", "")
    if road in {"trunk", "primary", "secondary", "tertiary", "residential", "unclassified",
                "living_street", "pedestrian", "service", "footway", "cycleway", "path", "steps"}:
        return "bridge" if tags.get("bridge") not in (None, "no") else road


def main(directory):
    nodes, ways = {}, {}
    for path in sorted(Path(directory).glob("*.osm")):
        tree = ET.parse(path)
        for node in tree.findall("node"):
            nodes[node.get("id")] = (round(float(node.get("lon")), 6), round(float(node.get("lat")), 6))
        for way in tree.findall("way"):
            refs = [n.get("ref") for n in way.findall("nd")]
            if len(refs) < 2:
                continue
            tags = {t.get("k"): t.get("v") for t in way.findall("tag")}
            kind = classify(tags, refs[0] == refs[-1])
            if kind:
                ways[int(way.get("id"))] = (kind, tags.get("name", ""), refs)
    output = []
    for _, (kind, name, refs) in sorted(ways.items()):
        points = [nodes[r] for r in refs]
        if any(WEST <= lon <= EAST and SOUTH <= lat <= NORTH for lon, lat in points):
            output.append([kind, name, points])
    if not output:
        raise ValueError("No mapped features in input")
    dest = ROOT / "ios/SuzhouWalk/Assets.xcassets/GusuStreets.dataset/streets.json"
    dest.write_text(json.dumps(output, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(len(output), collections.Counter(row[0] for row in output))


if __name__ == "__main__":
    main(sys.argv[1])
