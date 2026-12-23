# Changelog

## 0.2.0 - 2026-12-23

### Added

- Player maps: mark the hexes or squares the party has explored, and export a picture that
  covers all others. Off until you switch it on. Wonderdraft's own export stays the full map.

### Fixed

- Numbers were not saved if you saved at the moment Wonderdraft was about to make a backup.
- If the file beside the map can't be written, the map counts as not saved, so Wonderdraft asks
  before it closes.
- A file beside the map with impossible numbers or of a giant size is not used, and saving never
  writes through a link.

## 0.1.0 - 2026-12-23

### Added

- Numbers on a map's hexes, flat or pointed, and on squares, in exports too. Off
  until you switch them on.
- Styles `0101`, `01.01`, `A1` and `1, 2, 3`, from any corner and any first number.
- Place in the cell, size, color and outline.
