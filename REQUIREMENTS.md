# Yard by Yard Fueling: Requirements

Status: draft, to be agreed with the product owner. `PLAN.md` holds the build order and what's done. This file holds what the app must do and why.

## 1. Vision

**Goal:** track every detail of the athlete's race, loop by loop, then use that data to tweak the athlete's plan to improve performance in the next race.

The app does two jobs:

1. **During the race:** the crew logs what the athlete consumes, how they feel, and how they look at each stop. The app shows the next step of the plan and suggestions. The athlete should need almost no thinking.
2. **After the race:** the app turns the logs and the device data into a short, evidence-based debrief with a few concrete changes for the next race. The athlete reviews and decides what to adopt.

Over several races, the app learns how this particular athlete responds, and the plan improves with it.

## 2. Users

| User | Role in the app | Phase |
|---|---|---|
| **Crew** (primary) | Sets up with the athlete before the race. Logs food, fluids, bathroom, feelings, and how the athlete looks at each stop. Follows the plan. | 1 (one phone), 2 (shared) |
| **Athlete** | Completes a one-time profile and a per-race setup before the race. Gives a short check-in before the race and, if able, once per loop. Reviews the post-race debrief. | 1 |
| Coach or race director | Not in scope yet. | Later |

**Design principle: the athlete should not have to think while racing.** Anything the athlete can't do when delirious must be done before the race (setup), by the crew, or be automatic.

## 3. Phases

- **Phase 1 (built, being tested on device):** one phone. Race setup, goals, foods and supplements by category, label capture, schedules, race timing, reminders, loop-by-loop logging, suggestions shaped by how the athlete feels, finish summary.
- **Phase 1b, stage 1 (screens, built December 28, 2026, being tested):** sign-in, the athlete profile and race intake (section 4a), the per-loop checks at the stop (section 5a), and a new look for every screen.
- **Phase 1b, stage 2 (next):** the post-race debrief (section 6), with heart rate and other device data from Apple Health. This covers Apple Watch, COROS and Garmin watches that share with Apple Health. Long training runs count toward learning too.
- **Phase 2:** crew sharing across phones. Needs a storage decision and an Apple Developer membership ($99/year).
- **Phase 3:** the app learns each athlete. Suggestions and plans improve race over race, using logs, feelings, and training data.

## 4. Core requirements

Each requirement needs a test that can say pass or fail. Short user stories are fine.

### Setup (before the race)
- Race name, place, kind (loops or distance), tracking (by time or by loop), and start time.
- Foods and supplements added and sorted into categories: food and drinks, electrolytes, caffeine, carb powder, and other supplements (gels and others).
- Carbs, sodium and calories are required on every saved food and drink. Enter 0 if there are none.
- Food, drinks and every kind of supplement are added in one place, the foods page. The schedule only assigns times to what's already there.
- Search suggests foods while typing, and nutrition follows the serving size the athlete picks.
- A food can be scanned, searched by name, photographed or typed in. If a search or scan finds nothing, photographing the label comes next.
- A food whose name matches one of the athlete's allergies shows a warning that says "Check the label". The app never says a food is safe.
- Goals per loop (carbs and sodium, and fluids if wanted), also shown per hour.
- Caffeine times and a schedule for electrolytes, caffeine, and carb powder.
- The setup ends with a plan review that shows everything the crew will need.

### 4a. Athlete profile and race intake

**One-time profile (set once, reused for every race):**
- Name, date of birth, and body weight (all required).
- Food allergies (an answer is required, and "None" counts) and dietary restrictions.
- Medical conditions and medications that affect fluid, salt, or caffeine.
- Stomach and gut history (past nausea, vomiting, or race-day issues).
- Caffeine tolerance (how much they normally take, and how they react).
- Favourite foods and drinks, and whether they start the race craving salty or sweet.
- Optional connection, in stage 2: Apple Health (heart rate, sleep, body weight, runs).

**Per race (set before each race):**
- Race details: name, place, date, start time, distance or length, and one optional overall cut-off for distance races. A backyard race has no cut-off question: the athlete is out if a loop isn't finished within the hour.
- Target finish time (optional, distance races).
- Goals per loop (carbs, sodium, fluid).
- Foods, supplements, caffeine, and the schedule (section 4).

**Requirements:**
- The profile is stored on the phone and reused. A race copies it and the athlete can edit it for that race only.
- Missing items are listed before the race, so the crew sees what still needs doing. Skipped allergies read "Not answered", never "None".
- Medical items stay on the phone until crew sharing exists. Then the crew the athlete chose can see the profile, including medical details, and nobody else.

### Race day, at each stop
- The crew can log food in one or two taps, from the plan or from a suggestion.
- The crew can log fluids, bathroom, and the quick checks in section 5.
- "How's <name>?" comes first, because it changes the suggestion. One tap records nausea, low energy, cramping, hot, cold, feeling good, and craving salty or sweet.
- Suggestions for the next loop reflect how the athlete feels.
- Reminders fire when nothing has been logged for the chosen time.
- Nothing logged is ever edited in place. A correction is a new entry, and totals come from the entries.

### Safety
- The app states that it isn't medical advice.

### Data
- Only the barcode, the words typed into a brand search, and the town name leave the phone. Signing in uses Apple's own service.
- The app never asks for sign-in during a race or needs a signal to open one.
- Label photos are read on the phone and not kept.
- Data survives the app being closed or swiped away.

## 5. Tracking: what to measure

The goal is to learn how each athlete responds, so the app records a fixed set of measures at each loop. Two sources keep the athlete's load low: the crew and the device.

### 5a. Crew, at each loop (logged at the stop)

Each loop, the crew records:

| Measure | How it's recorded | Why it matters |
|---|---|---|
| Food eaten (what, how much) | Logged in one or two taps. Totals come from the entries. | Carbs and calories against the goal |
| Fluids drunk (what, how much) | Quick entry | Fluid against the goal and the sweat estimate |
| Caffeine taken | Logged with the time | Total caffeine per day and sleep impact later |
| Planned items skipped | Tick each one missed | Shows what the athlete won't take |
| Urinated | Yes or no | Hydration |
| How they feel | One-tap buttons: good, low energy, nausea, cramping, hot, cold, craving salty, craving sweet | Drives suggestions, and pattern-finding later |
| Free-text note | Optional | Anything else the crew sees, such as urine colour, vomiting, energy, bloating, heartburn, pain or injury |

**Requirements:**
- Every entry has a time and the loop it belongs to.
- Each loop can be completed in under 30 seconds for a crew member.
- Missing entries are visible (for example, "no bathroom check logged this loop"), so the crew knows what is not yet recorded.

### 5b. Device data, automatic per loop (no tapping)

- **Heart rate:** average and maximum per loop, and drift (how much the average rises across the race at the same pace). Read from Apple Health when a watch is worn. A rising heart rate at the same effort can signal dehydration or heat stress.
- **Time on feet, distance, pace, and elevation gain** per loop.
- **Temperature and humidity** for the race town, from a weather lookup. Same privacy rule as the town: only the town name is sent.
- **Where it comes from:** Apple Health. Strava isn't used, because its API policy (June 1, 2026) doesn't allow this kind of analysis.

### 5c. Optional, per loop, if the athlete can

- Perceived effort (1 to 10).
- Body weight before and after the race (measures sweat loss, so the crew can estimate fluid and sodium needs). Done before and after, not during.

**Measures we leave out for now:** sweat sodium (needs a lab test; varies widely between people), and blood tests (not practical at an aid station). Revisit if athletes ask for them.

## 6. Post-race debrief (after the first race, and each race after)

The athlete sits down after the race and taps one button. The app runs the analysis and proposes changes for the next race.

**What the debrief does, in order:**

1. **Data check.** Shows what was logged, what's missing, and how complete each loop is. Says how much confidence the rest can have.
2. **What happened.** Per loop: food and fluid against goals, caffeine, bathroom, feelings, heart rate and drift, and pace.
3. **Changes for the next race.** 3 to 5 suggested changes, each with:
   - the change (for example, "start the carb goal at 60 g per hour, not 45 g");
   - the evidence (which loops, which logs, and what the numbers were);
   - the confidence (low, medium, or high, based on how many loops and races support it);
   - the reference for the default being changed (see section 7).
4. **Athlete decides.** For each change: accept, edit, or reject. Rejected changes are remembered so they are not suggested again without new evidence.
5. **Next race plan.** The accepted changes update the plan for the next race.

**Requirements:**
- The debrief uses the crew's logs first. The athlete's memory of the race is a secondary source, because it is less reliable during a race.
- The debrief runs offline once the data is on the phone.
- It never presents one race's pattern as a rule (see section 8).
- The debrief is clear about what it cannot tell, for example that it cannot measure sweat sodium.

## 7. Evidence behind the defaults

Every default the app uses (carb rate, fluid rate, caffeine limit, sodium) must have a source the app can show. Figures to be checked against the current source before they go into the app:

- **Carbohydrate intake during endurance events:** the International Society of Sports Nutrition position stand (2016) and later reviews by Jeukendrup suggest about 30 to 60 g per hour for events over 2.5 hours, and up to about 90 g per hour with multiple transportable carbohydrates (for example, glucose plus fructose). *To verify.*
- **Fluid:** the American College of Sports Medicine position stand (2007) recommends drinking to thirst and avoiding more than about 2% body-mass loss. *To verify.*
- **Caffeine:** about 3 mg per kg of body weight as an effective dose, with a daily ceiling around 400 mg for healthy adults (EFSA). Athletes with a heart condition, pregnancy, or a medication interaction need a doctor's advice. *To verify.*
- **Sodium:** depends on sweat loss, which varies widely between athletes. The app starts from the label-based goal and adjusts from the athlete's own history.

**Requirements:**
- The app shows typical ranges with their source, marked "Recommendation only, not medical advice". It never fills them in as goals. The ranges in the app are carbs 30 to 50 g and fluids 450 to 750 mL an hour (International Society of Sports Nutrition, 2019), and caffeine up to about 3 mg per kg at once and 400 mg in 24 hours (EFSA, 2015). Sodium has no range, because it varies a lot from person to person.
- A range is only a starting point. The debrief changes it only where the athlete's data supports the change.

## 8. Learning over time (Phase 3)

- Start with simple, explainable patterns: "nausea followed two sweet gels in a row," or "low energy came after a late caffeine time." Show the evidence, not only the conclusion.
- Needs several races before it says anything. Show how many loops back each pattern rests on, and don't present a pattern from one race as a rule.
- Suggestions change only where the athlete's own history supports it. The label-based defaults stay for new athletes.

## 9. Non-functional requirements

- **Offline:** everything works without signal, except barcode lookup, brand search, the first sign-in, the town lookup, and the weather lookup.
- **Battery and heat:** the app must still work on a phone that's warm and low on battery. Keep the screen simple, and avoid heavy work during a race.
- **Accessibility:** text grows with the phone's text size setting. Buttons are big enough to tap with cold or gloved hands.
- **Colour:** follows the sun at the race or the phone's clock, and the athlete or crew can override it.
- **Reliability:** race state is saved on every change. Test by swiping the app away mid-loop and checking nothing is lost.
- **Privacy:** health data (heart rate, weight, medical items) stays on the phone until the athlete shares a race with their crew. Only the barcode, food search words and the town name leave the phone.

## 10. Success measures (to agree)

- An athlete and crew can finish setup in under 20 minutes, the evening before the race, once the profile is done.
- A crew member can log a full stop in under 30 seconds.
- After a test race, the debrief's suggested changes are judged useful by the athlete at least half the time.
- After two races, the debrief's accepted changes are traceable to the logs that support them.

## 11. Out of scope (for now)

- Medical diagnosis or treatment.
- Selling products or sponsorship.
- Sharing outside the crew.
- Android.
- Sweat sodium testing and blood tests.

## 12. Risks

| Risk | What we do |
|---|---|
| The phone is locked or the app is closed, so reminders don't fire | Plan reminders ahead, re-plan when the app opens, test on device |
| A food database entry is missing or wrong (for example, the cashews) | Popup to photograph the label, check screen, and the athlete checks every number |
| Label photos read badly in poor light | Show the numbers read and let the crew correct them |
| Sweat sodium and needs vary widely between athletes | Defaults are only a starting point, and the debrief and learning phase adjust them |
| The athlete is too delirious to check the app | Crew does the logging; the athlete's input is set before the race |
| Crew skips or forgets logs during a race | Show missing entries per loop, keep the logging to a few taps |
| Heart rate data is missing or doesn't match the race | Debrief states what is missing and lowers confidence |
| The app presents a pattern from one race as a rule | Show loop counts and confidence; never a rule from one race |
| The app's information is taken as medical advice | A "not medical advice" note, and a doctor's check for caffeine and medication questions |

## 13. Working practices

- **Requirements:** this file. Each change gets a dated line in the decision log below.
- **Build order and status:** `PLAN.md`.
- **Tests:** logic in `YardCore` runs on every change (`swift run yardcheck`). UI tests run before a release. A real-phone field test (including airplane mode and a swipe-away) is required before each phase is called done.
- **Scope:** each phase is split into a must-have list and a could-have list, so the first race is clear.

## Decision log

- 2026-12-27: The primary user is the crew. The athlete's involvement during the race is kept to a minimum.
- 2026-12-27: Learning across races is the long-term goal (Phase 3).
- 2026-12-27: Measures are grouped into crew (per loop), device (automatic per loop), and athlete check-in (before the race). Sweat sodium and blood tests are out of scope for now.
- 2026-12-27: The goal is restated: track every detail during the race, then use the data to tweak the athlete's plan to enhance performance in the next race.
- 2026-12-27: Added the athlete profile (one-time) and per-race intake (section 4a). Medical and emergency items stay on the phone.
- 2026-12-27: Added the post-race debrief (section 6): data check, what happened, 3 to 5 changes with evidence and confidence, and the athlete accepts, edits, or rejects each one. Runs after the first race, then after each race.
- 2026-12-27: Defaults must cite a source (section 7). Carb, fluid, and caffeine figures are marked "to verify" until checked against the current source.
- 2026-12-27: Heart rate and Strava are proposed as connected data sources. Neither is built yet; Strava would need the app's own sign-in.
- 2026-12-28: Removed the "get medical help" message, and the per-loop fields for urine colour, vomiting, responsiveness, energy score, bloating, heartburn and pain. Crew can type these in the note. The app still states that it isn't medical advice.
- 2026-12-28: The athlete profile no longer asks for an emergency contact. The app has no crew roles, "what to bring" list, drop bags, nearest hospital, plan sharing or readiness check, so the crew sees less that distracts.
- 2026-12-28: The crew the athlete chooses will be able to see the profile, including medical details, once sharing exists.
- 2026-12-28: Sign in with Apple is offered first, with "Continue without an account" below it.
- 2026-12-28: Typical ranges are shown with a source and never filled in. Carbs and fluids are given by the hour, because the research supports a body-weight range only for caffeine.
- 2026-12-28: Apple Health replaces Strava for the analysis. Long training runs count toward learning.
- 2026-12-28: Date of birth and body weight are now required. The font goes back to Verdana, and buttons are dark purple instead of white.
- 2026-12-28: The runner on Home was removed until a new drawing is chosen. Forms are deep plum with an orange main button. The barcode number can no longer be typed in.
- 2026-12-28: The USDA food list is part of the app, so searching for plain foods works without signal and without a key.
- 2026-12-29: No button is orange on purple. Every screen except sign-in and Home follows the time of day, instead of deep plum forms. Home has a new runner: a plain silhouette with no face or hair, so no gender, in an ultra runner's sun cap and vest.
- 2026-12-29: The brand database often has no caffeine listed (none of 60 Red Bull entries did). Anything added as caffeine, or named like a caffeinated drink, must have its caffeine filled in before saving (0 allowed), and shows under Needs nutrition until then. The built-in list has Red Bull, Zero and Sugarfree with the maker's caffeine numbers.
- 2026-12-29: After "Athlete is in", the food to eat and the scheduled items to carry or take are separate cards, logged separately. The bottle is its own card: water goes out on every loop, and the schedule decides which carb powder and electrolytes the crew puts in it. The race screen's ready card separates them too.
- 2026-12-29: Carb powder never counts toward the food carb goal. Food alone has to reach it, and the powder's carbs are shown separately.
- 2026-12-29: Anything with caffeine stays out of the food suggestions, unless it's only a trace (under 10 mg a serving). The athlete sets its times under Caffeine on the schedule page.
- 2026-12-29: Electrolytes, salt tabs and carb powder added as food move to their own sections by name. The food form has one row of categories (food or drink, electrolytes, caffeine, carb powder, gel, other supplement), and the athlete's choice is kept. Carbs in an electrolyte mix are extra, like carb powder.
- 2026-12-29: The log shows only the carbs taken in for each loop, without the goal, and every loop has an Edit button. On the Race tab, the loop's goals are a small strip at the top, the bottle is titled "To carry", and "Log more" is gone.
- 2026-12-29: The Race page fits on one screen without scrolling.
