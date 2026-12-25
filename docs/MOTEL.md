# The motel desk and the rooms

A job for a player. Guests come to the office and ask for a room. Somebody of the crew hands over the key, and makes the bed when they are gone. Nobody has to sign up: whoever is free walks over.

## What a player does

1. **A bell rings**, and the crew list says **Motel desk, 1 waiting**. The guest says which room they want, and so does the prompt.
2. **Take that key** from the board behind the desk, and **hand it over** at the desk. They pay $18.00.
3. The guest walks to the room, goes in and shuts the door. After a minute or two they come out and leave.
4. **Change the linen:** take a pile from the cart outside and use it at the door of that room. Only then is the key back on the board.

| | |
|---|---|
| A room | $18.00 |
| Clean towels, if a guest calls for them | $3.00 tip |
| A guest who gives up at the desk | The same as at the register: -8 reputation |
| Towels nobody brings | No tip, and nothing else |

- **Three rooms: 11, 12 and 13.** If nobody changes the linen, the rooms run out, and no more guests come. Then a guest who is there takes any room that gets ready.
- **Room 14 has no key.** The notice on its door still says why not.
- A card on the board covers a key that is not there: *OUT* (a teammate has it), *TAKEN* or *NEEDS LINEN*.
- **The wrong key** costs nothing. The guest says the number again.
- Linen fills both hands, so nobody runs with it. A key does not. Taking the next thing puts the last one away, and the key back on its hook.
- Somebody who falls or leaves the game loses nothing for the others: the key hangs on the board again.
- Players do not go into the rooms. Everything happens at the desk and at the doors.
- Who did the most here can be named **Night clerk** after the shift.

## The guests

Truckers, locals and travelers, the same people as in the store. A guest comes **instead of** a shopper, so a night does not get busier. While they sleep, they do not count as somebody the crew has to look after.

They come from Night 3 on: the register first, then coffee, then this.

| Players | Of all visitors, want a room | Guests in a whole night, about | Waits | Calls for towels |
|---|---|---|---|---|
| 1 | 5 in 100 | 0 to 3 | 2.4 times as long as at the register | Never |
| 2 | 8 in 100 | 2 to 7 | 1.8 times | Every fourth |
| 3 | 12 in 100 | 7 to 8 | 1.5 times | Every second |
| 4 | 14 in 100 | 7 to 8 | 1.4 times | Every second |

The third column is what came in nine full nights of 18 minutes, played by simulated players. All ended with grade S or A. **Alone you can also ignore the motel:** two more nights where the player never went there ended with grade S too. With three or four players the three rooms are the limit, so changing the linen fast brings more guests.

These are robots that never get lost or distracted. Real players will let more guests walk out.

## Not everybody who wants a bed is a person

The rules of the Handbook count here too. **There is a fifth security camera now, "Motel Office"**, in the corner behind the desk, because one of the rules can only be seen on a camera.

- One that **faces away** stands with its back to the desk.
- One that **makes no steps** slides through the lot and the door.
- One that **knows your name** says it while it waits. First everybody hears which room it wants.
- One that **looks wrong on camera** does so on the fifth camera and in the parking lot.

Report it before you hand over the key. Afterwards it is too late, like at the register: it pays and thanks you like anybody, and you hear what it was after the shift.

## Arthur and Elena

Arthur does not hand out keys any more. He stands at the window on the guests' side and explains the job if you ask him about the desk. Elena still walks from door to door, but the linen is yours: ask her about the rooms.

## How it is built

| File | What |
|---|---|
| `src/shared/Config/MotelConfig.luau` | Prices, times, how often guests come. **Change numbers here** |
| `src/shared/Logic/MotelJob.luau` | Whose key is where and what each room needs, without Roblox, so that tests can run it |
| `src/server/Services/MotelService.luau` | The desk, the keys, the linen, the rooms and pay. All decisions are made here |
| `src/server/Behaviours/Lodger.luau` | What a guest does, from the road to the bed and back |
| `src/server/Customers/MotelThings.luau` | The key, the cards and the linen as parts |
| `src/client/Controllers/MotelController.luau` | The doors, and the bell |
| `src/shared/Load.luau` | What fills both hands: a box, a tray or linen |
| `tools/patch-map-rooms.luau` | Puts the marks into the map. Moves Arthur, and the linen cart by two steps, because it stood in the door of room 12. Safe to run again |

Devices send nothing but the press of a prompt. The server checks the distance, that a shift is on, that the player is up, which key they really hold and what the room needs. A guest pays once.

The front of the rooms is one model with its doors shut. While a door is open, a door of its own swings there, with black behind it. A guest who is inside stands behind the wall, where nobody can see them.

There is nothing new to import or upload. The bell is the chime of the store door, higher.

## Studio checklist

Open the test menu during a shift. **Motel:Next** brings a guest at once.

- [ ] The guest comes through the office door and stops in front of the desk, not in it.
- [ ] The number on the key in your hand can be read, and the hand looks right.
- [ ] The card on the board covers the key behind it.
- [ ] Hand over the wrong key first, then the right one.
- [ ] Follow the guest to the door. **Look at the moment the door opens:** the door that swings is plainer than the one of the model. Is the change too easy to see?
- [ ] Nobody can be seen in the room while the door is open, only black.
- [ ] Take linen, look down at it, and walk with it. Change the linen when the guest is gone.
- [ ] The desk, the guest book and the keys are close together: the prompt changes with where you look.
- [ ] The fifth camera: the guest is in the middle of the picture, and nothing is in the way.
- [ ] `Tell:FacesAway`, then `Motel:Next`. Report it from beside the desk.
- [ ] Two players: one at the desk, one with the linen.
- [ ] On a phone: all prompts can be tapped, and the run button is grey while you carry linen.
- [ ] The bell can be heard in the store, and is not annoying.
- [ ] Alone: is the walk to the motel worth it, or too far?

## Known limits

- **Nothing of this has been seen in Roblox Studio by me.** The rules ran in a simulated engine, and pictures were drawn from it with plain blocks instead of your models.
- The doors that swing are plain shapes in the colour of the real ones. Real ones would need a new model and an import.
- The keys on the board are part of its model and cannot be taken off, so a card hides them.
- Guests and Elena do not step aside for each other on the walk.
