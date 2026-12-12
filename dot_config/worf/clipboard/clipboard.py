#!/usr/bin/env python3
"""Show cliphist entries in Worf, with temporary previews for images."""
import re
import subprocess
import sys
import tempfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

WORF = str(Path.home() / ".local/bin/worf")
STYLE = str(Path.home() / ".config/worf/clipboard.css")
IMAGE = re.compile(r"^\[\[ binary data .* (png|jpeg|gif|bmp|tiff) (\d+x\d+) \]\]$", re.I)
MIME = {"png": "image/png", "jpeg": "image/jpeg", "gif": "image/gif",
        "bmp": "image/bmp", "tiff": "image/tiff"}
CLEAR = "󰃢   Clear All History"


def notify(message):
    subprocess.run(["notify-send", "Clipboard", message], check=False)


def thumbnail(item, directory):
    """Write a small preview, leaving the original clipboard entry untouched."""
    record, item_id, _preview, _image = item
    try:
        decoded = subprocess.run(["cliphist", "decode"], input=(record + "\n").encode(),
                                 stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                 timeout=15, check=True)
        image = subprocess.run(
            ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-i", "pipe:0",
             "-frames:v", "1", "-vf", "scale=64:60:force_original_aspect_ratio=decrease",
             "-f", "image2pipe", "-vcodec", "png", "pipe:1"],
            input=decoded.stdout, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
            timeout=15, check=True)
        if not image.stdout:
            return None
        path = Path(directory) / f"{item_id}.png"
        path.write_bytes(image.stdout)
        return str(path)
    except (OSError, subprocess.SubprocessError):
        return None


def menu(labels, prompt):
    command = [WORF, "--show", "dmenu", "--style", STYLE, "--prompt", prompt,
               "--height", "65%", "--dynamic-lines", "true",
               "--dynamic-lines-limit", "true", "--image-size", "64"]
    result = subprocess.run(command, input="\n".join(labels) + "\n", text=True,
                            stdout=subprocess.PIPE, check=False)
    return result.stdout.rstrip("\n") if result.returncode == 0 else ""


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else "paste"
    try:
        listing = subprocess.run(["cliphist", "list"], stdout=subprocess.PIPE,
                                 stderr=subprocess.PIPE, check=True).stdout.decode("utf-8", "replace")
        records = []
        for line in listing.splitlines():
            item_id, sep, preview = line.partition("\t")
            if sep and item_id.isdigit():
                records.append((line, item_id, preview, IMAGE.fullmatch(preview)))
        if not records:
            notify("History is empty")
            return 0

        with tempfile.TemporaryDirectory(prefix="worf-clipboard-") as directory:
            images = [item for item in records if item[3]]
            with ThreadPoolExecutor(max_workers=4) as pool:
                previews = dict(zip((item[1] for item in images),
                                    pool.map(lambda item: thumbnail(item, directory), images)))

            def display_label(item):
                _record, _item_id, preview, image = item
                return (f"Image · {image.group(1).upper()} · {image.group(2)}"
                        if image else preview)

            duplicates = Counter(display_label(item) for item in records)
            choices = {}
            if action == "delete":
                choices[CLEAR] = None
            for item in records:
                record, item_id, _preview, image = item
                label = display_label(item)
                if duplicates[label] > 1:
                    label += f" · #{item_id}"
                thumb = previews.get(item_id)
                # Prefix plain entries invisibly so clipboard text starting with
                # "img:" or "text:" is not interpreted as Worf markup.
                entry = f"img:{thumb}:text:{label}" if thumb else f"\u200b{label}"
                choices[entry] = (record, MIME[image.group(1).lower()] if image else None)

            selected = menu(list(choices), "Delete from Clipboard" if action == "delete" else "Clipboard")
            if not selected or selected not in choices:
                return 0
            if choices[selected] is None:
                if menu(["Yes", "No"], "Wipe all history?") == "Yes":
                    subprocess.run(["cliphist", "wipe"], check=True)
                    notify("History cleared")
                return 0

            record, mime = choices[selected]
            if action == "delete":
                subprocess.run(["cliphist", "delete"], input=(record + "\n").encode(), check=True)
                notify("Item deleted")
            else:
                data = subprocess.run(["cliphist", "decode"], input=(record + "\n").encode(),
                                      stdout=subprocess.PIPE, check=True).stdout
                command = ["wl-copy"] + (["--type", mime] if mime else [])
                subprocess.run(command, input=data, check=True)
    except (OSError, subprocess.SubprocessError):
        notify("Could not open clipboard history")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
