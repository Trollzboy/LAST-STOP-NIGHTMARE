# The cast: the motel and its people

**This page gives the story away.** The story itself is in [STORY.md](STORY.md).

You sent a bible with eight people, three ghosts and three creatures. It is built in three parts, with your approval between them:

| Part | What | State |
|---|---|---|
| 1 | The motel, the coffee counter, and the eight people | Built. Waits for your import and your test in Studio |
| 2 | The three ghosts | Not started |
| 3 | The three creatures | Not started |

## The place

| Where | What is there |
|---|---|
| **The Last Stop Motel**, in the lot beside the store | An office you can walk into, four rooms you cannot, a covered walk, a sign with one dead letter |
| **The coffee counter**, in the store across from the register | Three stools, a machine, one pie with a piece missing |
| **Bay 3**, behind the store | A roller door that is welded shut, and a toolbox in front of it |
| **The edge of the lot** | Dale's tow truck, always the same distance from the light |

It belongs to the same station: the same light, fog, weather and rules. The motel gives no money and has no tasks. It is a place to go when the store is quiet, and a reason to be too far from the counter.

## Who is there

At most three at once, so that every one of them is somebody.

| Night | Who |
|---|---|
| 1 | Maren, Arthur, Mr. Briggs |
| 2 | Maren, Arthur, Sienna |
| 3 | Tomasz, Elena, Dale |
| 4 | Mr. Briggs, Arthur, Ray |
| 5 | Maren, Dale, Elena |
| 6 | Arthur, Tomasz, Sienna |
| 7 | **Nobody** |
| After the story | Three, by chance |

They are not customers. Nobody serves, marks or reports them, and the Handbook says in one line that the regulars are odd and always were. So nobody can lose money or grade because of them, and they teach nothing wrong about who is human.

## What is wrong with each of them

| Who | Where | What |
|---|---|---|
| **Arthur**, night clerk | Motel office | Ask him about the payphone, and he stops blinking until you look away |
| **Tomasz**, driver | Coffee counter | His head turns first and his chest follows more than half a second later. His breath catches |
| **Maren**, waitress | Behind the coffee counter | Her cup is always exactly level. Whoever comes back hears the same words in the same tone, also in the middle of another sentence |
| **Ray**, mechanic | Bay 3 | Wipes one wrench all night and never looks at it |
| **Elena**, housekeeper | Walks along the rooms | Half steps. She stops beside each door, not in front of it, with her face to the wall |
| **Mr. Briggs**, regular | Coffee counter | Answers five seconds late, and nothing shows that he heard you |
| **Sienna**, stranded | Payphone at the motel | Her phone lies face down in her hand. The payphone beside her has a dial tone, and nobody touched it |
| **Dale**, tow truck | Beside his truck | His radio crackles each time *your* foot comes down |

**When the Attendant is about, or the power is out, they all fall silent, stand still and look down.** They do not warn you. They only know.

**Talking:** walk up, press the prompt. It always shows the next question ("Ask about Room 14"), so it works the same with keyboard, gamepad and touch, and there is no window to close. The crew shares the questions: whoever comes next asks the next one. Some questions only come on later nights.

## What I changed from the bible

| In the bible | In the game | Why |
|---|---|---|
| Walter Briggs | *Mr. Briggs* | The first clerk is Walter Hale. Two Walters would spoil the biggest clue |
| A diner with booths, a corridor, a laundry | A coffee counter in the store, a covered walk outside | You chose the small motel. More rooms would mean more to light and draw on phones |
| Family names | First names | They are strangers at night. Nobody introduces themselves |
| Life-size heads | Heads 10% larger | At 8 studs on a phone, a real head is too small to read a face |

## Numbers

| | Limit in the bible | Built |
|---|---|---|
| Triangles, each person | 4,500 to 6,500 | 5,900 to 6,500. Sienna 7,000, because of her hair |
| Kept in reserve, for eyes shut and mouth open | | Two more heads each, unseen until needed. 10,200 to 12,200 with them |
| Textures | 1,024 | One set of 1,024 each |
| People at once | 3 | 3 |
| Lamps lit at once | | 30, which is the limit. The motel added two, so the lobby's are now out while you are at the station, and the other way round |

The server sends only what somebody does ("walks from here to there", "says this", "looks down"), never how limbs move. Each device works out the rest, and only near the camera.

**Sienna is 500 triangles over the limit.** I left it: she stands outside, alone or with one other person near.

## Import them (once)

As in [PROPS.md](PROPS.md#import-them-once-about-5-minutes-for-each-file), with two more files from `assets/props`:

1. Import `LastStopPeople.fbx` and `LastStopMotel.fbx` with the same settings.
2. Press **Play**. The Output window should say

   ```
   [Props] LastStopPeople: 136 of 136 in use
   [Props] LastStopMotel: 23 of 23 in use
   ```
3. Stop. Save them as `assets/People.rbxm` and `assets/Motel.rbxm`.

Without the first file the eight are there with plain bodies, a face and clothes, and everything about them works except blinking, and with it Arthur's stare, and the moving mouth. Without the second, the motel is plain walls, and what hangs or stands on something is missing.

The dial tone is a new sound at the end of `NightSounds.ogg`, so it costs no further upload. **Upload the file as it is now.** If you have already uploaded an older one, everything works except the dial tone.

## Studio checklist

The test menu has **Resident:Everyone**, which brings all eight at once, on any night.

- [ ] Each of them stands on the floor, or sits on the stool with the feet on the rail and the hands on the counter, not in it.
- [ ] No gap shows at neck, wrists, waist or knees when they turn their head, breathe and walk.
- [ ] They look alive, not like dolls: they breathe, blink, shift their weight and look at you.
- [ ] Each voice fits. If one does not, tell me who, and "older", "younger", "slower".
- [ ] Voice and mouth start and stop together.
- [ ] **Arthur:** ask three times, until the payphone. He does not blink. Turn round and back: he does.
- [ ] **Maren:** go to the pumps and come back. Same words. Ask her something, walk out in the middle, come back.
- [ ] **Mr. Briggs:** five seconds are long enough to think he did not hear you, and not so long that you think the game is broken.
- [ ] **Elena:** her feet do not slide. She goes round nobody, so check that she does not walk through you too often.
- [ ] **Sienna:** the dial tone is faint, and comes from the phone.
- [ ] **Dale:** the crackle comes with your steps, not after them. Stand still: silence.
- [ ] Start a blackout: they all look down, and no prompt shows.
- [ ] The motel's office is lit, the walk is dim but not black, and the sign can be read from the pumps.
- [ ] A phone runs as smoothly as before with somebody at the coffee counter and three customers in the store. If not, tell me the frame rate.

## Changing things

| What | Where |
|---|---|
| What they say, who comes on which night, how late, how near | `src/shared/Config/ResidentConfig.luau` |
| How they stand, sit, breathe, turn | `Styles` and `Poses` in `src/shared/Config/MotionConfig.luau` |
| Voices | `Characters` in `src/shared/Config/VoiceConfig.luau` |
| Where they are | The parts `Spot...` in `Map > Motel`: feet on the floor, looking along the front of the part |
| Faces, bodies, clothes | `tools/props/people.py` |
| The motel | `tools/props/motel.py`, `tools/patch-map-motel.luau`. Deleting the folder `Map > Motel` takes all of it away again |

The code: `Services/ResidentService.luau` (who is there and what they do), `Residents/Cast.luau` (their bodies), `Logic/Residents.luau` (the rules), and on the device `Motion/Skin.luau` (the detailed body) and `Controllers/ResidentController.luau` (radio and dial tone). `lune run tests/cast` checks all of it.

**The bodies** come from the base shape of [MakeHuman](http://www.makehumancommunity.org), which its makers gave to the public domain (CC0). Clothes, hair, faces, colours and wear are made for this game by the scripts here. Nobody real was used as a model.

## Not done

- **Nothing here was seen in Roblox.** The pictures are from Blender, with the poses the game's own code works out.
- Customers still have the simple, blocky bodies. Beside the eight that shows. I can rebuild them the same way: tell me if you want that.
- They do not walk about, except for Elena, and they do not step aside for you.
- Hands are one piece. Fingers do not move, so nobody really holds a mug by its handle.
- The rooms cannot be entered.
