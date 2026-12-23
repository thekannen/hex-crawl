# Hex Crawl

[![Listed on Cartouche](https://raw.githubusercontent.com/thekannen/cartouche-mods/main/badge.svg)](https://github.com/thekannen/cartouche-mods)

Numbers the hexes or squares of your map's grid. A mod for Wonderdraft, loaded by
[Cartouche](https://github.com/thekannen/cartouche), a free mod manager.

Hex Crawl is free and unofficial. It is not made, sponsored or endorsed by
the makers of Wonderdraft.

![The same map twice: hexes over a small forest. On the right, each hex has a number, such as 0504.](docs/images/numbers.png)

The same map with the switch off (left) and on (right).

For hex crawls and other games where the party explores hex by hex: your notes
say "0504: ruined tower", and so does the map.

## Install

1. Install Cartouche.
2. In Cartouche, open **Browse**, find **Hex Crawl** and install it. Or download
   the ZIP from this repository's latest release and unpack it into Cartouche's
   mods folder.
3. Turn it on and start Wonderdraft.

## Use

1. Give your map a grid with Wonderdraft's Grid tool: flat hexes, pointed hexes or
   squares.
2. Open **Hex Crawl** from the **Mods** menu and turn on **Number the grid**.

![The Hex Crawl panel: a switch, then Style, Start at, First column and First row under Numbers, and Place in cell, Size, Color and Outline under Look.](docs/images/panel.png)

Numbers:

- **Style**: `0101` and `01.01` are the column, then the row. `A1` has a letter for
  the column. `1, 2, 3` counts along each row in turn.
- **Start at**: the corner of the map with the first number.
- **First column** and **First row**: where the numbers begin, for a map that carries
  on from another. With `1, 2, 3` there is one **First number**.

Look: the **Place in cell** (top, middle or bottom), **Size**, **Color** and an
**Outline** that keeps numbers readable on dark and light ground.

The numbers follow the grid when you change it or resize the map, and they are in
the images you export. To remove them, turn the switch off.

Good to know:

- Save the map to keep its numbers. The settings go into a small file beside it,
  `<map name>.hex-crawl.json`. Move or copy that file along with the map.
- Your map file isn't changed by the numbers. Without the mod it opens as usual, just
  without them.
- Numbers aren't labels: you can't move or edit a single one. Your labels are drawn
  over them.
- Hiding the grid hides its numbers. The grid's **Layer** setting moves only its lines:
  the numbers stay over symbols.
- A cell cut off by the map's edge gets a number only if its middle is on the map.
- Resizing or cropping a map can change which cell comes first, and so the numbers.
- Changing these settings isn't part of undo.
- While Wonderdraft exports a picture, keep its window in view and don't scroll over
  the map. Otherwise parts of the picture can be shifted or repeated, with or without
  this mod.
- In a `.dd2vtt` file from [UVTT Export](https://github.com/thekannen/uvtt-export), the
  numbers are part of the picture when **Draw the map's grid** is ticked there, and left
  out when it isn't. That export trims the picture to the first grid lines, so a number
  at the edge can be cut.
- A new map starts without numbers, with the look you used last.
- More than about 20,000 cells aren't numbered.

Help and more detail: [Hex Crawl docs](https://knownframe.com/hex-crawl/docs/).

## What it touches

No network and no accounts. It writes one small file beside each map you number, when
you save that map, and remembers the last look in the mod's own data folder. How it
works: [docs/how-it-works.md](docs/how-it-works.md).

## Supported versions

Wonderdraft 1.1.8.2. Tested on macOS only; Windows and Linux are untested.

## Develop

Tests run in stock Godot 3.0.6 and Python 3: set `GODOT` to its path, then
`python tools/test.py` and `python tools/check_gdscript.py`.

## License

MIT. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
