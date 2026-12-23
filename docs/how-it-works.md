# How Hex Crawl works

The numbers and the player map's cover are drawn over the map. They are not part of it:
nothing is added to it, to its undo history or to its file.

## Which cells

The mod works out the middle of each cell from the grid's shape, size and offset and
the map's size, and looks at those once a frame. When one changes, the numbers are
made again. Cells count from the chosen corner. A cell whose middle is off the map has
no number.

In a hex grid every other line of hexes is half a hex further on. Columns of flat hexes,
and rows of pointed ones, each count their own hexes, so neighbouring lines can have
one more or one fewer.

`0101` has at least two digits for the column and two for the row, and more when the map
needs them, so all numbers are equally long.

## Where in the cell

All numbers have the same size, set by the cell's. Top and bottom are as near the edge
as the longest number fits. If a number would be wider than its cell, all are made
smaller. In a cell cut off by the map's edge, the number is moved, or made smaller,
to stay on the map and in its cell.

## Drawing

The numbers are over symbols and under labels, whichever **Layer** the grid is set to.
They are hidden and exported with the grid. Each letter in use is drawn once to a small
picture, and the numbers are put together from that, so thousands cost little. With more
than 2,000 cells, a change shows when you stop changing it.

## The player map

**Export player map...** first covers every cell that isn't explored, in one color that is not
see-through. Only when that is on the screen does Wonderdraft's export window open, and the
cover stays until the export is over, or, if you cancel, until you next move the mouse over
Wonderdraft or press a key. So the picture is made from what you see behind the window.

The cover lies on the map itself, over all layers, and doesn't depend on the grid being shown.
It counts every cell that has any part on the map, also those with their middle off it, so
nothing is left over at the edge. Each covered cell is one pixel larger on all sides.

When in doubt, a cell is hidden. Explored cells are kept with the grid they were marked in: its
shape, size, offset and the map's size. In any other grid they count for nothing. When the
map's size changes, or you make a map from a part of it, they are deleted, because the map may have moved under its grid. The mod
can't notice a map that was made larger or smaller and back again while the mod was off:
mark such a map again. If the grid changes while the export window is open, the cover follows it, and with no grid left
all is covered.

While you mark, Wonderdraft's tool is put away, and clicks on the map go to the marking.
Scrolling, zooming and moving the map with the space bar work as always. When you stop, the
tool from before is picked again.

## The settings

They, and the explored cells, belong to a map and are kept in `<map name>.hex-crawl.json`
beside it, written when you save the map. A map that never had either gets no file. Saving under a new name
writes a new file. The file is written whole to a second one and then swapped. One
that can't be read is never overwritten: it is kept as `.unreadable`. Other parts of the
file than these are kept as they are.

Wonderdraft's own backups don't include it.

## Pictures that come out wrong

Two things spoil a picture while Wonderdraft exports it, with or without this mod. If
its window is hidden, the same part of the map is repeated all over the picture, or it is
filled with random dots. If you scroll over the map with a trackpad, a part of the picture is
shifted. Export again with the window in view, and leave the map alone until it is done. After a player map that was
exported with the window hidden, the panel says not to share it. The mod then has the map
drawn all the same, so that the cover is in the picture, but don't rely on that: look at it, or
better export again.

## What was checked, and what wasn't

Checked live with Wonderdraft 1.1.8.2 on macOS:

- Flat hexes, pointed hexes and squares, in exported pictures: the middle of every cell
  against the drawn lines, and a quarter of the numbers, placed in the middle, against
  those. After changing the grid's size and offset, and after enlarging, scaling and
  cropping the map.
- Exports at normal and double size.
- Undo and redo of other work, saving and reopening, a second map in one session,
  reloading the assets, and settings remembered after a restart.
- A map with numbers, opened and saved again without the mod.
- Wonderdraft's automatic backup, with numbers on.
- UVTT Export 0.1.1 on the same map: its export and Wonderdraft's own, with numbers on
  and off.
- The same export 114 times with nothing disturbing it, with numbers on, off and
  without the mod, 40 of them with slowed-down frames: always the same picture, once
  with a few pixels a shade off.
- Player maps with flat hexes, pointed hexes and squares, of a map with symbols, labels, a
  frame, color filters and numbers: every pixel of the picture against the cell it is in. No
  pixel of a hidden cell shows anything but the cover, and explored cells look as in the full
  map. In double size and in a `.dd2vtt` file, with the grid drawn and not, every second or
  third pixel in each direction.
- The grid moved or taken away, the map made larger and back, and a map made from a part of
  it: nothing but the cover.
- A player map exported with the window hidden: the same picture as with it in view, and no
  hidden cell in a `.dd2vtt`. While scrolling: parts are shifted, but no hidden cell shows.
- A player map saved by hand, with the system's own window for the file's name.
- A full export with cells marked, also while marking: the same picture as before.
- Explored cells saved, opened and saved by version 0.1.0, and opened again: all there.
- Marking with every tool in hand before it: the tool comes back, and nothing is painted.
- 4096 x 4096 maps with 1,202 and 4,773 numbers: 0 to 7 ms more per frame, on a map
  that took about 30 ms without. With 19,018 numbers: 8 to 23 ms more with the whole
  map in view.

Untested:

- Linux.
- Windows, apart from a short try on Windows 11: numbering, three of the four number
  styles, size and outline, marking explored hexes, and exporting player maps as PNG in normal and double
  size.
- The panel with a mouse in someone's hand: the checks set it from code, and with simulated
  clicks, drags and keys.
