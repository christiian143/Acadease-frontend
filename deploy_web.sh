
#!/bin/bash

set -e

echo "Building Acadease PWA..."

flutter build web --release

echo "Setting Acadease build version..."

python3 - <<'PY'
import json
from pathlib import Path

build = Path("build/web")

data = json.loads(
    (build / "version.json").read_text()
)

version = f"{data['version']}+{data['build_number']}"

index = build / "index.html"

html = index.read_text()

if "BUILD_VERSION" not in html:
    raise RuntimeError("Missing build version placeholder")

index.write_text(
    html.replace("BUILD_VERSION", version)
)

print(f"Acadease version: {version}")
PY

echo "Deploying Acadease..."

firebase deploy --only hosting

echo "Acadease deployment complete!"
