# Wanlong offline map

[Wanlong.geojson](Resources/Wanlong.geojson) is a derived database available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/). © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), via [OpenSkiMap](https://openskimap.org/) and [OpenSkiStats](https://github.com/dhimmel/openskistats). The short synthetic [GPX fixture](Examples/Wanlong.gpx) uses the same map source and attribution.

## Snapshot and transformations

- [Pinned OpenSkiStats data commit](https://github.com/dhimmel/openskistats/tree/7ccb7a1f790fb65f6f68311db3d009a10cb3118e), area ID `328e480e30beb0cedb77ff214d91fd7ffeab73e8`, [Wanlong resort boundary](https://www.openstreetmap.org/way/533578599).
- 35 run segments and nine lift lines, including a magic carpet, with 536 coordinate triples. A named run may be split into several segments. Unnamed lines are drawn without guessed labels. "Operating" is a dataset filter and gives no live status.
- The export retains feature IDs, original source links, Chinese labels when available, trail grades or lift types, and coordinates in longitude, latitude, elevation order. Endpoints are ordered uphill for lifts and downhill for runs. Station circles are inferred endpoints.
- GPS and map coordinates share a local east/north plane centered at 40.96° N, 115.39° E. The screen is rotated with bearing 120° up. No online basemap, coordinate offset or automatic snapping is applied. Field alignment in China is unverified.
- The contour art on the home screen is decorative. The interactive map uses line geometry. The illustrative terrain and trees in the concept image are not surveyed data.

## Rebuild

The app already includes the extract. To reproduce it from the project root with Python and DuckDB installed, use a temporary directory outside the checkout. The tool verifies the two source hashes before writing.

```sh
map_dir=$(mktemp -d)
source_url=https://raw.githubusercontent.com/dhimmel/openskistats/7ccb7a1f790fb65f6f68311db3d009a10cb3118e
curl -fL "$source_url/runs.parquet" -o "$map_dir/runs.parquet"
curl -fL "$source_url/lifts.parquet" -o "$map_dir/lifts.parquet"
python3 Tools/extract_map.py "$map_dir"
swift test
```

To validate in the field, compare each marked endpoint with GPS fixes taken at the corresponding station. Note horizontal accuracy and repeated offset in metres. Check a second lift and one trail crossing to distinguish local geometry errors from a consistent shift. Recheck any disputed route against its source links and resort signage.
