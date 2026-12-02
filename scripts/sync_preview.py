"""Copy the native app's map and place data into the self-contained Windows preview."""

import json
import re
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "ios/SuzhouWalk"
PREVIEW = ROOT / "previews/city-map.html"


def main():
    html = PREVIEW.read_text(encoding="utf-8")
    sources = {"geodata": APP / "Assets.xcassets/GusuStreets.dataset/streets.json",
               "place-data": APP / "places.json",
               "route-data": APP / "Assets.xcassets/GusuRoutes.dataset/routes.json"}
    for element, path in sources.items():
        tag = f'<script id="{element}" type="application/json">'
        payload = json.dumps(json.loads(path.read_text(encoding="utf-8")), ensure_ascii=False,
                             separators=(",", ":")).replace("<", "\\u003c")
        html, count = re.subn(re.escape(tag) + ".*?</script>", lambda _: tag + payload + "</script>",
                              html, flags=re.S)
        if count != 1:
            raise ValueError(f"Expected one preview element: {element}")
    PREVIEW.write_text(html, encoding="utf-8")


if __name__ == "__main__":
    main()
