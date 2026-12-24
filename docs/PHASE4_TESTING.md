# Phase 4: Studio test checklist

Keep the **Output** window open. Copy me any red text, and any orange line that starts with a name in brackets, such as `[Attendant]`.

**New since the campaign:** a new player starts at Night 1, which has only two rules and no events. For the tests below, open the **Test menu** in the lobby, press `Nights`, and choose *Endless night*: it has everything.

## Playing with several players on one computer

1. In the testing dropdown at the top of Studio, choose **Server & Clients** and 2 clients. Then press Play.
2. Studio opens one window for the server and one for each player.
3. Closing one player's window is a disconnect. **End Session** closes everything.

Test shifts last 5 minutes, so goals are small. For a real night, set `TestShiftSeconds` on **Workspace** to 0. The **Test menu** button is at the bottom right, and on a phone at the bottom left.

## Crew list

- [ ] On a computer it is open at the right. The *Crew* button closes and opens it.
- [ ] It shows what your teammate is doing: at the register, on the cameras, hiding, down.
- [ ] Start `Blackout` and `UnlockedDoor` from the Test menu. Both appear under *To do* and go away when fixed.
- [ ] It never covers the register, the clock or a message.

## Call-outs and marks

- [ ] Press *Call out* and pick each message. The other window shows it, and it floats above your head.
- [ ] *Watch this one* next to a customer: the other window shows "Marked by ...".
- [ ] On the cameras, click a customer to mark them. Click them again to remove the mark.
- [ ] **On the phone emulator, tap a customer on the cameras.** If the wrong customer or nobody is marked, tell me. Roblox's documentation does not say exactly how it measures taps, so this is the one thing here I most need you to check.

## Goals, pay and titles

- [ ] Three goals are listed. The numbers go up as you work, and a message appears when one is reached.
- [ ] The results screen shows the station on the left and the crew on the right. Everything fits, on the phone too.
- [ ] Both players earned the same if both worked all night.

## Leaving, coming back, standing still

- [ ] Close one window mid-shift. The other player is told and can keep playing.
- [ ] Stand still for 2 minutes with one player. The crew list says *away*. Move, and it is gone.
- [ ] In the lobby, leave one player idle for 2 minutes. The other can start the shift alone.
- [ ] Leave someone at the register without pressing anything for 12 seconds. The other can take over.

## With real people, if you can

A published private test, with a phone and a computer in the same game, shows what Studio cannot.

- [ ] 3 or 4 players: still smooth on the phone?
- [ ] Someone joins in the middle of a blackout or a chase. They see what everyone else sees.
- [ ] Someone loses their connection and joins again. Their hours are kept.

## Tell me how it feels

- Did you talk to each other? What about?
- Was there always something to do for everyone, or did someone wait around?
- Did you ever look at the goals and change what you did?
- Alone, is it still fun?
