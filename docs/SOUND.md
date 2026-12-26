# Sound

What the game sounds like, why, how to bring the sounds in, and how to change them.

**You have listened to the sounds in Studio and found them good overall.** The [voices](#voices) of customers came after that and have not been heard by anybody yet. I cannot hear: I made the sounds by calculation, looked at pictures of them, and measured loudness, seams, clicks and how clearly each warning stands out. The [checklist](#studio-checklist) says what to listen for.

**The first 99 sounds are uploaded, and the game knows their numbers** (`src/shared/Config/SoundIds.luau`). They play in games that belong to the account that uploaded them. If a sound does not play in Studio, and the Output window says that you have no permission, publish the place once from that account (it can stay private).

**One file is new and not uploaded yet: `NightSounds.ogg`.** It holds 58 sounds: rain, thunder, wind in the trees, the far highway, the building, the quiet scares, the three ghosts, the three creatures and the customers' cars. Until it is there you hear everything else as before. How to bring it in: [the one upload](ATMOSPHERE.md#the-one-upload).

## What was wrong

| Found | Now |
|---|---|
| Every sound was an empty slot | 127 sounds in 100 files, all made for this game |
| Everything would have been heard "in the head", from nowhere | Whatever happens somewhere is heard from there: steps, doors, pumps, cars, machines, him |
| A single warning tone for six different events | Each event sounds like what its message says: a lock turns, something falls over, the cameras crackle, the birds go quiet |
| No steps except Roblox's one plastic sound | Tile, stone, wood and ground, for players, customers and the Attendant, each exactly when a foot comes down |
| No background | Six places and a night around them, with machines that hum, and now and then an owl, a gust, a creaking sign |
| No answer from the register, shelves, boxes, pumps and buttons | Each has one |
| No choice for players who startle easily or cannot hear | Three new options |

## What is heard

**The background** follows where the player stands. Doors matter: open the rear exit and the night comes into the backroom; shut it and it sinks away.

| Place | What it sounds like |
|---|---|
| Outside | Wind, far trees, crickets, the hum of the lamps, now and then an owl or the creaking sign. Rain, thunder and wind as the [weather](ATMOSPHERE.md#weather) has it |
| Store | Ventilation and lamps, the coolers near them, dull night behind the doors |
| Backroom, storage | A lower room, the generator, pipes |
| Security | Fans and screens; a hiss while you look through a camera |
| Lobby | A small warm room without the night |

The old road stays empty. Cars pass only far behind the trees, on the new highway, where it was moved in 1989.

Now and then the background sinks away for a few seconds, and comes back. **Crickets and birds never take part in that**: when they fall silent, it means only one thing.

**Events**

| When | What |
|---|---|
| A blackout | A warning, then the lamps go out one after another from far to near, each with its own click, and every machine runs down. Then it is really quiet. The crank and the generator bring it all back |
| The Attendant's warning | "The birds outside have gone quiet." Crickets and owls do stop at that moment, and stay silent until he has left |
| He is there | Heavy steps, heard from far enough away to hide. Slow breathing when he is close |
| One of the [three creatures](CAST.md#the-three-creatures) | Keys, a ringing payphone or a hum in the wires for everybody, 5 seconds before it comes. Then each by its own sound, only near by: keys and a dragging leg; copper humming and glass that ticks, faster towards the end of the meter; a dead line and static, louder the nearer he is |
| He has seen you | One hit, then a chase sound, and your heart. It takes a few seconds to calm down afterwards |
| Every full hour | The clock strikes: once at one o'clock, five times at five. Not while he is there |
| The last five seconds of the countdown, the night's title, the results, a new level, an upgrade | A short sound each |

**The player's own body** is heard by that player alone: steps that follow the feet they see, louder in a sprint and nearly silent when crouched, breath when it runs short or after a chase, a gasp when they are seen, and cloth. **Every room answers with its own echo**: `Rooms` in `SoundConfig`. Screens, warnings and breath have none.

**Nothing gives an anomaly away.** All customers sound the same. One of the rules in the Handbook is about somebody who slides instead of walking: that one makes no steps, just as the eyes can see. A test plays a customer of every kind and compares.

**Nothing is told by sound alone.** Whatever matters is also on the screen in words.

**Customers speak.** What their speech bubble shows, they also say aloud: see [Voices](#voices).

## How loud it is

Measured in six parts of a night that the real game code played to a simulated player. LUFS is loudness as the ear feels it; 6 less is clearly softer.

| | Whole | Loudest three seconds |
|---|---|---|
| Working in the store | -28.1 | -25.0 |
| Outside, a car, the pump | -27.9 | -23.9 |
| A blackout | -28.1 | -24.3 |
| A hunt, and being caught | -25.4 | -20.5 |
| The worst there is: a chase of one minute in heavy rain | -21.2 | -18.3 |
| Title and countdown | -25.4 | -20.4 |
| The last events and dawn | -27.9 | -24.5 |

- The loudest moment of the game is about 10 dB above a quiet shift. That startles without hurting. Nothing passes the point where it would crack (0 dB): the highest peak is -1.3 dB, in that long chase, and -5.1 dB in an ordinary one.
- Every warning and scare is at least 4 dB louder than everything else at that moment, most of them 7 to 20, because the background steps back for it. The clock that strikes the hours is not a warning and stays soft on purpose.
- Deep sounds have overtones that a phone speaker can play. Without them the generator, the heart and being caught nearly vanished there.

**Against repetition:** steps, doors, owls and goods have 2 to 4 versions, and the same one never comes twice in a row. Pitch changes a little each time, and no version of a step is sharper than the others. Small sounds in the background are at least 9 seconds apart, usually more than 20, and never within 12 seconds of a warning, so that none is taken for one.

## Bringing the sounds in

**This is done.** You need it again only for a new or changed sound, or if the game moves to another account or a group. For a changed sound, take its line out of `SoundIds.luau` first.

The files are in `assets/audio`. Roblox plays only sounds that were uploaded to it, by the owner of the game. **An account without an ID check may upload 100 in 30 days, and 99 are used. With an ID check it is 2,000** ([Roblox](https://create.roblox.com/docs/sound/assets)). Uploading is free, and Roblox checks each file before it can be heard.

Roblox's [page about uploading with a key](https://create.roblox.com/docs/cloud/guides/usage-assets) still names 10 without an ID check and 100 with one. That looks like the old rule. If it is not, the tool stops at the limit, and goes on where it stopped when you run it again after 30 days or after the ID check.

**That is why all newer sounds are in one long file.** `SoundRegions.luau` says which seconds each of them is, and the game plays only those. `make.py` writes both. The next new sounds can go into the same file: change it, take its line out of `SoundIds.luau`, and upload it again when the 30 days are over.

Choose one of the two ways.

### Way 1: with the upload tool (recommended)

It uploads all files and writes their ids into the game. Nothing has to be inserted by hand.

1. On the Creator Dashboard, open [**API Keys**](https://create.roblox.com/dashboard/credentials?activeTab=ApiKeysTab) and press **Create API Key**.
   - Name: for example `LastStopSounds`.
   - **Access Permissions**: choose **assets**, then the operations **Read** and **Write**. Nothing else.
   - **Security**: leave *Restrict IP addresses* off, and set an expiration date a day or two ahead.
   - Press **Save & Generate key** and copy the key. It works like a password.
2. Look up the number of the owner of the game: in the address of your profile page (`roblox.com/users/NUMBER/profile`), or of the group's page (`roblox.com/groups/NUMBER/…`). **It must be the owner**, or the game may not play the sounds.
3. In this folder, on Windows (PowerShell):

   ```
   $env:ROBLOX_API_KEY = "paste the key here"
   lune run tools/audio/upload user 12345 Warning
   ```

   This uploads one sound, to see that it works. Then leave out `Warning` for all the others. If the game belongs to a group, write `group` and the number of the group.
4. Build the place again, or let Rojo sync. The Output window says `[Sounds] 99 of 99 in use`.
5. Delete the key.

If Roblox refuses one, the tool stops and says why. Run it again and it goes on where it stopped; it never uploads one twice. Never put the key in a file or in the chat.

The 99 sounds were uploaded with this tool on 25 December 2026.

### Way 2: by hand in Studio

1. **Window > Asset Manager > Import**, and choose all the `.ogg` files in `assets/audio`.
2. Insert each into the place. Any one folder will do, for example `Workspace.LastStopSounds`. Keep the names: the game finds the sounds by them. Studio seems to insert only one at a time, even when several are selected ([report](https://devforum.roblox.com/t/bulk-insert-from-asset-manager/1548874)), so this takes a while.
3. Press Play. The Output window says how many are in use. Missing ones are simply not heard; everything else works.
4. To keep them for places built from this folder, right-click the folder, choose **Save to File**, and save it as `assets/Sounds.rbxm`.

## Voices

Customers say what is in their speech bubbles, from their own mouth, and the mouth moves with it. Roblox makes the voices itself while the game runs ([text-to-speech](https://create.roblox.com/docs/audio/objects#text-to-speech)). There is nothing to upload, no plugin and no cost. If you change a line in `src/shared/Config/Customers.luau`, the voice says the new words.

| Who | How they sound |
|---|---|
| Truckers, locals, travelers, drivers | A man's or a woman's voice that fits their hair and beard, and stays the same for the whole visit. The same voice is a little faster and higher for one person than for the next |
| Earl | An old man, slow |
| The Stranger | Slow and polite |
| The last guest | Very low and slow. Once he is free, the same voice becomes a normal man's |
| The eight regulars | One voice each, always the same. See [CAST.md](CAST.md) |

**Nothing gives an anomaly away.** An impostor has exactly the voice that a person with the same clothes would have. One of them says your name, as the Handbook warns, and now you hear it. When an anomaly is refused it still only stares: "..." has no voice.

**The limit.** Each minute Roblox makes 6 new lines for every player in the game, and one more. So the game keeps every line and uses it again, makes the common ones ready while nobody speaks, and makes the lines of tonight's special guests first. After those it makes, in turn, one line of a customer and one of a regular: first what they will say at the counter tonight, then what they can be asked. A regular who has to say something new leaves two lines of each minute free, so that a guest of the story is never silent because of them. A line that does not get a voice is only shown in its bubble, as before. In nights played by simulated players, those who stood close to a customer (16 studs) heard:

| Crew | Lines heard close by | All lines within hearing | Refused by Roblox's limit |
|---|---|---|---|
| 1 | 33 of 33 | 96% | 0 |
| 2 | 74 of 79 | 89% | 0 |
| 3 | 148 of 152 | 90% | 0 |
| 4 | 233 of 247 | 84% | 0 |

**What I do not know.** I tested this with an imitation of Roblox's service, never with the real one. I cannot say how good the voices sound or how fast they arrive. Developers report that they sometimes do not work in Studio and do work in the published game. The Output window says `[Voices] Customers can speak` when they work, and shows one yellow line that begins with `[Voices]` after about a minute when they do not.

**To change a voice:** `src/shared/Config/VoiceConfig.luau`. `Id` is a number in [Roblox's list](https://create.roblox.com/docs/audio/objects#list-of-artificial-voices), where you can listen to each. `Pitch` and `Speed` change it, and `Level` makes all of them louder or softer. Give each kind of customer few voices: every further voice needs its own lines from Roblox.

## Changing things

| What | Where |
|---|---|
| How loud, how far it is heard, how much the pitch changes, captions | `src/shared/Config/SoundConfig.luau` |
| Another sound instead of one of mine | Put its id into `src/shared/Config/SoundIds.luau`, for example `Till = "rbxassetid://123",`. Use only sounds you may use |
| How a sound is made | `tools/audio/make.py`: change the recipe, then `python make.py Till` and `python check.py` |
| Which floor sounds like what | `SoundConfig.Floors` |
| What is heard when in the background | `src/shared/Logic/Ambience.luau` and `SoundConfig.Rare` |
| What a warning sounds like | `Sound` in `src/shared/Config/EventConfig.luau` |

**To measure the mix after a change** (needs Python with numpy and scipy, and ffmpeg):

```
rojo build -o build/LastStop.rbxl
lune run tools/audio/listen          # plays six parts of a night and writes down what is heard
python tools/audio/mix.py            # makes sound files of it in build/audio and measures them
```

It marks what is too loud, what gets lost, and what repeats.

## Options for players

- **Background sound:** Off, Quiet, Full. Warnings, steps and doors stay.
- **Sudden sounds:** Full, Softer. Softer is 9 dB less, about half as loud.
- **Jumpscares:** On, Off. Off takes away the face and its scream. The sound of being caught stays.
- **Voices:** Off, Quiet, Full. The speech bubbles stay.
- **Sound captions:** Off, On. Says what is heard and from where: "Heavy footsteps, behind you". They leave the screen first when there is no room, so they never push out a warning.

The volume of everything together is in Roblox's own menu.

## How it works

- `Audio/Ear` is where the player hears from: the character's head, turned like the camera. It knows the rooms and the doors between them. A shut door takes 11 dB and makes the sound dull, a wall 19 dB.
- `Audio/Sounds` plays everything in `SoundConfig`. It keeps copies of each sound for later instead of making new ones, never plays what nobody could hear, and lets the background step back for warnings.
- `Audio/Voices` makes customers speak, and `CustomerController` tells it when. Who has which voice is in `Logic/VoiceCast`, and `Logic/Allowance` counts what was asked for in the last minute. Voices go through Roblox's newer audio objects, with the same walls, doors and echo as everything else. Each player's device asks for its own.
- `AmbienceController` is the background, with the weather, `StepsController` all feet, `WorldSoundController` doors, work, cars and power, `SoundController` events, clock, heart and captions.
- The server sends nothing extra. Everything is worked out from what the clients know already, so sound costs no traffic and no exploiter can make others hear things.
- At most 32 sounds run at the same time.

## Studio checklist

Put on headphones first, then try your phone's speaker. Start with a low volume.

**Do they work?**
- [ ] The Output window says `[Sounds] 100 of 100 in use`, with no red lines about sounds. (99 until `NightSounds` is uploaded.)
- [ ] Your own steps: only my sound, not Roblox's plastic one as well.

**Places**
- [ ] Walk from the pumps into the store, the backroom, storage and security. Does each change softly, without a jump?
- [ ] Stand in the backroom and open and shut the rear exit. Does the night come in and go?
- [ ] Turn around next to a cooler. Does it move from one ear to the other?
- [ ] Listen to one place for two minutes. Do you hear a loop repeat? Does anything get on your nerves?

**Steps**
- [ ] Tile, asphalt, wood in the lobby, ground behind the station. Do they fit the feet, also when you run or use a gamepad gently?
- [ ] Are your own too loud after ten minutes?

**Work**
- [ ] Scan, take cash, take a card, stock a shelf, carry a box, fill a tank. Does each feel right under your finger?

**Events** (the Test menu starts them)
- [ ] `Event:Blackout`: do you hear the lamps come closer, the machines run down, and then the quiet?
- [ ] `Event:Attendant`: do you notice the crickets stop? Do you hear him early enough to hide? Can you tell where he is?
- [ ] Is being caught too loud, or not enough?
- [ ] `Event:UnlockedDoor`, `Event:MissingStock`, `Event:CameraInterference`: do they sound like what the message says?

**Voices**
- [ ] The Output window says `[Voices] Customers can speak`. If it does not, try the published game.
- [ ] Serve five customers. Can you understand them? Are they loud enough, and not too loud?
- [ ] Does the voice begin soon enough after the bubble?
- [ ] Do voice and looks fit together? Is there one you do not like?
- [ ] `Guest:Earl` and `Guest:Stranger`: do they sound like somebody special?
- [ ] `Tell:KnowsName`: how does it feel to hear your name? Is it said right?

**Options and phone**
- [ ] Try the sound options: background, voices, sudden sounds, captions.
- [ ] On a phone: are the warnings clear? Does the game still run smoothly?

Tell me about a sound by its name in `SoundConfig` and what bothers you: too loud, too sharp, too long, "sounds like a toy". I can change one without touching the others.

## Not done

- **No recorded voices.** Customers speak with Roblox's artificial ones. Recordings by actors or from a voice service would sound better, but each line would be one more upload.
- **Only English.** The bubbles are English too.
- **No echo of large rooms** beyond what is in the files. Roblox's new acoustic simulation could add it, but only for its newer audio objects, and I could not try what it costs on a phone.
- **Steps of other players** follow their legs when you can see them and the distance they walk when you cannot, so behind a wall they may be a little off the beat.
