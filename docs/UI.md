# The interface

Everything a player sees and presses is built in code: `src/first` holds the loading screen and the logo, `src/client/UI` the shared parts, `src/client/Controllers` the screens. This page is the audit it started from, the design system, and how it is checked.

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
- **Panels in the middle.** The lobby hid the room behind it, and its lowest buttons were cut off on a phone.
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
5. **One hand on a phone.** Buttons are at least 44 pixels, none is under the jump button, and panels without buttons let the thumb through that walks.

## What the game answers

Every press gets an answer at once, and every number says what it is for. The rules behind the words are in `src/shared/Logic/PromptHints.luau` and `Objectives.luau`, without any interface, so they can be tested alone.

| When a player… | They see |
|---|---|
| looks at something they cannot use now | The button stays, in grey, with the reason: *Bring a box first*, *Your box is full*. Pressing it points at the boxes when those are what is missing |
| lets go of a held button too early | *Keep holding* |
| carries a box | How much is left in it, and a sign over each shelf that still has room: *2/6* |
| has something to do | The list *To do*, the most urgent first. The generator in a blackout, the open rear exit and lost cameras have a mark that can be seen through walls, and the message about them has an arrow that turns to the place |
| presses at the register | *Sent* at once, before the server answers. Change that was wrong is crossed out |
| gets closer to a goal | The bar under the goal grows, and its number has a colour for a moment |
| finishes a shift | Their level fills up, with what is missing for the next one |
| can afford an upgrade | A number on the Upgrades button |
| gets several messages | The most important stays the longest. A repeat counts up instead of taking another place |

The marks can be turned off: *Options*, *Guide marks*. No text, mark or number ever tells who is an impostor.

## During a shift

The player looks through their own eyes, so everything that is always there got smaller. The reasons are in [FIRST_PERSON.md](FIRST_PERSON.md#on-the-screen).

| Place | What |
|---|---|
| Top, middle | A bar with reputation, clock and money. The words come only when something changes. Alerts under it |
| Top right | Four small buttons, with their keys on a computer. Beside them what is urgent |
| Left | Messages |
| Middle | A small dot. Nothing else |
| Under the middle | The prompt for what is in reach: key, what it does, what it is. A second one below. A ring is at the thing itself |
| Bottom, middle | The box in the arms, or how much breath is left |
| Bottom right | On a computer what the mouse does, and at first the keys. On a phone the jump button with run, crouch and light around it |

## From joining to the first shift

| Moment | What a player sees | Where |
|---|---|---|
| Loading | The logo. The O in STOP is a clock that runs from 11:48 to midnight, and the stripe under it fills. One line of advice | `src/first/Loading.luau` |
| Title | The logo slides to its place in the menu, over slow camera shots of the station at night | `TitleScreenController` |
| Play | The curtain closes, the lobby is behind it | `UI/Curtain.luau` |
| Shift starts | The curtain closes just before everyone is moved. The name of the night stands on it, and it opens on the station | `TransitionController`, `NightTitleController` |
| Back to the lobby | The same curtain | `TransitionController` |

**One stripe holds it together.** The red and cream stripe of the canopy is the progress line, the line in the logo, the seam where the curtain closes, and the line under the name of the night.

- **Loading never makes anyone wait.** The logo is text and plain frames, so there is no picture to download first. It ends when the game says it is ready, waits 3 seconds at most for pictures, and goes away by itself after 25 seconds if something is broken.
- **The title is private.** Every player has their own, and the server does not know about it. Whoever joins during a shift skips it, and it closes when a shift starts.
- **The curtain cannot get stuck.** It opens by itself after 6 seconds.
- **Less motion:** the camera and the logo keep still, and the curtain is a fade.
- **Nothing flashes.** The last four letters of the logo slowly lose their light and get it back. A test checks that nothing on these screens changes twice within half a second.

**The camera shots** are invisible parts in `Workspace.Map.TitleShots`. To change a shot in Studio, move and turn its part: the camera looks out of its front. To add one, copy a part.

| Attribute | Meaning |
|---|---|
| `Order` | When it comes |
| `Caption` | The words at the bottom right |
| `FieldOfView` | 25 to 70. A small number is like a long lens |
| `Drift` | How far the camera moves during the shot: X right, Y up, Z backwards |

Keep the subject in the right half: the menu is at the left.

## Design tokens

The colours, letters and scale that the loading screen needs too are in `src/first/Identity.luau`. The rest is in `UI/Theme.luau`, which passes those on. Controllers never write their own colours, fonts or layers.

| Token | Value |
|---|---|
| Surfaces | `Shade`, `Panel`, `Raised`, `RaisedHover`, `Sunk` |
| Print | `Text` cream, `Muted` grey. At least 4.5:1 on every dark surface |
| Meaning | `Accent` amber, `Good` green, `Bad` coral, `Call` blue (another player), `Red` the station |
| Paper | `Paper`, `PaperRaised`, `Ink`, `InkMuted`, `InkRed` |
| Letters | Oswald for titles and buttons, Roboto for reading, Roboto Mono for money and the clock, and three for story pages |
| Styles | `Display` 58, `Title` 32, `Heading` 25, `Number` 26, `Label` 20, `Strong` and `Body` 18, `Small` 16 |
| Space | `Gap` 8, `Pad` 14, `Margin` 10, corners 10 and 6, buttons 60 high |
| Always on the screen | `HudHeight` 40, and `HudTransparency` 0.24: `Create.hudTransparency()` follows what the player asked Roblox for |
| Time | `Quick` 0.1 s, `Smooth` 0.22 s |
| `Layer` | Which screen is in front of which |

Sizes are in units. `UI/Responsive.luau` makes them 0.75 pixels each on a phone and up to 1.3 on a large monitor.

## Parts

| Part | For |
|---|---|
| `Create` | Panels, labels, rows, chips, meters, avatars, lists that scroll, and boards that hang in the world |
| `Create.button` | `Primary`, `Secondary`, `Danger`, `Quiet`, `Selected`, `Paper`. Each has its own look when pointed at, pressed, switched off and chosen with a gamepad |
| `Icons` | Icons drawn from plain frames: nothing to upload, sharp at every size |
| `Modal` | Windows. One at a time, the rest dimmed. Closes with the button, a tap beside it, B on a gamepad, or danger. With `IsClear` the rest is not dimmed and the window sits low, so a change of the picture can be seen: Options uses it |
| `ListScreen` | A window with a list: upgrades, achievements, pages, jobs |
| `Pointer` | The arrow in a message that turns to a place in the world |
| `Dock` | The buttons at the top right, with the keys H, C, Q and O. Small during a shift |
| `Cursor` | Whether the mouse turns the view or points at things. Tab changes it |
| `Focus` | Which screen wants the middle now. Others make way |
| `Motion` | Sliding and fading. Off for players who ask Roblox for less motion |
| `Curtain` | The change between two parts of the game: `close`, `open`, `cut` (closed at once) and `through` |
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
lune run tests/feedback                  # what the game answers when a player does something
lune run tests/title                     # loading, title and curtain
lune run tools/ui/audit Phone,Desktop    # the same measurements as a list
lune run tools/ui/audit More "" brief    # 11 more screen sizes
```

`tools/ui/preview.luau` and `tools/ui/render.js` draw the screens as pictures. They need a browser and the fonts from npm: see the notes at the top of each.

**What this cannot prove.** The sizes come from my own copy of Roblox's layout rules, and the pictures from a web browser. Roblox may draw letters a little wider or narrower, so every text has some room to spare. The size of the chat window is an estimate, because Roblox does not document it. The [Studio checklist](UI_TESTING.md) covers these. All results are in the [QA report](QA.md).
