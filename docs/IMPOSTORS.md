# The false regulars

From Night 4 on, somebody may walk in who **looks exactly like a person you know**: the same face, clothes, voice and walk. One thing about them is wrong. Players have to remember who the real person is.

It is rule 5 of the Handbook: **People you know do not change.** Whoever breaks it is reported at the register, or by walking up to them, like any other.

## How players can tell

Four ways, and no text, mark or number on the screen ever says it.

| Way | What to do |
|---|---|
| **Two places at once** | Look at the place of the real one, on foot or on the cameras. Or ask the crew. If Arthur sits in the motel office, the Arthur at your counter is false |
| **From the road** | Regulars come from their own place, once a night. The false one walks in from the road like a stranger |
| **What they say or buy** | The Handbook has a page, *People you know*, with one line for each of the eight |
| **What they do** | Mr. Briggs answers at once. Elena hurries. Maren's cup is at a slant. Dale's radio is silent when you walk past |

| Looks like | The first time | The next time |
|---|---|---|
| Arthur | Says that Room 14 is empty | Buys soda and chips |
| Tomasz | Buys milk and candy, and says he always does | Says that the storm is over |
| Maren | Her cup is at a slant | Calls nobody "hon" |
| Ray | Says that Bay 3 is open | Buys milk and noodles |
| Elena | Hurries | Wants to wake the guests |
| Mr. Briggs | Answers at once | Buys jerky and soda |
| Sienna | Says that the tow truck came | Buys milk and candy |
| Dale | His radio is silent | Buys milk and noodles |

Everything else about them is right. A test checks that: whoever buys the wrong thing buys something the real one never buys, and nobody else does.

## When

| Night | Who | Why |
|---|---|---|
| 1 to 3 | Nobody | Players meet the real ones first. The Handbook has torn pages where rule 5 will be |
| 4 | Mr. Briggs | The easy one: the real Mr. Briggs sits in the same room |
| 5 | Elena | The real one is at the motel, between the doors |
| 6 | Arthur, and later Maren | Arthur can be checked at the motel. Maren is not here that night, so only her habits help |
| 7 | Nobody | None of the real ones is there either |
| After the story | One or two, by chance | |

They take the place of a stranger, so there is not more work than before.

## What happens

| You | Then |
|---|---|
| **Report it by rule 5** | "Almost." It leaves, and it counts like every right report |
| **Refuse it** | The same, for less reputation |
| **Serve it** | "You did not even look." It walks to the real one and stands beside them. As soon as nobody looks at the two, on foot or on a camera, **both are gone**. The crew hears that somebody is missing, and the real one stays away for two nights |
| Serve it, but keep looking at the two for about 40 seconds | It gives up and leaves. The real one is safe |
| **Refuse or report the real one** | They are hurt, leave by the road, and stay away for two nights |

The results name each mistake: *One was not Mr. Briggs. It answered at once (rule 5).*

Nobody is lost for good, and no guest of the story can be. Pages, endings and coins do not depend on the regulars.

## For crews without voice chat

*Call out* has a fifth button from Night 4 on: **Who is here.** It tells everybody which regular is near you, such as "Robin: Arthur is here with me". The server looks who it is, so nobody can lie with it.

## How it is built

| File | What |
|---|---|
| `src/shared/Config/ImpostorConfig.luau` | Who comes when, what is wrong with each, what they say, how long somebody stays away. **Change things here** |
| `src/shared/Logic/Impostors.luau` | The rules, without Roblox, so that tests can run them |
| `src/server/Services/ImpostorService.luau` | Who comes tonight, what a served one does, who was hurt or taken |
| `src/server/Services/CustomerService.luau` | `impersonate` brings one in, but never while the real one is on their feet |
| `src/server/Behaviours/Shopper.luau` | What it does in the store, and how it goes to the real one |

The server alone knows which is which. The body carries no mark for it. Two attributes, `Tips` and `Silent`, say how the cup is held and whether the radio answers, because a device has to show that.

## Known limits

- **Who stays away is remembered by the server, not saved.** When everybody leaves and the server closes, they are all back. It is one crew's story, and two players of the same crew could have different ones.
- The server knows which way a player's body looks, not the exact view. Standing beside somebody and turning away counts as not looking.
- Who has all eight habits by heart finds each of them. That is meant. On nights after the story the second kind comes too.

## Studio checklist

- [ ] Play a shift with *TestCalm* on. Press `Resident:Everyone`, then `False:Next` in the test menu. Each press brings the next of the eight.
- [ ] Serve one. Follow it to the real one, look at both for a while, then turn round and look again. Both should be gone.
- [ ] Report one by rule 5. The real one is still at their place.
- [ ] Refuse a real one, sent by `Regular:Next`. They are not there on the next two nights.
- [ ] Maren: can you see that the cup is at a slant? **For this `LastStopPeople.fbx` has to be imported.** The plain body has no cup.
- [ ] Dale: walk past the false one. No radio.
- [ ] Night 4, a real night with a friend: does Mr. Briggs work as the first one?
- [ ] On a phone: five rules in *Report*, and *Who is here* under *Call out*.
