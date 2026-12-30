"""Rebuild the bundled map from two local OpenSkiStats Parquet tables (see MAP.md)."""
import hashlib
import json
import re
import sys
from pathlib import Path

import duckdb

AREA = "328e480e30beb0cedb77ff214d91fd7ffeab73e8"
HASHES = {
    "runs": "0e6b0853d8f884f858ed5221097aff6540d93078c0637088f64228a6e51ddf17",
    "lifts": "e6951b668c65b23c28b4bab9237fa394cdffa75100924635ec052e3b47e8426f",
}


def collect(folder, kind):
    table = kind + "s"
    path = folder / f"{table}.parquet"
    if hashlib.sha256(path.read_bytes()).hexdigest() != HASHES[table]:
        raise ValueError(f"Unexpected {table} snapshot. See MAP.md.")
    coords = "lift_coordinates" if kind == "lift" else "run_coordinates_clean"
    grade = "lift_type" if kind == "lift" else "run_difficulty"
    rows = duckdb.execute(f"""
        SELECT {kind}_id, {kind}_name, {kind}_sources, {grade}, {coords}
        FROM read_parquet(?)
        WHERE list_contains(ski_area_ids, ?) AND {kind}_status = 'operating'
        ORDER BY {kind}_id
    """, [str(path), AREA]).fetchall()
    for key, name, sources, category, points in rows:
        line = [[p["longitude"], p["latitude"], p["elevation"]] for p in points]
        if (line[0][2] > line[-1][2]) == (kind == "lift"):
            line.reverse()
        label = re.sub(r"^\d+\s+", "", (name or "").split(",")[0])
        yield {
            "type": "Feature", "id": key,
            "properties": {"kind": kind, "name": label, "category": category,
                           "sources": sources},
            "geometry": {"type": "LineString", "coordinates": line},
        }


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    features = [item for kind in ("run", "lift") for item in collect(folder, kind)]
    output = Path(__file__).resolve().parents[1] / "Resources/Wanlong.geojson"
    output.parent.mkdir(exist_ok=True)
    lines = [json.dumps(f, ensure_ascii=False, allow_nan=False) for f in features]
    output.write_text('{"type":"FeatureCollection","features":[\n' +
                      ',\n'.join(lines) + '\n]}\n', encoding="utf-8")
    print(f"Wrote {len(features)} features to {output}")
