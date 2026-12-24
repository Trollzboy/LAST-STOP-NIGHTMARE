# The campaign: Studio test checklist

Keep the **Output** window open. Copy me any red text, and any orange line that starts with a name in brackets, such as `[FinaleService]`.

## Before you start

- **To keep your progress between tests**, let Studio save: see the first part of [PHASE5_TESTING.md](PHASE5_TESTING.md). Without it you start at Night 1 each time you press Play.
- **The Test menu** (bottom right; bottom left on a phone) has new buttons:

| Button | What it does |
|---|---|
| `Nights` | Unlocks every night. Then choose one in the lobby |
| `Pages` | Gives you all 18 pages |
| `Dawn` | Jumps to 5 seconds before 6 AM |
| `Guest:Earl`, `Guest:Stranger` | Brings in the two special customers |

- **Night length:** test shifts last 5 minutes. For the real length, click `Workspace` in the Explorer and set the attribute `TestShiftSeconds` to 0.
- **Always the same night:** set the attribute `TestNight` to its number. 0 turns that off.

## Quick tour: about 20 minutes

1. [ ] Press Play. The lobby offers *Night 1: Training*, and there is no arrow to Night 2 yet.
2. [ ] Look at the handbook. It has two rules, and a note that the rest was torn out.
3. [ ] Start. The name of the night shows for a few seconds. Find a page: a sheet of paper with a faint light. Reading it works, and closing it too.
4. [ ] Press `Dawn`. The results say *Night 2: Small things is unlocked*, and the lobby offers it.
5. [ ] Press `Nights`, choose Night 3 and go to the cameras. On camera 4, **you are standing somewhere you are not**. Does it look like you? Does it stand on the ground?
6. [ ] Night 4: press `Guest:Earl`. He talks about 1989 before he puts his things down. He is a real person.
7. [ ] Night 6: press `Guest:Stranger`. They ask you not to serve them. Refuse, and they thank you.
8. [ ] In the lobby press `Pages`. Choose Night 7, start, and press `Dawn`.
   - The lights go off once. When they come back, the Attendant is at the register.
   - Go to the register and wait until he has said all four lines. Scan his time card, then press *Clock him out*.
   - He walks out, the lights go off, and the ending appears line by line.
9. [ ] Play Night 7 again and *Refuse* him. You get another ending.

## Details

- [ ] Pages lie flat on tables and walls. None floats, is half inside something, or cannot be reached.
- [ ] *Pages* in the lobby lists what you found. Pages you have not found show no title.
- [ ] While something hunts you, an open page closes by itself.
- [ ] With 2 clients: one finds a page, and both have it. Changing the night in the lobby makes everyone press Ready again.
- [ ] With 2 clients: a new player can join a friend on a later night.
- [ ] On the phone emulator: the lobby, a page, the list of pages and the ending fit, and can be used by touch.

## Tell me how it feels

- **The last scene:** is it clear what you can do? Is it sad, or only strange?
- **The nights:** does each one feel different from the one before? Which is the weakest?
- **The pages:** too easy to find, or too hard? Do you want to read them?
- **The texts:** they are all in `PageConfig.luau`, `StoryConfig.luau` and `Customers.luau`. Change any line you like, or tell me what sounds wrong.
