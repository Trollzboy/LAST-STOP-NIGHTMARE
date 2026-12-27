# LAST STOP: NIGHTMARE: architecture and MVP plan

Status: **Phase 5 is built, including the campaign, and the whole interface is redesigned, with a loading screen, a title screen and transitions. All pass their Auto tests. Waiting for Studio testing: [the interface](UI_TESTING.md), [the campaign](CAMPAIGN_TESTING.md), [Phase 5](PHASE5_TESTING.md) and [Phase 4](PHASE4_TESTING.md).**

| Phase | Auto | Studio |
|---|---|---|
| 1 Foundation | Done | Approved |
| 2 Business simulation | Done | Approved |
| 3 Horror slice | Done | Approved |
| 4 Multiplayer | Done | **Waiting for you** ([checklist](PHASE4_TESTING.md)) |
| 5 Progression: saving, XP, coins, upgrades, achievements | Done | **Waiting for you** |
| 5 Progression: campaign and endings | Done | **Waiting for you** ([checklist](CAMPAIGN_TESTING.md)) |
| Art pass 1: 48 detailed props | Done | Approved. Still to do: save the import as `assets/Props.rbxm`, so that new builds include it ([guide](PROPS.md)) |
| Art pass 2: 51 more, for the building, signs, walls and clutter | Done | **Waiting for you**: import `LastStopDetails.fbx` and look around ([guide](PROPS.md)) |
| Interface redesign: every screen, and what hangs in the world | Done | **Waiting for you** ([checklist](UI_TESTING.md), [design system](UI.md)) |
| Loading screen, title screen, main menu and transitions | Done | **Waiting for you** ([checklist](UI_TESTING.md)) |
| Second lighting pass, fog and effects | Done | **Waiting for you** ([checklist](LIGHTING.md)) |
| Characters and movement | Done | **Waiting for you** ([checklist](ANIMATION.md)) |
| Sound | Done | **Waiting for you**: all sounds are uploaded, now listen ([checklist](SOUND.md#studio-checklist)) |
| Customers speak their lines, with Roblox's own voices | Done | **Waiting for you**: do they work in your game, and how do they sound ([checklist](SOUND.md#studio-checklist)) |
| First person: camera, arms, moving, flashlight, screen, sound | Done | **Waiting for you**: how it feels ([checklist](FIRST_PERSON.md#studio-checklist)) |
| The motel and its eight people (part 1 of 3 of your entity bible) | Done | **Waiting for you**: import `LastStopMotel.fbx` and `LastStopPeople.fbx`, then meet them ([checklist](CAST.md#studio-checklist)) |
| The three ghosts (part 2 of 3) | Done | **Waiting for you**: import `LastStopGhosts.fbx`, then find them ([checklist](CAST.md#studio-checklist)) |
| The three creatures (part 3 of 3) | Done | **Waiting for you**: import `LastStopCreatures.fbx`, upload the newest `NightSounds.ogg`, then meet them ([checklist](CAST.md#studio-checklist)) |
| **The crew takes over the station** | | Decided: jobs are free, anyone can help anywhere. Players keep their own avatar, in a work uniform. False regulars: yes. Your approval comes between the steps |
| 1. The eight regulars are customers | Done | Approved |
| 2. The coffee counter as a job | Done | Approved |
| 3. The motel desk and the rooms as a job | Done | Approved |
| Your Studio feedback: customers with real bodies, better faces, no walking into shelves, cars you notice | Done | **Waiting for you**: import `LastStopCustomers.fbx`, and `LastStopPeople.fbx` again |
| Your feedback on the trailer: a jumpscare with a setting to turn it off, and a hand that really holds the flashlight | Done | **Waiting for you**: upload the newest `NightSounds.ogg` for the scream, then get caught ([what it does](CAST.md#the-jumpscare)) |
| 4. The mechanic, choosing a job in the lobby, and uniforms | Done | Approved. Still to do in Studio: import `LastStopWork.fbx`, then the checklists for the [mechanic](MECHANIC.md#studio-checklist) and the [jobs](JOBS.md#studio-checklist) |
| 5. False regulars: someone who only looks like a person you know | Done | **Waiting for you** ([checklist](IMPOSTORS.md#studio-checklist)) |
| Clues in the world: what the station tells | Done | **Waiting for you**: import `LastStopStory.fbx` and look around ([checklist](CLUES.md)) |

## 1. Concept analysis

The hook is not the chores and not the monster. It is one question asked over and over: **"Is this customer wrong, and am I sure enough to act?"** Everything else exists to put pressure on that question. Chores split your attention, CCTV gives partial evidence, and the clock forces a decision.

### Gaps in the brief, and what I propose

| Gap | Proposal |
|---|---|
| What does a player *do* about a suspicious customer? | Three verdicts: **Serve**, **Refuse**, or **Report**. A report names the customer *and* the rule they broke, so guessing is weak. |
| How do players learn what "normal" is? | An in-store **Employee Handbook** lists the rules of normal behaviour. Every anomaly breaks one of them. It teaches the game, is fair, and can carry story later. |
| What does a wrong call cost? | A wrong report costs reputation. Serving an anomaly raises hidden **Threat**, which the Night Director spends on worse events. |
| What makes a shift fail? | Everyone is down at once, or station reputation reaches zero. |
| What happens when a player is caught? | They are downed and a teammate can revive them. After 30 s they wake in the backroom. A solo player gets one second chance per shift. |
| Can one player do four jobs? | Customer rate, patience and event overlap scale with player count. In solo, nothing requires being in two places at once. |

### Change to the roadmap order

Multiplayer is Phase 4 in the brief. **Server authority and state sync need to be in Phase 1**, because retrofitting them means rewriting every system. Phase 4 then becomes co-op *design and tuning*: scaling, shared objectives, revives, disconnects and load testing.

## 2. Technical risks

| Risk | Level | Mitigation |
|---|---|---|
| **Fun of the anomaly decision.** Too obvious is boring; too subtle feels random. | High | Build a small set first and playtest it before adding content. Every tell must be visible for a minimum time. |
| **Horror pacing and fairness** | High | The Director is pure logic, so thousands of shifts can be simulated outside Roblox and checked for unfair overlaps. Every attack must pass through a warning state. |
| **CCTV.** Roblox cannot render a live camera feed onto a screen in the world. | High | Using the monitor moves *that player's own camera* to the CCTV position with a static overlay. The in-world screens are decorative. |
| **CCTV and streaming.** Distant areas may not be loaded for the viewer. | Medium | Keep the map compact and mark the station models persistent. Test on a phone early. |
| **"Incorrect reflections."** Roblox has no real-time mirrors. | Medium | Fake it with a duplicate room behind glass. Not in the MVP. |
| **NPC movement:** queues, blocked doors, stuck customers | Medium | Customers follow authored waypoints and queue slots. The hostile walks a network of invisible markers, which the tests check completely. A stuck timer recovers any NPC. |
| **Cheaters reading hidden data** | Medium | A customer's true category stays in server memory and is never put on the replicated model. The visible tell must replicate, so a determined cheater could still detect it. |
| **Data loss or duplication** (Phase 5) | High | Session locking, versioned schema, retries, save on shutdown, and no saving over data that failed to load. |
| **Mobile:** performance, and small text on the register and CCTV | Medium | Few shadow-casting lights, at most 8 live NPCs, large touch targets, device check in every phase. |
| **Content rating** | Medium | Tension over gore. Keeps the audience broad and moderation simple. |
| **Solo-developer scope.** Seven nights and three endings is a lot of content. | High | Nights, customers, events and dialogue are data files, so new content does not need new systems. |

## 3. Architecture

### Principles

1. **The server decides, the client displays.** Clients send intentions ("I used this prompt"), never results ("I earned 50 coins").
2. **Rules are separate from Roblox.** Clock, scoring, verdicts, Director and economy are plain Luau modules that can be tested without Studio.
3. **Content is data.** A new customer is one new config entry. New code is needed only for a brand-new *behaviour*.
4. **Each shift cleans up after itself.** Everything created during a shift belongs to one cleanup object, so replaying does not leak.

### Project layout

```
default.project.json        Rojo mapping
src/
  shared/                   -> ReplicatedStorage.Shared
    Config/                 all content and tuning: shift, products, customers, anomalies, events, sounds
    Logic/                  pure, tested: clock, queue, ledger, verdicts, casting, Director, the Attendant's decisions
    Net.luau                the only place remotes are defined
    SharedState.luau        state every client can see
    Cleanup.luau
  server/                   -> ServerScriptService
    Main.server.luau        starts services in a fixed order
    Requests.luau           the gate every client request passes through
    Presence.luau           who is playing, and who has stopped without leaving
    Services/               one module per service
    Customers/              customer bodies, cars, walking and speech
    Residents/              bodies of the eight people of the motel, of the ghosts and of the creatures
    Ghosts/                 what the ghosts know: who looks where
    Creatures/              one module per creature: what it notices, and what it is there for
    Behaviours/             what each kind of customer does, step by step (Shopper, Driver)
    Events/                 one module per Night Director event
    Entities/               the Attendant, the body of the creatures, and the markers they walk along
  client/                   -> StarterPlayerScripts
    Main.client.luau
    Controllers/            HUD, Interaction, Register, CCTV, Report, Audio, Atmosphere, Lights, Effects, Options
    UI/                     the design system: colours, letters, icons, buttons, windows (see UI.md)
assets/                     map and models (.rbxm)
tools/                      map patches, tools/props: the detailed props, modelled in Blender from code, and tools/ui: measures and draws the interface
tests/                      automated tests
docs/
```

**Difference from the brief:** UI is built in client code instead of placed in StarterGui, so it is versioned and reviewable. It can move to StarterGui if you would rather edit it visually.

### Services

| Service | Owns | Arrives |
|---|---|---|
| GameService | Lobby / Intermission / Shift / Results state, players joining and leaving | Phase 1 |
| ShiftService | Clock, objectives, win and fail | Phase 1 |
| InteractionService | Every world interaction, with distance, state and rate checks | Phase 1 |
| SpawnService *(added)* | Where characters appear, respawning, moving between lobby and station | Phase 1 |
| DoorService *(added)* | Swinging doors | Phase 1 |
| MoveService *(added)* | Who may sprint or crouch, their breath and their speed | First person |
| FlashlightService *(added)* | Who has their flashlight on | First person |
| ResidentService *(added)* | The people of the motel: who is there, what they say, where they walk | Entity bible |
| GhostService *(added)* | The three ghosts: when they come, where they stand, how they walk while nobody looks | Entity bible |
| JobService *(added)* | Who has which of the four jobs, and saving it | Crew step 4 |
| RepairService *(added)* | Broken cars, the bench with the parts, and what players carry of it | Crew step 4 |
| PayphoneService *(added)* | The motel's payphone, which rings for one of the creatures and can be answered | Entity bible |
| CustomerService | Spawning, queues, movement, patience. Asks ResidentService who of the regulars can come | Phase 2 |
| StockService *(added)* | Shelf stock, supply boxes, restocking | Phase 2 |
| RegisterService *(added)* | The queue, scanning and payment | Phase 2 |
| FuelService *(added)* | Pumps: fuelling and payment | Phase 2 |
| EconomyService | Shift earnings, later coins and XP | Phase 2 |
| AnomalyService | Hidden categories, tells, verdicts | Phase 3 |
| CCTVService | Who is viewing which camera, camera-only sightings | Phase 3 |
| NightDirectorService | Threat budget and event scheduling | Phase 3 |
| ReportService *(added)* | Which customer a player is reporting, and the handbook prompt | Phase 3 |
| PowerService *(added)* | Whether there is power, and the generator | Phase 3 |
| HidingService *(added)* | Who is hiding where | Phase 3 |
| CrewService *(added)* | Who is down, reviving, waking up, and losing when everyone is down | Phase 3 |
| TeamService *(added)* | Shared goals, who did what, pay and titles | Phase 4 |
| CallOutService *(added)* | Quick messages, and marks on customers | Phase 4 |
| DataService | Loading and saving progress, and who owns it | Phase 5 |
| ProgressService *(added)* | Paying for a night once, and buying upgrades | Phase 5 |
| UpgradeService *(added)* | What the station has tonight | Phase 5 |
| NightService *(added)* | Which night the crew plays, who has unlocked what, and what tonight is like | Phase 5 |
| PageService *(added)* | Laying out tonight's pages, and giving a found one to everyone | Phase 5 |
| FinaleService *(added)* | The last customer of Night 7 | Phase 5 |
| PurchaseService | Receipts and cosmetics | Phase 6 |

Services marked *(added)* are not in the brief. They keep the main services from growing into catch-all scripts. Later services are **not** created as empty stubs.

**When something counts:** `EconomyService.onOutcome` reports how every visit ended and who decided it. TeamService listens and updates goals, titles and pay. Clients never report their own work.

### State sync

- **Shared state** (clock, power, reputation, queue, goals) is stored as attributes on one replicated folder. Late joiners receive it automatically.
- **Moments** (a scare, a sound, a verdict result) are sent as remote events.
- **Client requests** pass through one gate: type check, rate limit, alive and in shift, distance, target state, then action.

### Customer model

```
Customer = Archetype (looks, shopping list, patience, dialogue)
         + Category  (Normal | Suspicious | Anomalous | Hostile | Special)  server only
         + Tells     (0..n, each breaking one Handbook rule)
Arrive -> Browse or Pump -> Queue -> Transaction -> Leave
             a verdict or lost patience can end any step
```

Suspicious customers have odd habits but break **no** Handbook rule. That is where the uncertainty comes from, and it keeps every mistake explainable.

### Night Director

It holds a budget that grows with the hour, player count and Threat. Every few seconds it picks an affordable event by weight. Hard limits:

- No hostile before a configured hour.
- A minimum gap after every major event.
- Never a blackout and a hostile spawn together, unless a night explicitly scripts it.
- Every event declares its **warning** and its **counterplay**. An event missing either fails the automated tests.

## 4. MVP scope

**Goal: one replayable night that proves the core decision is fun, for 1-4 players, on PC and mobile.**

| Included | Amount |
|---|---|
| Station | Store, backroom, security room, 2 pumps, parking lot, roadside, lobby area |
| Shift | 12 AM to 6 AM in 18 real minutes (configurable) |
| Chores | Scan and take payment, refuel, restock, reset the generator |
| Products | 10 |
| Customers | 4 normal archetypes, 2 suspicious habits, 4 anomaly tells |
| CCTV | 5 cameras, including one tell visible *only* on camera |
| Investigation | Handbook, Serve / Refuse / Report |
| Events | Blackout, CCTV interference, unlocked door, missing stock, unknown vehicle |
| Hostile | 1, with warning, chase and hiding counterplay |
| Results | Shift summary with grade and earnings |

**Not in the MVP:** saving, upgrades, achievements, shop, story, endings, nights 2-7, mirrors, special customers, final art and sound. The results screen will say earnings are not saved yet.

**Ready for full production when:** testers finish a shift and choose to play another, can explain why each wrong call was wrong, and never report being caught without warning.

## 5. Studio objects and assets

| Item | MVP source | Final source |
|---|---|---|
| Map | Greybox generated from code | Built in Studio, or licensed models |
| Props *(since the art pass)* | Original models from `tools/props`, imported by you ([guide](PROPS.md)) | Same |
| Spawns, waypoints, queue slots, cameras, hiding spots | Tagged parts in the greybox | Same tags, moved in Studio |
| Customers | Standard R15 rigs with varied clothing colours | Original outfits and faces |
| Hostile | Modified R15 silhouette | Custom model and animations |
| Vehicles | Saloon and pickup from `tools/props` over simple blocks that slide along a path | Same, or more kinds |
| Animations | Roblox defaults | Custom: stare, twitch, scan, revive |
| Audio | Licensed sounds from the Creator Store, **chosen and checked by you** | Same, or original recordings |
| UI | Built in code | Same, restyled |

Scripts find objects by **CollectionService tag and attribute**, not by name or path. You can rearrange the map without breaking code.

Studio settings needed: enable Studio API access (Phase 5 only) and set max players to 4.

## 6. Tasks and tests

**Auto** = run before every hand-off. **Studio** = needs you.

### Phase 1: Foundation

| # | Task | Auto | Studio |
|---|---|---|---|
| 1.1 | Project, tooling, service startup | Place file builds and loads; tests, format and lint pass | Opens and plays with no red output |
| 1.2 | Greybox map and tags | Every required tag exists; no unanchored parts | Walk everywhere, no gaps, scale feels right, dark but readable |
| 1.3 | Request gate and interaction | Rejects wrong types, spam, bad state, distance | Prompts work by keyboard and by touch emulator |
| 1.4 | Lobby, ready-up, spawning | State transitions, including everyone leaving | 2-player test: both ready, both spawn in the station |
| 1.5 | Shift clock, start and end | Hours correct at any duration; ends exactly once | HUD reaches 6 AM on a 2-minute test shift |
| 1.6 | Results and return to lobby | Second shift starts from clean state | Play 3 shifts in a row; join and leave mid-shift |

### Phase 2: Business simulation

| # | Task | Auto | Studio |
|---|---|---|---|
| 2.1 | Customer spawning and movement | Arrival schedule by player count | 20 customers in a row, none stuck |
| 2.2 | Queue and patience | Slots never double-booked; gaps close | Queue looks natural; impatient customers leave |
| 2.3 | Register and payment | Totals correct; no double payment | Comfortable on a phone screen |
| 2.4 | Shelves and restocking | Stock never negative; carry limits | Empty shelf is noticed and refilled |
| 2.5 | Vehicles and fuel | Fuel stops at the requested amount | Two pumps used at once by two players |
| 2.6 | Reputation and earnings | Each transaction rewarded once | Summary matches what happened |

### Phase 3: Horror slice

| # | Task | Auto | Studio |
|---|---|---|---|
| 3.1 | Categories and tells | Every tell maps to a rule; category never replicated | Each tell can be noticed, but is not blatant |
| 3.2 | Handbook and verdicts | All verdict and category outcomes | A new player understands it unaided |
| 3.3 | CCTV | One viewer state per player; released on leave or down | Switch, exit, and get interrupted while viewing |
| 3.4 | Night Director | Thousands of simulated shifts, zero fairness violations | Tension rises, with quiet spells |
| 3.5 | Five events | Each has warning, counterplay and cleanup | Trigger each one from the debug menu |
| 3.6 | Hostile, downed, revive | Must warn before chase; all-down fails once | Escapable on mobile; solo second chance works |

### MVP release check

- Full 18-minute shifts with 1, 2 and 4 players.
- A player disconnects while scanning, on CCTV, downed, and as the last one standing.
- Five shifts in one server with no growing memory or leftover NPCs.
- Phone and tablet: steady frame rate, no overlapping buttons.
- Hostile client test: every remote sent bad data, spam and out-of-range targets.

### Phase 4: Multiplayer

| # | Task | Auto | Studio |
|---|---|---|---|
| 4.1 | Crew list | Right for every situation, the same for a late joiner, fits every screen size | You know what to do next without asking |
| 4.2 | Call-outs and marks | Spam and nonsense refused; never push out a warning; marks reveal nothing | Quick enough to use while scared, by touch |
| 4.3 | Shared goals | Sized to the crew as it changes; careful crews reach 2-3 of 3 | They change how you play |
| 4.4 | Team pay and titles | Equal pay by the hour; nothing for standing idle | Nobody feels they should compete |
| 4.5 | Leaving, returning, idle | Hours, being down and goals survive a reconnect | Close a client mid-shift and join again |
| 4.6 | Sync and load | Three random evenings of joining and leaving, no leftovers; 2.5 updates a second per player | Smooth with 4 clients and on a real phone |

### Phase 5: Progression

| # | Task | Auto | Studio |
|---|---|---|---|
| 5.1 | Saving | Outages, two servers at once, a crashed server, quick rejoin, shutdown: nothing lost, doubled or overwritten | Progress is there after Stop and Play |
| 5.2 | XP, levels, coins | Paid once, by the server, equal for equal hours; refuses every made-up request | The pace feels right |
| 5.3 | Achievements | Each reachable, each given once | Seen in the results and the list |
| 5.4 | Station upgrades | Price, level and order checked; each one measured at work | Worth buying, and still scary |
| 5.5 | Campaign: nights, documents, endings | Every night played from start to end by simulated crews; only its own rules and events; every ending reached; nothing can keep the last night from ending | Each night feels different, and the last scene is clear |

**How the campaign works.** A night is one entry in `NightConfig`: its length, how many rules are in force, which events may come and when, and its special customers. Nothing else in the code knows about single nights, except the last one (`FinaleService`). To add or change a night, edit that file. The endless night is the last entry.

- **Choosing:** in the lobby, any night that someone in the crew has unlocked. Changing it makes everyone press Ready again.
- **Unlocking:** survive, and be there for at least half of it.
- **Endings:** *Truth* if the crew has 12 of the 18 pages between them and clocks him out. Otherwise each player gets their own: *Bad* if they let through at least half of everything that was not a person, over the seven nights, counting their best try of each; *Escape* if not.

**How saving works.** Each player has one record: their progress, and a lock that says which visit to which server owns it. Reading takes the lock and the last save gives it back, so a second server waits instead of loading old data. Every save renews the lock. If a server crashes, others may take over after 7 minutes, and the crashed one can no longer write. Data that cannot be read, or that a newer version of the game wrote, is left alone. While progress is loading people can play; what they earn is added once it has loaded.

**If a player asks for their data to be erased:** delete the key `Player_<UserId>` in the data store `Progress`.

Phases 6-7 follow the brief. Each gets its own task table once the MVP has been playtested, because that feedback should shape them.

## 7. How we work

1. I write one phase on the branch and run the Auto tests.
2. You get a built place file to open in Studio, or sync live with Rojo.
3. You run the Studio column and tell me what broke or felt wrong.
4. I fix it. The next phase starts only when you approve.

**Map ownership:** I generate the greybox during Phase 1. Once you approve it, the map becomes *yours*: you edit it in Studio and save it to `assets/`, and the generator is never run over it again.

### What is verified so far

A small trial in the development environment generated a map model from code, built a Roblox place file, read it back correctly, and ran a unit test and format check. Versions: Rojo 7.8.1, Lune 0.11.2, StyLua 2.7.0, selene 0.33.0.

**Known limits:** I cannot run Roblox Studio, so physics, animation, UI appearance, sound, performance and *feel* depend on your testing. The game tests boot the real place file in a small stand-in for the Roblox engine (`tests/engine.luau`), which checks logic, property names and types but not physics, visuals or real networking. The linter here uses an offline rule set that does not know every Roblox class.

## 8. Decisions

All four recommendations were approved.

| # | Decision | Recommendation |
|---|---|---|
| 1 | One place, or separate lobby and shift places? | **One place, 4-player servers**, with the lobby as an area in the map. Simplest to build and test. The cost is no large social lobby or matchmaking; splitting later affects mainly GameService. |
| 2 | Verdict system (Serve / Refuse / Report with a named rule)? | **Yes.** It is the core of the game, so change it now if it does not match your vision. |
| 3 | Downed and revive rules in section 1? | **Yes.** |
| 4 | Rojo live sync, or open built place files? | **Rojo**, if you are comfortable installing it. Built files work too. |

### Choices made during Phase 1

| Choice | Reason |
|---|---|
| Joining mid-shift puts you straight to work | Friends can join without waiting up to 18 minutes. Results show the hours each player worked. |
| A shift starts only when **every** player is ready | Simple and fair for friends. Since Phase 4, players who are away are not waited for. |
| Dying in Phase 1 means a 5-second respawn | Placeholder rule until downed and revive arrive in Phase 3. |
| Monitors, handbook and generator have no prompts yet | They are scenery until Phase 3, so nothing pretends to work. |

### Choices made during Phase 2

| Choice | Reason |
|---|---|
| Three services instead of one StationService | Shelves, register and pumps share almost nothing. Apart, each is short and easy to change. |
| Pumps stop by themselves | A solo player can start a pump and serve someone inside while it runs. |
| Cash customers offer three amounts of change | A quick decision under pressure that works by touch. A mistake costs a little reputation and can be corrected. |
| One supply box refills any shelf, and storage never runs out | No menu needed. "Missing stock" becomes an event in Phase 3. |
| Customers pass through players and each other | Nobody can block or trap a customer, by accident or on purpose. |
| Customers walk in from the dark along the road | Players never see one appear out of nowhere. |
| Patience pauses while a customer is being served | Slow but attentive cashiers are not punished. |
| Reputation starts at 60. Serving gives +2, a walk-out costs 8 | In simulation an ignored station fails after about 5 minutes, quick workers earn an S, and slow ones a C. Needs tuning with real players. |
| Studio test shifts are now 5 minutes | Two minutes was too short for customers to finish shopping. |

### Choices made during Phase 3

| Choice | Reason |
|---|---|
| The Attendant walks between 40 invisible markers instead of using Roblox pathfinding | **Changes the plan.** Every route can be tested without Studio, and it cannot get lost at doors. If you move walls, move the markers in `Map.HuntNodes` too; the map test tells you if it can no longer reach somewhere. |
| It sees through glass but not through closed doors | Closing a door helps. Standing behind a window does not. |
| It stares for 1.6 seconds before every chase, and is slower than you | Nobody is caught without warning. |
| Hiding is refused while it can see you | Otherwise hiding would beat every chase. |
| It comes at least once a night, by about 4 AM | In the first simulations, careful crews sometimes never met it. A blackout can delay it. |
| Only shoppers can be anomalies, not drivers | The tells need the store. The dark car is the one bad vehicle. |
| Serving an anomaly is not announced. It pays, and the hidden Threat rises | Finding out in the results, with the rule it broke, is scarier and still explains itself. |
| Refusing an anomaly gives +1, reporting it with the right rule +4 | Refusing is the safe choice when you are unsure. Turning away a real person costs 4 to 6. |
| Decisions about anomalies count double in the grade | They are the heart of the game. |
| Later: how many of them were let in puts a ceiling on the grade. Up to a third still an S, less than half an A, less than three quarters a B, more a C. One slip never costs more than the S | There are so few of them that a busy crew hardly felt it: letting everyone in got an A on 6 of 16 nights. Now it is a C. Someone alone lets about 3 in 10 through, and keeps an S or an A. |
| An anomaly you never decide about leaves like any impatient customer | Anything else would reveal what it was. |
| Resetting your character while hunted or down does not help | It would be an escape button. |
| Nothing new flashes | The flashing limit below also covers blackouts and scares. |
| Sounds were empty slots at first. Since then 99 were made for the game: see [SOUND.md](SOUND.md) | I could not verify any sound from the Creator Store that I am allowed to use, so I did not guess. Everything a sound says is also on screen. |

### Choices made during Phase 4

| Choice | Reason |
|---|---|
| No roles or classes | Everyone can always do every job. The crew list shows who is where, and titles at the end only describe what you did. *Later you asked for jobs: see [JOBS.md](JOBS.md). They lock nobody out.* |
| Everyone earns the same per hour | *Since the four jobs there is a small bonus on top, 12 coins at most.* Nobody fights over customers. Watching the cameras pays as much as the register. Titles carry no coins. |
| Pay is shown but not saved | Saving is Phase 5. The results screen says so. |
| Three goals a night, one of each kind, never the same as last night | One about work, one about judgement, one about not losing people. |
| Goals follow the crew size over the whole night | Joining late or leaving is never a way to make them easier, and a teammate disconnecting cannot fail a limit. |
| Serving an anomaly counts towards "Serve customers" | If the count stood still, it would give the anomaly away. |
| A mark shows who made it, not whether they are right | The mark is an opinion. It keeps the talking, and the doubt, between players. |
| Call-outs are fixed messages | They work by touch and across languages, and need no text filtering. |
| Two minutes without moving or pressing anything means Away | Not waited for, not paid, and the night gets easier for the others. Moving undoes it at once. |
| Anyone can take over the register after 12 seconds without a press | An idle player could hold it all night. The person relieved is told. |
| Leaving and coming back does not get you up | It would be an escape button. |
| If the last one standing disconnects, the others get the solo second chance, once per shift | **Changes a Phase 3 rule.** A dropped connection should not end everyone's night. |
| Two players using a door within 0.6 seconds count as one | Otherwise the second press shuts it in someone's face. |
| Marking on the cameras needs a mouse or touch | A gamepad would need its own cursor. Gamepad players can use "Watch this one" when nearby. |

### Choices made during Phase 5

| Choice | Reason |
|---|---|
| The campaign waits for your answer | The brief does not say what the mystery is. Writing seven nights on a guess would waste work. |
| The station uses the best of what the crew owns | Playing with friends is never worse than playing alone, and a new player benefits at once. |
| Upgrades cannot be bought during a shift, and nobody leaving takes one away | The station does not change under your feet. |
| You are paid when the night ends. Whoever has left by then is not | Their progress is already saved and closed, and may be in use on another server. Coming back before the end pays for every hour worked. |
| XP is equal for everyone too | The same reason as equal pay. Only achievements are personal. |
| Studio saves to its own store | Testing can never damage real progress. |
| Without permission to save, Studio plays on and says so | You can test everything without publishing first. |
| No Roblox badges yet | They need ids that only you can create. Easy to add to the achievements later. |
| With all upgrades, simulated crews do as well as without | They save time and nerves, not the decisions about customers. |

### Choices made for the campaign

| Choice | Reason |
|---|---|
| Nights last 10, 10, 12, 14, 16, 18 and 18 minutes. Pay and XP follow the length | You asked for short nights that grow. Repeating Night 1 is not the fastest way to earn. |
| Rules that are not in force are never broken, and are missing from the handbook and the report list | Nobody is punished for something they were not told. |
| The night of a crew is the highest one any of them has unlocked, and they can go back | Friends can always play together. Joining a friend's Night 6 unlocks Night 7 for you too. |
| A page belongs to everyone in the server, also to those who join later that night | Nobody races for them or has to repeat a night because a friend was faster. |
| Pages do not have to be found all. Missed ones can be fetched by playing the night again | Reading is for the curious. The Truth ending needs 12 of 18. |
| Pages lie at random spots, and are only offered when nothing is in between | They cannot be learned by heart or read through a wall. |
| The double on camera four is a picture for the player who watches, not something in the station | The others cannot see it. That starts the right conversation. |
| The *Bad* ending begins at half, not at a third as first planned | In simulation even a perfect solo player lets about 3 in 10 through, because some only show on camera. Every ending must be reachable alone. |
| The lobby gives a hint about it: "Word from town" | The ending should not come out of nowhere, and playing a night again can still change it. |
| The last customer waits about 90 seconds. Doing nothing is an answer too | He leaves, and the crew gets its ending. At the latest, the night ends 170 seconds after 6 AM. |
| Whoever joins in the last minutes sees the ending but does not earn it | The same rule as for every night: be there for half. |
| Saved progress is now version 2 | Everything earned before stays. The story starts at Night 1 for everyone. |

### Lighting and materials pass (after Phase 2)

| Choice | Reason |
|---|---|
| Realistic lighting style, with quality kept over view distance | Fog already hides the distance, and shadows carry the mood. |
| Built-in Roblox materials only | Free, licensed, nothing to download. Since the art pass this is true only of floors, walls, ground and signs. |
| 27 lights in the map (30 since Phase 3), 4 with shadows at once | Shadow lights cost the most on phones. The map test enforces a limit. |
| Light, fog and colour follow the in-game hour | The night gets worse until 3 AM and dawn feels like relief. |
| One faulty light at a time, at most two dips, off with Reduced Motion | Fast flashing can trigger seizures. The tests enforce it. **Phase 3 scares must follow the same limit.** |
| Decoration is never solid | It cannot block players, customers or cars. |

### Art pass: detailed props (after Phase 5)

| Choice | Reason |
|---|---|
| Models are written as code and built by Blender | Everything is original, every size matches the map, and any change can be rebuilt and reviewed. |
| The blocks stay as collision, one box per prop | The cheapest collision there is. Players cannot catch on a hose or a shelf bracket, and nothing already tested changes. |
| Props exist only on each player's screen | The server, the Attendant's sight and saved progress never touch them. A missing or broken import cannot break the game. |
| The 48 props of the first pass share 13 sets of textures, most 1024 pixels | Fewer pictures to load and fewer switches while drawing, which matters most on phones. |
| Worn, but believable: a 1990s station that is still open | Fits the brief, and leaves room for the store to get worse over the nights if the story wants that. |
| Small jokes and clues on labels only (3:33 on the till and the camera pictures, a missing person notice) | They reward looking closely and promise nothing about the story. |
| Floors, walls, ground, signs, the shed and people are unchanged | Outside this pass. People need rigged characters, which is a job of its own. Signs and the shed followed in the second pass. |

### Second art pass: the building and what fills it

| Choice | Reason |
|---|---|
| A second file to import, and the first one untouched | Nobody has to import the first 48 again. Either file works without the other. |
| 51 props share 7 sets of textures | Same reason as before: fewer pictures to load. |
| What repeats (ceilings, canopy, roof edge, wall panels) is one short piece in a row | One small mesh instead of a large one for each wall, and the detail stays sharp. |
| Anything you can bump into is a plain solid block with a mesh over it. What hangs or lies flat is not solid | Players, customers and the Attendant walk around exactly what they see, and still never catch on a poster. All routes are tested again. |
| Flat pieces cast no shadow | Nobody would miss it, and it keeps phones faster. |
| The map got about 300 more meshes and 34,000 more triangles (483 and 136,000 in all) | Most of it is a few small meshes used many times, which Roblox draws together. I have not measured it on a phone. If one struggles, ceilings and wall panels are the first to simplify. |
| Pages look like what they are: cutting, note, form, card, photograph | Players can tell a page from litter at a glance. |
| The Attendant wears the station's cap and a scratched name tag | Ties the figure to the story without giving it away: only the initials can be read. |
| Floors, walls, the ground and people are still unchanged | Floors and walls use Roblox's own materials. People still need rigged characters. |

### Interface redesign (after the second art pass)

The design system itself is in [UI.md](UI.md).

| Choice | Reason |
|---|---|
| Measure first: every screen on five device sizes, by fixed rules | "It looks better" cannot be tested. The same measurements now run with every test. |
| Panels at the edges, the middle free | The player has to watch customers. The old lobby hid the room behind it. |
| Icons drawn from frames in code | Nothing to upload or license. They can be swapped for pictures later in one file. |
| Our own buttons at things in the world, chosen on each player's side | One look on keyboard, gamepad and touch. If the script fails, Roblox's own buttons return and the game can still be played. |
| Roblox's player list is hidden | It lies where the crew list is, and says less. |
| Windows close by themselves in danger | Nobody should be caught because they were reading. |
| No change on the server | A redesign must not touch rules, rewards or saving. |

### Loading screen, title screen and transitions (after the interface redesign)

| Choice | Reason |
|---|---|
| The logo is drawn from text and frames, not a picture | It is there at once, sharp on every screen, and there is nothing to upload. |
| The clock in the logo and the stripe of the canopy carry everything | One idea from the first second to the first customer. Both come from the game itself: midnight, and the station's sign. |
| The title shows the real map with the camera, not a picture | Nothing extra to load, and it changes with the map. |
| The shots are parts in the map | You can move the camera in Studio without touching code. |
| Every player has their own title, and the server does not know about it | Nobody waits for someone who reads the menu, and there is nothing to cheat with. |
| Who joins during a shift skips it | The crew needs them now. |
| The menu says *Play*, with the four windows that already exist | A first-time player needs one clear button. Options joined with the second lighting pass. |
| The curtain closes shortly before the server moves everyone | The time is already known to every player, so the jump is never seen and the server did not change. |
| Between a shift and its results there is no curtain | Nobody is moved, and seeing how it ended matters. |

### Second lighting pass (after the title screen)

| Choice | Reason |
|---|---|
| The look is added up from the hour, the place and what is going on | Three short lists to tune, instead of one for every case. |
| Shadows follow the player: four lamps for each place | Every room has real shadows, for the same price as before. |
| No event may make the picture darker | A scare must never hide what the player has to do. |
| A blackout runs from the pumps to the generator, the light comes back the other way | It shows where to go without a marker, and each lamp changes only once, so nothing flashes. |
| Brightness and *Fog and dust* are options, saved with progress | Screens differ more than any setting of mine can cover, and slow devices need a way out. |
| Saved progress is now version 3 | It holds the options. Everything earned before stays. An older place file leaves newer progress alone and does not save. |
| Particles have one budget, and phones get half | The cost is known before anyone sees it on a real phone. |
| Pictures for mist and light come with Roblox for now | Nothing to upload. Softer ones of my own are ready in `assets/effects`. |

### Characters and movement (after the second lighting pass)

| Choice | Reason |
|---|---|
| No uploaded animations: poses are worked out from numbers, on each player's device | Nothing to upload or get approved, steps fit every speed, and every kind of person can move differently. |
| Looks only. The server says what someone does, and never reads it back | Speeds, controls and rules stay as they were, and there is nothing to cheat with. |
| The old standard animations stay underneath | Far away, behind the camera, or if this ever fails, everybody still walks. |
| Legs move only while the server says that a customer walks | "Nobody slides across the floor" is a rule players must be able to trust. |
| Players keep the walk of their own avatar | They may have paid for it, and the controls feel the same. |
| Clothes and faces are simple parts, built on each player's device when someone can see them | Original, no uploads, no traffic, and nothing to pay for customers nobody sees. |
| Both kinds of joints work | Roblox replaces the joints of player bodies in February 2027. |

### Clues in the world (after the sound pass)

| Choice | Reason |
|---|---|
| Every object carries one fact of the story, or it is not there | Clutter hides clues, and phones pay for every piece. |
| Most things mean something else once you know the Attendant | The twist should have been there to see since Night 1. |
| Red pen is his alone, and loose paper is always a page | Two rules players can learn without being told. |
| The town sign counts down with each customer let through | The one choice that decides an ending was hard to see. Now it has a place in the world. |
| His lantern is out while he is out | A warning for those who watch, on top of the words and sounds that everybody gets. |
| Nothing else changes during a shift | What vanishes in front of a player looks like a bug. |
| The page "The Hollow Creek Courier" is now the "Herald" | All the newspapers in the world already had that name. |
| The map test counts lamps lit at once, not all lamps | Three emergency lamps are off while there is power, and only what is lit costs anything. |
| A third file to import | The first two stay as they are, so nobody has to import them again. |

### Feedback and QA (after the clues)

What was tested and what is open is in the [QA report](QA.md).

| Choice | Reason |
|---|---|
| Rules, rewards and saving are the same as before | Feedback must not change the game. The server only tells a little more: what kind of thing a button is for, and which change was wrong. |
| A button that cannot be used stays, in grey, with the reason | A button that is missing teaches nothing. |
| The interface answers a press before the server does, but shows results only from the server | It feels quick on a slow connection, and nothing is promised that the server may refuse. |
| Marks only for what is broken, or when a player asks | Marks over everything would take the search out of a horror game. They can be turned off. |
| Nothing says how much reputation an answer brought | It would give the impostors away. |
| Panels without buttons let touches through | On a phone they lie where the thumb walks. |
| Random players are part of the tests | They press what no planned test would press. |

### First person (after the QA)

How it works, what it costs and what to test is in [FIRST_PERSON.md](FIRST_PERSON.md).

| Choice | Reason |
|---|---|
| One script owns the camera, and takes off what it added before Roblox reads it again | Two scripts that move a camera fight, and small errors add up to a view that drifts. |
| Nothing turns the view for the player, and no reaction lasts longer than about a second | That is what makes people sick. |
| The own arms are the avatar's, moved by the same code as everybody's | They always match what others see, and any avatar works. |
| Reporting moved from F to R | F is the flashlight in nearly every game of this kind. |
| Sprinting costs breath, and walking is still faster than the Attendant | A reason to think, but never the reason somebody is caught. |
| Crouching hides players behind counters and cars | It had to be useful, or nobody would do it. The Attendant sees from his eyes to theirs, as before. |
| No battery | See [the flashlight](FIRST_PERSON.md#the-flashlight). |
| Only the own flashlight casts shadows, and a lamp gives up its own for it | Never more than four at once, as before. |
| Doors swing on each device; the server only says open or shut | Smooth on every connection, and still the server's decision. |
| Prompts have one place on the screen instead of hanging in the world | Close to a thing they were too large, far away too small, and they covered what they were about. |
| The crew list shrinks to what is urgent | It covered the best part of the view all night. |
| No key animation | The game has no keys and no locks. New locks would be a new rule. |

### Voices (after the sounds were uploaded)

How they work, their limit and how to change them is in [SOUND.md](SOUND.md#voices).

| Choice | Reason |
|---|---|
| Roblox's own text-to-speech, not a voice service such as ElevenLabs | It is free, needs no upload and follows every change of a text by itself. Recordings of all lines would need more uploads than are left this month, a paid plan, and could not say a player's name. |
| A voice is an extra, and the bubble is what counts | Roblox may refuse or be late, and some players cannot hear. |
| The voice comes from what a customer wears and the number of their visit | Those are the same for people and impostors, so it cannot give anybody away. |
| Few voices for each kind of customer | More lines can be used again, so fewer customers stay silent. |
| The lines of the story are made first | A silent last guest would spoil the end. |
| Not translated | The bubbles are English, and a voice should say what is written. |

### Atmosphere (after the voices)

How it works, what it costs and what to test is in [ATMOSPHERE.md](ATMOSPHERE.md).

| Choice | Reason |
|---|---|
| Weather is worked out on each device from the hour and the night's number | Everybody has the same weather, and the server sends nothing for it. |
| Weather changes nothing about the work | Rain that slows people down would be a new rule. |
| Rain is made only over open ground, square by square | Roblox's particles fall through roofs. Hiding them indoors would still cost the same. |
| Lamps are mirrored as smears of light on the ground | Roblox has no mirrors for floors, and real ones would be too much for a phone. |
| Panes of the shop are clear plastic, not the material Glass | Behind Glass, Roblox does not draw rain, fog or anything that fades. |
| No lightning | Nothing in this game flashes. |
| Quiet scares are chosen on each player's device | A crew that sees different things talks about it. And there is nothing in it to cheat with. |
| They never happen while someone works, or near anything that is a rule | A scare that costs a player money feels unfair, not frightening. |
| Crickets and birds never fall silent by chance | It is the Attendant's warning, and must stay true. |
| Everything neglected is only to look at | Nothing new to bump into, and nothing that looks useful and is not. |
| The open night became a little brighter | The pictures showed that nearly half of the road was pure black. Fear needs something to look at. |
| All new sounds are in one file | One free upload is left this month. |

### The motel and its people (after the atmosphere)

Part 1 of your entity bible. Who they are, what is odd about each and what to test is in [CAST.md](CAST.md).

| Choice | Reason |
|---|---|
| A small motel beside the store, and a coffee counter in it | Your choice. The bible's people need a desk, a counter and rooms. |
| The eight are not customers | A person who acts strangely and must be served would make the Handbook wrong. |
| Three a night at most, and nobody on the last | More would become furniture. The empty place on Night 7 says more than any of them could. |
| One odd thing each | Two would be a puzzle. One is a feeling. |
| The prompt shows the question | No window to open or close, and the same on phone, gamepad and keyboard. |
| They fall silent when the Attendant is about | It shows that they know, and gives nothing away: the birds have said so before them. |
| A public domain body shape, dressed by code | Realistic people without a licence to ask for, and no real face. |
| Two more heads instead of a face that moves | Roblox can move faces only of heads made in Studio by hand. Shut eyes and an open mouth are enough at this distance. |
| Lamps far from the camera go out | With the motel the station has all the lamps it may have. The lobby is far away and nobody sees both. |
| Regulars leave voices for the guests of the story | Roblox makes few new lines a minute, and the story comes first. |

### The three ghosts (after the motel)

Part 2 of your entity bible. What each does and how to test it is in [CAST.md](CAST.md#the-three-ghosts).

| Choice | Reason |
|---|---|
| They are the travellers whom nobody served | It ties them to the story's one rule, instead of three legends that have nothing to do with it. |
| They only move while nobody looks | One rule for all three, which players find out by themselves and can tell each other. |
| They cannot hurt anybody | The Attendant is the danger. A second one would make his warnings mean less, and a scare that costs money feels unfair. |
| Each needs a reason: rain, a question about Room 14, a blackout | Players can cause two of the three, and will dare each other to. |
| The server decides where they are, each device holds them still | A slow connection would otherwise show the one thing nobody may see. |
| They vanish when the Attendant is about | Nobody has to guess which of two figures is the one to run from. |
| They back away without moving their legs | It is seen for two seconds, and it is the only thing in the game that moves like that and is not a customer. |

### The three creatures (after the ghosts)

Part 3 of your entity bible. What each does and how to test it is in [CAST.md](CAST.md#the-three-creatures).

| Choice | Reason |
|---|---|
| Three people who were told to wait here | The ghosts were never served, the creatures were never fetched. Both come from the one thing this station does to people. |
| One sense each: sight, light, hearing | Every one of them asks for something else: get behind a door, switch your light off, stop running. A second and third Attendant would only ask you to hide again. |
| Never two dangers at once | The rules of two creatures can contradict each other. Then being caught would be nobody's fault, and nobody would learn from it. |
| They are events of the Night Director | It already knows about budget, quiet times, warnings and what may not happen together. |
| One new creature a night, on Nights 4, 5 and 6, always early enough to come | Each gets a night to be learned. Night 7 can have all three. |
| Somebody working alone cannot lose the shift to a creature | Simulated good players survived Nights 5 and 7 alone in 1 of 3 tries, because the creature used up the only second chance before the Attendant came back. |
| A chase is slower than walking | What saves you is doing the right thing, not a fast thumb. It is the same on a phone. |
| The way is told to devices piece by piece, a moment ahead | Ten positions a second look like jerks on a slow connection. This way each device draws a smooth walk by itself. |
| One module for the body, one small one for each mind | A fourth creature would need a mind of a hundred lines, and nothing else. |

### The jumpscare (after the trailer)

| Choice | Reason |
|---|---|
| Only when somebody is caught, never at random (changed later: see the end) | It is the end of a mistake the player understands. A face for no reason is only noise, and would make the warnings worth less. |
| On at first, off with one button | You asked for both. Off takes nothing away from the game. |
| In a room of its own, not where the player stands | There is always a wall, a shelf or a teammate in the way. There the face is always lit and always in the middle. |
| The server says who it was, each device shows it | Nothing is decided by it, so there is nothing to cheat with. |
| One cut and one fade | The same limit on flashing as everywhere in this game. |
| The time on the floor runs meanwhile | Nobody loses a second because they left it on. |

**Before you publish:** Roblox asks about the content of the game, and fear is one of the questions. A sudden face with a scream has to be counted there.

### The mechanic, the jobs and the uniforms (after the motel desk)

| Choice | Reason |
|---|---|
| A broken car comes instead of a car that wants fuel, one at a time | The night stays as busy as it was tuned, and one pump always works. |
| The fault can be seen from afar | Whoever has learned it saves a walk. That is skill, not luck. |
| A dead battery makes the lights weak, not dark | The Handbook says a dark car is not to be fuelled. A rule with an exception is no rule. |
| A job makes hands quicker and pays a little, and never opens or shuts anything | You said: free to help anywhere. A crew that loses its mechanic must be able to go on. |
| At most 12 coins, less than one goal | More would make people guard their place while a teammate is in trouble. |
| The bonus shows after the shift only | A number that jumps after a report would say whether it was right. |
| Changing the job only in the lobby | Otherwise one would switch for each task to collect every bonus. |
| Uniforms are hung on the avatar by each device | The avatar stays the player's own, nothing is sent, and a slow device can never hold up the others. |
| The apron is split over the legs | In one piece the knees came through at every step. |

### The false regulars (after the jobs)

What they do and how to test it is in [IMPOSTORS.md](IMPOSTORS.md).

| Choice | Reason |
|---|---|
| Not before Night 4 | Nobody can miss a friend they have not met. Players see every regular at least once in the first three nights. |
| A rule of their own, never given to strangers | The report window stays the one answer to everything that is wrong. |
| Exactly one thing is wrong with each, and the habits are in the Handbook | It can be learned and is never a guess. A crew that looks something up is doing the right thing. |
| The first one is Mr. Briggs, with the real one in the same room | The rule explains itself without a word. |
| It always comes from the road | That gives everybody who watches the parking lot a second way to know, and work for a clerk who has none. |
| Served, it needs the real one unseen | The mistake can still be made good, by a teammate who is quick. That needs talking. |
| Taken or hurt people come back after two nights | It should hurt, not spoil the story. Nothing in the story depends on them. |
| A fifth quick message, filled in by the server | A crew without voice chat could otherwise not ask the one question that matters. |

### After the first evening in Studio

You found six things. None of them could show in my tests, which do not draw and have no slow connection.

| Choice | Reason |
|---|---|
| Customers are no longer moved by physics. The server sends the way with times, each device draws it | Positions from the server come 10 to 20 times a second, and that is what looked broken. The creatures already did it this way. |
| The Attendant is a model of ours, no Roblox avatar | A cap on an avatar was still an avatar. He is one tall man, once burnt out, once tired. |
| Jumpscares at random as well, from Night 1 | You asked for it. I had left them out so that warnings keep their worth, so they never come near a warning. |
| At most two or three in a night | The fifth one is no longer a scare. |
| Lamps weaker instead of only a darker picture | A darker picture makes everything grey. Weaker lamps leave the counter light and the shelves dark. |
| A second large sign on the canopy | The store sign alone cannot be read from the road behind the pumps. |
| The Attendant is no faster than before, although he now really arrives | He walks at 12.5 and players at 14. Whoever hides or gets out of sight for 3 seconds is safe, and robots that hide still end every night with S or A. |

### The visual overhaul

You asked for the look of a professional psychological horror game. It goes in five parts, each after your approval: the land, the abandoned diner, the rooms, fog and light and camera, then the entities.

| Choice | Reason |
|---|---|
| The station and the motel stay open; everything around them is abandoned | Players work there. A shop that serves customers cannot be a ruin. |
| Far trees are painted on cards, near ones are whole | A real pine has 1,400 triangles. A forest of those would stop every phone. In fog nobody can tell. |
| The ground stays flat where people walk; it only rises behind the trees | Customers, creatures and cars have fixed ways. Hills would break them. |
| Nothing in the forest is solid | Players cannot get there, and no trap can form that a creature or a player gets stuck in. |
| Dark dried stains at most, no gore | It is the rule for the age group the game is meant for. |
| No Blender connector (MCP) | None is available here. Blender itself runs in my workspace and builds every model from code, as before. |
