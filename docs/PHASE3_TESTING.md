# Phase 3: Studio test checklist

**Approved.** Kept for reference. One rule has changed since: if the last player standing disconnects, the others now get one second chance.

Keep the **Output** window open. Copy me any red text, and any orange line that starts with a name in brackets, such as `[Attendant]`.

**There is no sound yet.** Every sound is an empty slot, so judge the scares by what you see. To add one, find it in the Creator Store and paste its id into `src/shared/Config/SoundConfig.luau`.

## The Test menu

In Studio, a **Test menu** button appears during a shift. It starts any event, makes the next customer an anomaly, or puts you down.

To try one thing at a time, tick the `TestCalm` attribute on **Workspace** before pressing Play: nothing strange happens unless you ask for it. Untick it for a real night, and set `TestShiftSeconds` to 0 for the full 18 minutes.

## Customers who are not people

Use `Tell:` for each one. The question is always: *could you notice it, without it being obvious?*

- [ ] `NoSteps`: slides across the floor without moving its legs.
- [ ] `FacesAway`: waits at the counter with its back to you.
- [ ] `KnowsName`: says your name.
- [ ] `WrongOnCamera`: normal in the store, a black shape on the cameras.
- [ ] Ordinary customers never slide, not even for a moment when they stop.

## Handbook and decisions

- [ ] Open the Handbook from its button and from the counter. Is it clear without me explaining it?
- [ ] Report from the register, and by walking up to a customer (F, or Y on a gamepad). Check both prompts are easy to tell apart.
- [ ] Try the right rule, a wrong rule, refusing, and reporting a real person. The messages make sense.
- [ ] Serve an anomaly on purpose. Nothing is said, and the results screen explains it.

## Cameras

- [ ] The desk in the security room shows all four cameras. Each picture is useful, not a wall or a ceiling.
- [ ] Leave with the button and by being put down. Your own view comes back every time.

## Events

Start each one from the Test menu.

- [ ] `Blackout`: dark but walkable, with red emergency lights. The generator in the backroom restores power.
- [ ] `CameraInterference`: static on the cameras. Reset it at the desk.
- [ ] `UnlockedDoor`: the rear exit opens. Close it.
- [ ] `MissingStock`: two shelves are empty.
- [ ] `DarkCar`: arrives with no headlights and looks different from other cars. Leave it alone and it drives off.

## The Attendant

- [ ] It appears far away and stands still. You can tell it is not a customer.
- [ ] It walks through the store without getting stuck, sinking into the floor or going through walls.
- [ ] Hide in the locker, the crates and the dumpster. You can see out of each.
- [ ] Let it see you: it stares first, and then you can outrun it. **Try this on a phone.**
- [ ] Alone: you get up by yourself the first time. The second time, the shift is lost.
- [ ] Two players: help the other one up.

## Phone emulator

- [ ] Report, Handbook, cameras and the hiding screen are easy to tap, and nothing covers the thumbstick or jump button.
- [ ] A blackout is not too dark on a real phone.
- [ ] Still smooth while the Attendant is walking.

## Tell me how it feels

- Did you ever feel unsure about a customer? Was it a good kind of unsure?
- Were you ever caught and did not know why?
- Too many events, too few, or right?
