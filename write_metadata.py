
"""
Writes data/metadata.json describing every csv under data/:
source, size, row count, sha256 hash and the file's last-modified time.

Raw files were downloaded manually, so their last-modified time is used
as the fetch date. Run this after any step that creates or changes data.
"""

#%%
import csv
import glob
import hashlib
import json
import os
from datetime import datetime, timezone

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(BASE_DIR, "data")
META_PATH = os.path.join(DATA_DIR, "metadata.json")
SOURCE = "Hockey-Reference.com (manual download)"

#%%
def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()

def count_rows(path):
    with open(path, newline="", encoding="utf-8") as f:
        return sum(1 for _ in csv.reader(f)) - 1  # minus header

def describe(path):
    stat = os.stat(path)
    return {
        "path": os.path.relpath(path, DATA_DIR),
        "bytes": stat.st_size,
        "rows": count_rows(path),
        "sha256": sha256(path),
        "modified_utc": datetime.fromtimestamp(stat.st_mtime, timezone.utc).isoformat(timespec="seconds"),
    }

#%%
def main():
    files = sorted(glob.glob(os.path.join(DATA_DIR, "**", "*.csv"), recursive=True))
    meta = {
        "source": SOURCE,
        "generated_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "files": [describe(f) for f in files],
    }
    with open(META_PATH, "w") as f:
        json.dump(meta, f, indent=2)
    print(f"Wrote {len(files)} entries to {META_PATH}")

#%%
if __name__ == "__main__":
    main()
