# Hex Crawl

[![Listed on Cartouche](https://raw.githubusercontent.com/thekannen/cartouche-mods/main/badge.svg)](https://github.com/thekannen/cartouche-mods)

Numbers the hexes or squares of your map's grid, and exports a map for your players
that shows only the ones they have explored. A mod for Wonderdraft, loaded by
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

![The Hex Crawl panel: a switch, then Style, Start at, First column and First row under Numbers, and Place in cell, Size, Color and Outline under Look, and the player map's buttons.](docs/images/panel.png)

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

### A map for your players

![The same map twice. On the left all of it. On the right only a trail of twelve hexes shows, and all else is black.](docs/images/player-map.png)

The full export (left) and the player map (right).

1. Under **Player map**, turn on **Track explored cells**.
2. Press **Reveal**, then click or drag over the map. **Hide** does the opposite, and
   **Reveal all** and **Hide all** do it for the whole map. While you mark, cells that are
   still hidden look a little darker. Pick any of Wonderdraft's tools to stop.
3. Press **Export player map...**. The map behind the window now looks as your players will
   see it, and the window's title says **player map**. Choose OK and save the picture.

Wonderdraft's own **Export** always gives the full map, and with tracking on its window says
**full map**. While you edit, you always see everything.

- A hidden cell is covered as a whole, whatever is on it: symbols, labels, numbers, lines,
  the frame. What reaches from it into an explored cell can be seen there: the top of a
  mountain, half of a name. Look at the picture before you share it.
- It works with numbers on or off, for pictures in normal and double size, and for
  **Universal VTT** from [UVTT Export](https://github.com/thekannen/uvtt-export), also when the
  grid isn't drawn there. **Multiplane** and **Heightmap** can't be covered, so you can't choose
  them for a player map.
- If you change the grid, all cells count as hidden. They come back with the old grid, unless
  you mark new ones. If you change the size of the map, they are forgotten: mark them again.
- Without a grid, or with more than about 20,000 cells, there is no player map, and the panel
  says so.
- Marking isn't part of undo. After a **Hide all** by mistake, open the map again without
  saving: that brings back what was explored when you last saved.
- Keep Wonderdraft's window in view during the export. If it was hidden, the panel tells you
  not to share the picture. Export it again.

Good to know:

- Save the map to keep its numbers and explored cells. They go into a small file beside it,
  `<map name>.hex-crawl.json`. Move or copy that file along with the map.
- Your map file isn't changed by any of this. Without the mod it opens as usual.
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

No network and no accounts. It writes one small file beside each map you use it on, when
you save that map, and remembers the last look in the mod's own data folder. How it
works: [docs/how-it-works.md](docs/how-it-works.md).

## Supported versions

Wonderdraft 1.1.8.2. Tested on macOS. Numbering, marking explored hexes and
exporting player maps were also tried on Windows 11. Linux is untested.

## Develop

Tests run in stock Godot 3.0.6 and Python 3: set `GODOT` to its path, then
`python tools/test.py` and `python tools/check_gdscript.py`.

## License

MIT. See [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md).
