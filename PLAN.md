# Yard by Yard Fueling: v1 plan

An iPhone app where an ultramarathon athlete and their crew track what the athlete takes in, loop by loop, against the athlete's own fueling plan. It is a tracker. It does not give nutrition or medical advice.

## Decisions

- iPhone only, for both athlete and crew. Built with SwiftUI.
- Works for all ultras, not just backyard format.
- Set up before the race, used during it.
- Fully usable with no signal.
- The main purpose is tracking macros per loop (or stop, or hour): carbs, sodium, potassium, magnesium, fluids, calories and caffeine.
- The athlete must enter their fueling plan before the race can start.
- No stock tracking. The app assumes there is always enough food.
- Look: the "Night trail" design (rolling hills, a headlamp beam, large condensed lettering). The layout stays the same all day. The font is Verdana. Setup screens are centered under an illustrated trail, with a progress line and "N more to go" at the top. A runner moves along the trail as questions are answered. Only the colors change: all purple at night (including the buttons, which are dark purple with white text), pink and orange at sunrise and sunset, "Golden morning" in the daytime (golden sky, coral hills, pink buttons, no purple). Every screen follows the time of day, including the opening screen and setup, using the race's town when there is one and the phone's clock otherwise. They blend gradually with no sudden switch, and text and buttons must stay readable at every point in the blend.

## Step-by-step checklist

Checked steps were confirmed on December 24, 2026. This list is the source of truth. If another section disagrees, this one wins.

### 1. Open the app for the first time
- [x] Welcome screen: name, a runner on a trail, and one line on what the app does
- [x] First-time users never see the race list
- [x] Choose **I'm racing** or **I'm crewing**
- [x] No account needed yet

### 2. Race details, one question at a time with a progress bar
- [x] Race name, date, start time and town. The race name can be picked from a list built into the app (Western States, Leadville Trail 100, Badwater 135, with more added in updates); picking one fills in the name, town, kind and distance, and the athlete still sets the date and start time. Any other race is typed in. The town is only used to work out sunrise and sunset. Added December 25, 2026.
- [x] Race type: distance, fixed time or backyard, with the distance of each loop on the same screen, in miles or kilometers. A backyard loop is filled in as 4.17 miles. Distance races also ask for the race distance.
- [x] Track by: loop, aid station, time or no split
- [x] Optional reminder if nothing is logged for a chosen length of time

### 3. What are you fueling with?
- [x] Scan the barcode with the phone's camera (before race day; needs internet)
- [x] Photograph the nutrition label
- [x] Type it in: carbs, sodium, potassium, magnesium, fluids, calories and caffeine per serving
- [x] Star one or more favorites, so they are suggested more often. Can be changed later in Foods.

### 4. The fueling plan (required before the race can start)
Updated during the walkthrough on December 24, 2026.

**Carbs and sodium per loop**
- [x] The athlete sets their own carb (g) and sodium (mg) targets per loop. Both can change from a later loop.
- [x] The app suggests combinations of the athlete's own foods that come close to both targets, showing the totals for each

**Anything on a schedule**, such as sodium pills, electrolytes or carb powder:
- [x] How much: by serving (2 scoops, 1 pill) or by macro (200 mg of sodium)
- [x] How often: every so many hours, every so many loops, or only certain loops, with a starting point
- [x] Where: at the stop, or carried on the loop

**Caffeine times** (its own question, just before the schedule, which then lists everything including caffeine):
- [x] The athlete picks the clock times they want caffeine, which food or drink, and how many. Caffeine is not a per-loop goal.
- [x] It can be left empty

**Review the plan** (last step before inviting crew):
- [x] Goals, schedule and caffeine can each be edited right on this page, then **Looks right** confirms the plan

The targets and schedule continue until the race ends.

### 5. Before race day
- [x] Sign in with Apple, then invite crew by private link or QR code
- [x] Crew joins and can see the full plan

### 6. Race day
- [x] Before the start: the fueling plan, with nothing to take on loop 1
- [x] **Start race** button; the start time can be corrected
- [x] The race, each loop and each break are timed. **Athlete is in** starts the break. In a backyard race the break ends when the next loop starts; in other races it ends with **Athlete is out**. Added December 24, 2026.
- [x] Main screen shows this loop's carbs and sodium against their targets, plus all other macros

### 7. "Athlete is in"
Simplified on December 24, 2026. This screen must stay simple: crew uses it tired, in the dark and in a hurry. New features do not go here by default.

- [x] The loop they are on, in large type
- [x] The carb and sodium goals for that loop, from the intake, with a bar showing what's logged
- [x] **One** combination of the athlete's foods that comes closest to the goals, with the loop total it leads to and one large **Log this** button
- [x] **Show another** swaps the suggestion for the next one, on the same page
- [x] **Let me pick**: set how many of each food they had, with the loop total updating, or type something new. Notes and feeling tags (nausea, low energy, cramping, hot, cold, feeling good) are here too.
- [x] One line at the bottom with anything scheduled for that loop, such as a sodium pill or carb powder, plus caffeine if one of the athlete's caffeine times falls in that loop, logged with one tap

### 8. Log
- [x] Chart of any macro for every loop, with the carb and sodium targets marked
- [x] List of entries by loop, with time and who logged them
- [x] Correct or delete an entry
- [x] Times: how long each loop and break took, with averages. Any time can be corrected.

### 9. Finish
- [x] **End race**, with a confirmation
- [x] Every macro for every loop, with carbs and sodium against their targets
- [x] Race totals and per-hour amounts
- [x] Distance covered and hours, at the top of the summary
- [x] Race saved in a short list with the distance of each race; entries can still be corrected
- [x] **End race** stays on the Crew tab

### Left out on purpose
- Water bottle size (water amounts are set in the plan)
- A separate step for checking or changing a single loop (use "only certain loops")
- Hourly averages and food buttons on the main race screen; logging happens after "Athlete is in"
- Stock tracking

### Still open
- [x] Design approved in round 3 of the run-through, December 24, 2026
- [ ] Where shared races are stored (see Sync). Needed before crew sharing is built.

## Rules

- Nothing is planned for loop 1. It has no targets, scheduled items, suggestions or "carry" list. Fueling starts when the athlete comes in from loop 1, and schedules can start at loop or hour 2 at the earliest. Anything eaten on loop 1 can still be logged. For aid station or time tracking, the same applies to the first section.
- Every log can be undone.
- The race can start with no crew. The athlete can log alone.
- With **No split**, goals and schedules work per hour, and the totals show the race so far. Decided December 24, 2026.
- Goals start empty in setup, so the app never seems to recommend a number.
- When tracking by time or with no split, the race screen has a **Log food** button in place of **Athlete is in**.
- The app works out sunrise and sunset from the race's town, so colors change on time without signal or location tracking. A setting keeps day or night colors on.
- Everything logged after "Athlete is in" counts toward the loop shown on the screen, which is the one about to start. Scheduled items, carried or not, are logged together when they are handed over. If the athlete doesn't finish something, crew corrects it in the Log.
- The athlete sets every target. The app suggests combinations only from the athlete's own foods, to reach the athlete's own number. It never recommends a target and never interprets how the athlete feels.
- Suggestions count what is already logged for that loop and carbs still to come from scheduled items such as carb powder. For example, with a 75 g target and 25 g of carb powder due, they aim for 50 g of food.
- Sodium counts everything together: food, pills, electrolytes and drinks. If sodium is still short, the app shows the amount but never tells the athlete to take extra pills.
- A combination counts as a match when the loop total is within 10 g of the carb goal, and within 15% (or 75 mg, if larger) of the sodium goal. If fewer than three match, the app adds the next closest and labels them "Next closest to the goals". These limits are a starting point to test with real athletes.
- Matches are ranked by how close they are to both goals. The list favors variety, so the options aren't near copies of each other.
- Foods with caffeine are left out of suggestions and only come up at the athlete's caffeine times. They can still be logged any time with **Let me pick**. Carbs and sodium in the planned caffeine item count toward that loop.
- Suggestions use whole servings and prefer fewer items. Setup shows a few ideas; "Athlete is in" shows only the best match, and **Show another** steps through the rest.
- The same combination is never suggested two loops in a row unless nothing else fits, and is less likely for two loops after that.
- Starred favorites are suggested more often, about half to two thirds of loops in testing. Any food tends to rest after two loops in a row. Both rules may move a suggestion a little further from the targets (up to about 8 g of carbs in the prototype).
- If two phones both tap "Athlete is in" for the same arrival, the app must not create two loops.
- Totals clearly show when an item is missing nutrition information.
- Without signal, a small line shows when the phone last updated, and logging continues.
- In a backyard race, one loop is one hour. In other races, hourly items follow the race clock, so an item may be due several times in a loop or not at all. The app estimates the next loop's length from recent loops to say what to send out. This needs testing with real race times.
- Aid stops are numbered automatically and can be renamed. The app does not use GPS.

| | Athlete | Crew |
|---|---|---|
| Log, edit and undo entries | Yes | Yes |
| Add and edit foods | Yes | Yes |
| Change the fueling plan, before or during the race | Yes | Yes |
| Start or end the race, mark the athlete in | Yes | Yes |
| Create the race, change its details | Yes | No |
| Invite or remove people | Yes | No |
| Delete the race | Yes | No |

## Data

- **Race**: name, scheduled and actual start, end time, format, tracking style, loop or race distance, town, alert interval
- **Loop target**: race, carbs (g), sodium (mg), starting loop
- **Caffeine time**: race, date and time, food, amount
- **Scheduled item**: race, food or water, amount, schedule (every N hours, every N loops, or chosen loops), starting point, carried or at the stop
- **Segment**: race, order, label, start and end time
- **Food**: race, name, serving, favorite or not, and calories, carbs, sodium, potassium, magnesium, caffeine and fluid per serving
- **Entry**: race, segment, item (food, water or unpacked food), amount, time, who logged it. Editing the plan never changes the log.
- **Note**: race, segment, time, text and/or feeling tags, who added it
- **Member**: race, person, role (athlete or crew)

Macro totals are always calculated from the entries, never stored. Two offline phones can then both add entries without overwriting each other's totals. Each entry has a unique ID, so syncing twice cannot count it twice.

Two people can still log the same gel separately. If the same food is logged in the same loop by two people within 3 minutes, the app asks whether it was one or two. It never removes one by itself.

### When several phones are used at once

- With signal, a change on one phone should reach the others within seconds.
- Without signal, each phone keeps logging and sends its changes when it reconnects. Everything from every phone is kept.
- If two people change the same entry, the later change is kept on every phone. Order comes from a change counter, not the phones' clocks.
- A deleted entry stays deleted on every phone.
- Two "Athlete is in" taps for the same loop count as one.
- A phone with no signal can't see what others logged until it reconnects, so crew should agree on who logs when signal is poor.

This logic is built and tested in `YardCore`. Sending changes between phones is phase 2.

## Barcode scanning

Looking up a barcode needs an internet connection, so foods should be scanned before race day. Results are saved on the phone. Without signal or a match, the user photographs the label or types it in. Label photos are read on the phone and never uploaded. Only the barcode number is sent to the food database, never anything about the athlete or race. Planned: Open Food Facts first, then USDA as a backup for snacks. In testing, Open Food Facts had BPN Go Gels and common snacks and drinks, but few RAW Nutrition products, and caffeine was almost always missing. The app must show caffeine as "not listed", never as 0, so the athlete adds it from the label. License terms still need checking before launch.

## Sync: decision needed before phase 2

App Store guideline 5.1.3(ii) says apps "may not store personal health information in iCloud." Apple does not define that term there, and a food, water and sodium log might count. Recording how the athlete feels, such as nausea, makes that more likely.

| | iCloud (CloudKit) | Hosted database + Sign in with Apple |
|---|---|---|
| App Review risk | Possible rejection under 5.1.3(ii) | Avoids that rule |
| Security work | Less: no server or accounts of ours | More: access rules and accounts are ours to get right |
| Android later | Difficult | Possible |
| Running cost | Little or none | Possible monthly fee |

**Recommendation: hosted database with Sign in with Apple.** Phase 1 is the same either way.

## Security requirements

- No passwords of our own; Sign in with Apple only.
- The server checks race membership on every read and write, with automated tests proving non-members are refused.
- Invites expire, can be revoked, and are hard to guess. The athlete can remove crew.
- Encrypted connections; on-device data uses iOS file protection; sign-in tokens live in the Keychain.
- No secret keys in the app or in git.
- No ads, third-party tracking or location.
- In-app account and data deletion.

## Phases

1. **Single phone, offline**: setup, foods (typed, then barcode), fueling plan, logging, notes, alert, per-loop macros, totals, history, summary. Done when it survives a long training run in airplane mode.
2. **Crew sharing**: sign-in, invites, sync. Done when two phones log offline, reconnect, and agree.
3. **Beta**: TestFlight with real athletes and crews, ideally at a race.
4. **App Store**: security review, privacy policy, privacy disclosures, account deletion, screenshots, submission.

## Not in v1

Android, Apple Watch, several athletes per race, file export, stock tracking, copying foods to a new race, recommended targets, Strava or Apple Health connections.

## Needed

- Xcode, for the phase 1 screens. The logic in `YardCore` runs without it: `cd YardCore && swift run yardcheck`
- Apple Developer Program membership (about $99/year), for phase 2 onward
