# The garden

`jardin.js` paints Freno's art on a canvas. The result, as HEIC, is in `Resources/Jardin`.

- `jardin(flowers, false, 1, true)`: the menu scene (760×1080), stems only. One per light: `menu-dia`, `menu-tarde` and `menu-noche` (day, dusk, night).
- `jardin(flowers, true)`: the background of the pause (1728×1080), stems only. One per light: `pausa-dia`, `pausa-tarde` and `pausa-noche`.
- `suelta(kind, light)`: a flower or a bud on transparent: `flor-*`. The app places them over the stems.
- `pajaro(color)` and `sombrero(which)`: the loose bird and its hats, in the same 520×420 box: `pajaro-*` and `gorro-*`. Painted by day; the app tints them for dusk and night (`Garden.dressed`).
- `borde(which)`: the burst over the edges on the way in: `borde-*`.
- `icono()`: the app icon. `iconutil` turns it into `Resources/AppIcon.icns`.

The app draws the bird's eyes (`Garden.swift`), except in the icon. The places of the ten flowers are in `jardin.js` and in `Garden.Bed`: if you change one, change the other.
