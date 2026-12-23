# How Hex Crawl works

The numbers are drawn over the map. They are not labels and not part of the map:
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

## The settings

They belong to a map and are kept in `<map name>.hex-crawl.json` beside it, written when
you save the map. A map that never had numbers gets no file. Saving under a new name
writes a new file. The file is written whole to a second one and then swapped. One
that can't be read is never overwritten: it is kept as `.unreadable`. Other parts of the
file than the numbers' settings are kept as they are.

Wonderdraft's own backups don't include it.

## Pictures that come out wrong

Two things spoil a picture while Wonderdraft exports it, with or without this mod. If
its window is hidden, the same part of the map is repeated all over the picture. If you
scroll over the map with a trackpad, a part of the picture is shifted. Export again with
the window in view, and leave the map alone until it is done.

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
- 4096 x 4096 maps with 1,202 and 4,773 numbers: 0 to 7 ms more per frame, on a map
  that took about 30 ms without. With 19,018 numbers: 8 to 23 ms more with the whole
  map in view.

Untested:

- Windows and Linux.
- The panel with a mouse in someone's hand: the checks set it from code, and with simulated
  clicks, drags and keys.
