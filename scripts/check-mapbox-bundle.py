"""Fail without printing the contents of a credential-bearing product or diagnostic."""
from pathlib import Path
import re
import sys

product = Path(sys.argv[1])
if not product.is_dir() or not (product / "Contents/Info.plist").is_file():
    raise SystemExit("Expected a signed FIT Preview app bundle")

token = re.compile(rb"(?:pk|sk)\.[a-zA-Z0-9_-]{16,}\.[a-zA-Z0-9_-]{8,}")
files = [item for item in product.rglob("*") if item.is_file()]
for item in files:
    payload = item.read_bytes()
    if item.name in {"MapLibreConfiguration.json", "MapLibre.local.json"} or token.search(payload):
        raise SystemExit("Mapbox credential or local configuration detected in product")
    if "--release" in sys.argv and b"--import-development-mapbox" in payload:
        raise SystemExit("Debug importer detected in Release")
print(f"Inspected {len(files)} bundled files for Mapbox credentials and local configuration.")
