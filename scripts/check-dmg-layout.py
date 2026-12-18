"""Check the Finder settings stored by dmgbuild on a mounted disk image."""

from pathlib import Path
import sys

from ds_store import DSStore


def verify(root):
    visible = {p.name for p in root.iterdir() if not p.name.startswith(".")}
    if visible != {"Applications", "FIT Preview.app"}:
        raise ValueError(f"Unexpected Finder items: {visible}")
    with DSStore.open(str(root / ".DS_Store"), "r") as settings:
        bounds = settings["."]["bwsp"]["WindowBounds"]
        icons = settings["."]["icvp"]
        if not bounds.endswith("{640, 240}}") or icons["iconSize"] != 128:
            raise ValueError(f"Unexpected Finder window dimensions: {bounds}")
        if icons["backgroundType"] != 2 or not icons.get("backgroundImageAlias"):
            raise ValueError("The Finder window needs the drag arrow")
        for name, x in (("FIT Preview.app", 145), ("Applications", 495)):
            if tuple(settings[name]["Iloc"])[:2] != (x, 116):
                raise ValueError(f"Incorrect position for {name}")
    print("Verified Finder window, drag arrow and icon locations.")


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
