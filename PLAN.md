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
- Look: the "Night trail" design (rolling hills, a headlamp beam, large condensed lettering). The layout stays the same all day. The font is Verdana everywhere, except the app's name in the logo and the launch animation, which use Barlow. Sign-in and Home are the launch animation's purple (#B757EB), with a runner on the trail. Every other screen follows the time of day, and the sun or moon in its picture moves with it. Forms are left-aligned, with a progress line, and related answers share one card. The main button is purple at night, lilac around sunrise and sunset, and burnt orange on the cream of daytime: never orange on purple, and never white. There are four text sizes (13, 16, 26, 56) and one corner shape. The race clock and carbs use the largest size. Through the day, only the colors change: all purple at night, pink and orange at sunrise and sunset, "Golden morning" in the daytime (golden sky, coral hills, no purple). The time of day comes from the phone's clock. They blend gradually with no sudden switch, and text and buttons must stay readable at every point in the blend.

## Screen redesign, December 28, 2026

Agreed screen by screen with the product owner. **Where the checklist below disagrees, this section wins.** The app builds and its tests are listed under "Needed". It still has to be tried on a real phone.

- **Getting started:** the launch animation blends into the first screen. Sign in with Apple, or continue without an account. Home shows "I'm racing", or "Continue <race name>" when a race is set up. "I'm crewing" says "Coming soon". A Home button is on every screen except during a race.
- **Athlete profile:** five pages, filled in once before the first race. Name, date of birth, body weight and an answer about allergies are required. Each race gets its own copy, which can be changed for that race only.
- **Race setup:** race details on one page, then the kind of race, tracking, foods, goals and one schedule page that includes caffeine. A backyard race skips the tracking question. Everything is added on the foods page: food, drinks, gels, electrolytes, caffeine and powders. The schedule page lists the supplements already added, and nothing is added or scanned there. Searching by name suggests foods while typing, from a list in the app, and the serving size can be picked. Brands are one tap further. The plan page lists anything missing first and shows the plan loop by loop.
- **Goals:** still set by the athlete and never filled in from a recommendation. A new race starts from the last race's goals. Typical ranges are shown with their source, marked "Recommendation only, not medical advice".
- **During the race:** the goals for the loop being prepared in a small strip at the top, then the clock, what to have ready (food, what to take before going out, and what to carry), and one large button. The Race page never scrolls: it packs closer until everything fits, down to the smallest iPhone. A backyard race counts down to when the loop closes, and the phone alerts 10 minutes before. Changing the start time, goals or plan is in a small menu.
- **"Athlete is in":** feelings, then three separate cards, each logged on its own: the food to eat for the loop; the bottle for that loop, which is water on every loop plus the carb powder and electrolytes the schedule calls for; and anything else on the schedule, such as caffeine and pills. The bottle size is set once with the schedule. Anything not taken can be unticked first. Then bathroom and a note.
- **Log:** one short card per loop with the carbs taken in, no goals, and an **Edit** button that opens everything about that loop; or a chart, which marks the goals. **Settings** replaces the Crew tab: reminder, colors and End race.
- **Afterwards:** the summary leads with loops, distance and time, then how many loops met the carb goal.

Stage 2, still to be planned together: the post-race analysis with Apple Health (see `REQUIREMENTS.md`, section 6).

## Step-by-step checklist

Checked steps were confirmed on December 24, 2026. This list is the source of truth. If another section disagrees, this one wins.

### 1. Open the app for the first time
- [x] Welcome screen: name, a runner on a trail, and one line on what the app does
- [x] First-time users never see the race list
- [x] Choose **I'm racing** or **I'm crewing**
- [x] No account needed yet

### 2. Race details, one question at a time with a progress bar
- [x] Race name, date, start time and town, typed in (no race lookup). The town is only used to work out sunrise and sunset.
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
- Goals start empty in setup, or from the last race's goals. The app may show typical ranges with their source, but never fills them in.
- When tracking by time or with no split, the race screen has a **Log food** button in place of **Athlete is in**.
- The app works out sunrise and sunset from the race's town, so colors change on time without signal or location tracking. A setting keeps day or night colors on.
- Everything logged after "Athlete is in" counts toward the loop shown on the screen, which is the one about to start. Scheduled items, carried or not, are logged when they are handed over, apart from the food. If the athlete doesn't finish something, crew corrects it in the Log.
- The athlete sets every target. The app suggests combinations only from the athlete's own foods, to reach the athlete's own number. It never sets a target and never interprets how the athlete feels.
- Carb powder is its own thing and never counts toward the carb goal, which is for food. With a 75 g target and 25 g of carb powder due, suggestions still aim for 75 g of food. The powder's carbs are shown separately in the stop page, log and summary. Its sodium still counts toward the sodium goal. Other scheduled items count toward the goals. Decided December 29, 2026.
- Sodium counts everything together: food, pills, electrolytes and drinks. If sodium is still short, the app shows the amount but never tells the athlete to take extra pills.
- A combination counts as a match when the loop total is within 10 g of the carb goal, and within 15% (or 75 mg, if larger) of the sodium goal. If fewer than three match, the app adds the next closest and labels them "Next closest to the goals". These limits are a starting point to test with real athletes.
- Matches are ranked by how close they are to both goals. The list favors variety, so the options aren't near copies of each other.
- Foods and drinks with 10 mg of caffeine or more in a serving are left out of suggestions, show under Caffeine on the schedule page, and only come up at the athlete's caffeine times. Less than that is a trace, such as in chocolate, and can be suggested. They can still be logged any time with **Let me pick**. Carbs and sodium in the planned caffeine item count toward that loop.
- With nausea, a suggestion is one or two small items. If those can't reach the carb goal, the closest are shown as "Next closest to the goals".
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

Looking up a barcode needs an internet connection, so foods should be scanned before race day. Results are saved on the phone. Without signal or a match, the user searches by name, photographs the label or types it in. Label photos are read on the phone and never uploaded. Only the barcode number or the words typed into search are sent, never anything about the athlete or race. Barcodes use Open Food Facts. Search uses a USDA food list that is part of the app (`PlainFoods.json`, SR Legacy, public domain), so it's instant, works without signal and needs no key. Its first foods have everyday names and are the ones athletes use most. Brands come from Open Food Facts, which doesn't allow a search with every letter, so they wait for a tap. In testing, Open Food Facts had BPN Go Gels and common snacks and drinks, but few RAW Nutrition products, and caffeine was almost always missing. The app must show caffeine as "not listed", never as 0, so the athlete adds it from the label. License terms still need checking before launch.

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

Android, Apple Watch, several athletes per race, file export, stock tracking, recommended targets, Strava. Apple Health comes with stage 2.

## Needed

- Xcode, for the phase 1 screens. The logic in `YardCore` runs without it: `cd YardCore && swift run yardcheck`
- Apple Developer Program membership (about $99/year), for real Sign in with Apple and phase 2 onward. Until then the Debug build leaves out the Sign in with Apple permission, because free accounts cannot use it. After joining, set Code Signing Entitlements for Debug back to `YardByYard.entitlements`.
