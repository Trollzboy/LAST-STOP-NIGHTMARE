# Publishing

In this order. Everything here happens in Studio or on Roblox's website, with your account: nobody else can do it for you.

**The game helps:** press Play in Studio and wait 8 seconds. The Output window then says `[Publish]` with a list of what is still **TO DO**. It cannot see the points marked with * below.

Your imported models are in your older place, not in a new file from here. Copy them from there (Ctrl+C in the Explorer) and paste them into the new one. Only the files that are still missing have to be imported.

## 1. Put the last files into the place

- [ ] Import `LastStopWork.fbx` and `LastStopAttendant.fbx`
- [ ] * Delete the old `LastStopPeople` and `LastStopCustomers`, and import both files again: their faces are new, their mouths are no longer see-through while they talk, and Maren can hold her cup at a slant. How: [PROPS.md](PROPS.md)
- [ ] Upload the newest `NightSounds.ogg`: [ATMOSPHERE.md](ATMOSPHERE.md#the-one-upload)
- [ ] * If you have an older `NightSounds` in the place, delete it first. The game cuts its sounds out of the file by time, so an old one plays the wrong pieces
- [ ] Save each imported model as a file in `assets`. Then no future version of the place needs the imports again

## 2. Publish it for yourself only

- [ ] **File > Publish to Roblox**. Leave it private
- [ ] Server size: **4 players**
- [ ] Avatar type: **R15**
- [ ] * Devices: computer, phone and tablet. Leave console off: nobody has tried it
- [ ] **Enable Studio Access to API Services**: on. Play in Studio, and look for `Progress can be saved` in the list
- [ ] * Private servers: free, or off. The game sells nothing, so leave paid access off too
- [ ] * Owner: you, not a group. The sounds belong to your account, and may be silent in a game of a group

## 3. Try it on real devices *

What the tests in this folder cannot answer. Each needs the published game, not Studio.

- [ ] The oldest phone you have: Night 1 to the end. Is it smooth in the store, on the road, in rain?
- [ ] A phone and a computer together: ready, serve, call out, one gets caught, the other helps them up
- [ ] Leave in the middle of a night and come back. Coins and level are still there
- [ ] Let a phone lock its screen for a minute, then go on
- [ ] Night 1 with somebody who has never seen the game. Say nothing. Where do they get stuck?
- [ ] Customers speak. If not, look in the Developer Console (F9) for `[Voices]`
- [ ] Watch the Developer Console for red lines, on the server side too

Then the real test: **four people, Nights 1 to 4.** How hard the game is has only ever been tried by robots.

Roblox also lets you invite a few people before the game is public (*early testers*). They must be friends or members of your group.

## 4. The content form (Maturity & Compliance)

Roblox checks the answers, and can take the label away if they are wrong. **Go by the words of the form itself, not by mine.** What is in the game:

| Asked about | What the game has |
|---|---|
| Fear | **Yes, often.** Dark places, being hunted, ghosts, three disfigured creatures, and **sudden faces with a scream: when a player is caught, and two or three times in every night, from Night 1 on**. They can be turned off, but answer as if they are on |
| Violence | A creature grabs a player, who falls and can be helped up. No weapons, no wounds, nobody is killed on screen |
| Seen how close | First person, so **close up** |
| Blood | None. The rust, oil and red paint in the back room are not blood, but look at them once with the question in mind |
| Alcohol, tobacco, drugs | None. The shelves sell soda, snacks, milk, noodles, batteries |
| Gambling, random items for money | None |
| Bad language, romance | None |
| Things for sale | None. Coins are only earned by playing |
| Players make or write something others see | No, only Roblox's own chat |

Choose the higher answer when you are in doubt. A lower label that is taken away costs more than a higher one.

**Who can then play** depends on Roblox's rules, and they changed in autumn 2026. As far as I could find out: one confirmation question opens a game to players of 16 and over, and younger players need the full form, and something from you as the owner (identity check, and a subscription or a fee). I could not open Roblox's own pages from here, so **read what the Creator Dashboard says before you pay for anything.**

## 5. The page of the game

- [ ] Name: `LAST STOP: NIGHTMARE`
- [ ] Icon: `LastStop-icon.png`
- [ ] Thumbnails: the five `LastStop-thumbnail` pictures, in the order of their numbers
- [ ] Genre: Horror
- [ ] Description:

```
The highway moved in 1989. Someone still pulls in.

Run a lonely gas station from midnight to 6 AM, alone or with up to 3 friends. Scan, stock, pump fuel, pour coffee, fix cars, hand out motel keys.

And look closely. Some customers are not people.

- Learn the rules in the Handbook. Then decide: serve, refuse or report
- Remember your regulars. One night, somebody only looks like them
- Lights out? Restart the generator before something finds you
- Hide, stay quiet, help your friends up
- 7 nights, a story to piece together, and more than one ending
- Pick a job: the till, the coffee counter, the motel desk or the garage

1-4 players. Computer, phone and tablet.

Contains darkness, creatures and jumpscares from the first night on. You can turn the jumpscares off in Options.
```

**The pictures are drawn from the game's own models and places, but by Blender, not by Roblox.** Shadows and fog look better in them than in the game. Before you go public, take two or three screenshots on a good computer and put them among the thumbnails, so that nobody feels cheated.

## 6. Go public

- [ ] The `[Publish]` list has no **TO DO**
- [ ] Everything in part 3 went well
- [ ] Set the game to public
- [ ] Play the first night yourself, from the public page, on a phone

## After that

- [ ] Look at the errors in the Creator Dashboard on the first two evenings
- [ ] **Publishing again does not change servers that are already running.** Progress is safe if you restart them: the game saves when a server closes
- [ ] Keep a copy of the place file of every version that you publish
- [ ] Never rename the store of saved progress in `ProgressConfig.luau`. Everybody would start again from nothing

## Tidy up

- [ ] Delete the Roblox key `LastStopSounds` (Creator Dashboard > Open Cloud > API Keys). Its work is done
- [ ] Remove the secret for `apis.roblox.com` from the *Default* environment of Claude Code
