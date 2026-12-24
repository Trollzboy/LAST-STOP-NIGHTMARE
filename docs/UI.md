# The interface

Everything a player sees and presses is built in code: `src/client/UI` holds the shared parts, `src/client/Controllers` the screens. This page is the audit it started from, the design system, and how it is checked.

## The audit

I played the real game to 21 screens on five device sizes and measured every text and button. That gives a list of faults, by fixed rules (`tests/uichecks.luau`).

| | Old | New |
|---|---|---|
| Faults on 19 screens, five devices | 810 | 0 |
| Under something else | 357 | 0 |
| Text below 12 pixels | 320 | 0 |
| Outside the screen or its own box | 83 | 0 |
| Too little contrast | 50 | 0 |
| Smallest text on a phone | 10.5 px | 12.0 px |

Results and Ending are left out of the old count. The measurement opens them in the middle of a shift, which made the old ones look worse than they were in the game. The new ones have no faults either.

What was wrong, in words:

- **No order of importance.** Nearly every button had the same size and weight, and amber meant four different things.
- **Panels in the middle.** The lobby hid the station, and its lowest buttons were cut off on a phone.
- **Things on top of each other** on phones: the crew list under the register, messages under the clock.
- **Windows without a background**, so two could be read through each other.
- **Empty space at the top**, because everything started below Roblox's own buttons.
- **No states.** A button you could not afford looked the same as one you could.

## The idea

A night shift at an old gas station: ink-dark panels, cream print, sodium-lamp amber, and the red and cream stripe of the canopy. The Handbook and the pages are paper.

1. **The world is the picture.** Panels stay at the edges, and the middle is only used when something wants all your attention.
2. **Amber is the one thing to do next**, and the clock. Red is the station, and what cannot be taken back.
3. **Never colour alone.** Danger, stock, goals and ready are always in words or an icon too.
4. **Nothing flashes, and nothing is waited for.** What the server closes is gone at once.
5. **One hand on a phone.** Buttons are at least 44 pixels, and none is under the jump button.

## Design tokens

All in `UI/Theme.luau`. Controllers never write their own colours, fonts or layers.

| Token | Value |
|---|---|
| Surfaces | `Shade`, `Panel`, `Raised`, `RaisedHover`, `Sunk` |
| Print | `Text` cream, `Muted` grey. At least 4.5:1 on every dark surface |
| Meaning | `Accent` amber, `Good` green, `Bad` coral, `Call` blue (another player), `Red` the station |
| Paper | `Paper`, `PaperRaised`, `Ink`, `InkMuted`, `InkRed` |
| Letters | Oswald for titles and buttons, Roboto for reading, Roboto Mono for money and the clock, and three for story pages |
| Styles | `Display` 58, `Title` 32, `Heading` 25, `Number` 26, `Label` 20, `Strong` and `Body` 18, `Small` 16 |
| Space | `Gap` 8, `Pad` 14, `Margin` 10, corners 10 and 6, buttons 60 high |
| Time | `Quick` 0.1 s, `Smooth` 0.22 s |
| `Layer` | Which screen is in front of which |

Sizes are in units. `UI/Responsive.luau` makes them 0.75 pixels each on a phone and up to 1.3 on a large monitor.

## Parts

| Part | For |
|---|---|
| `Create` | Panels, labels, rows, chips, meters, avatars, lists that scroll, and boards that hang in the world |
| `Create.button` | `Primary`, `Secondary`, `Danger`, `Quiet`, `Selected`, `Paper`. Each has its own look when pointed at, pressed, switched off and chosen with a gamepad |
| `Icons` | Icons drawn from plain frames: nothing to upload, sharp at every size |
| `Modal` | Windows. One at a time, the rest dimmed. Closes with the button, a tap beside it, B on a gamepad, or danger |
| `ListScreen` | A window with a list: upgrades, achievements, pages |
| `Dock` | The buttons at the top right, with the keys H, C and Q |
| `Focus` | Which screen wants the middle now. Others make way |
| `Motion` | Sliding and fading. Off for players who ask Roblox for less motion |
| `Chat` | Moves Roblox's chat window to the bottom left on computers |

## Rules when you add a screen

- Start from `Modal`, `ListScreen` or `Create.screen`, and use only tokens.
- Nothing at the top left: Roblox's own buttons are there, 80 units high.
- Work out the height in code. `AutomaticSize` is only for paragraphs in a list that scrolls. `UISizeConstraint` does not work well together with `UIScale`.
- No icon with a turned part in a list that scrolls. `Icons.isTurned` tells which. Roblox may draw those outside the list.
- Add the screen to `tests/tour.luau`. Then it is measured and drawn with the others.

## Checking it

```
rojo build -o build/LastStop.rbxl
lune run tests/ui                        # every screen on every device, and how it behaves
lune run tools/ui/audit Phone,Desktop    # the same measurements as a list
```

`tools/ui/preview.luau` and `tools/ui/render.js` draw the screens as pictures. They need a browser and the fonts from npm: see the notes at the top of each.

**What this cannot prove.** The sizes come from my own copy of Roblox's layout rules, and the pictures from a web browser. Roblox may draw letters a little wider or narrower, so every text has some room to spare. The size of the chat window is an estimate, because Roblox does not document it. The [Studio checklist](UI_TESTING.md) covers these.
