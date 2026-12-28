# Yard by Yard Fueling: Requirements

Status: draft, to be agreed with the product owner. `PLAN.md` holds the build order and what's done. This file holds what the app must do and why.

## 1. Vision

**Goal:** track every detail of the athlete's race, loop by loop, then use that data to tweak the athlete's plan to improve performance in the next race.

The app does two jobs:

1. **During the race:** the crew logs what the athlete consumes, how they feel, and how they look at each stop. The app shows the next step of the plan and suggestions, and flags anything that needs medical attention. The athlete should need almost no thinking.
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
- **Phase 1b (next):** the crew's per-loop tracking list (section 5), the athlete profile and race intake (section 4a), and the post-race debrief (section 6). Heart rate and other device data come in from Apple Health or Strava where available.
- **Phase 2:** crew sharing across phones. Needs a storage decision and an Apple Developer membership ($99/year).
- **Phase 3:** the app learns each athlete. Suggestions and plans improve race over race, using logs, feelings, and training data.

## 4. Core requirements

Each requirement needs a test that can say pass or fail. Short user stories are fine.

### Setup (before the race)
- Race name, place, kind (loops or distance), tracking (by time or by loop), and start time.
- Foods and supplements added and sorted into categories: food and drinks, electrolytes, caffeine, carb powder, and other supplements (gels and others).
- Carbs and calories are required on every saved food. Enter 0 if there are none.
- Goals per loop (carbs and sodium).
- Caffeine times and a schedule for electrolytes, caffeine, and carb powder.
- The setup ends with a plan review that shows everything the crew will need.

### 4a. Athlete profile and race intake

**One-time profile (set once, reused for every race):**
- Name, date of birth or age, and body weight.
- Dietary restrictions and food allergies.
- Medical conditions and medications that affect fluid, salt, or caffeine.
- Stomach and gut history (past nausea, vomiting, or race-day issues).
- Caffeine tolerance (how much they normally take, and how they react).
- Favourite foods and drinks, and whether they start the race craving salty or sweet.
- Emergency contact.
- Optional connections: Apple Health (heart rate, sleep, body weight) and Strava (past runs, heart rate, pace).

**Per race (set before each race):**
- Race details: name, place, date, start time, distance or loop count, cut-off times.
- Target finish time or target pace.
- Goals per loop (carbs, sodium, fluid).
- Foods, supplements, caffeine, and the schedule (section 4).
- Expected weather, if known.
- Crew roles and who is at each stop.
- What the crew brings to each stop, and drop bags.
- Nearest hospital for each stop.
- Pre-race readiness check: sleep, any stomach issues, and an injury or illness note.

**Requirements:**
- The profile is stored on the phone and reused. A race copies it and the athlete can edit it for that race only.
- Missing items are listed before the race, so the crew sees what still needs doing.
- Medical and emergency items are never sent off the phone.

### Race day, at each stop
- The crew can log food in one or two taps, from the plan or from a suggestion.
- The crew can log fluids, bathroom, and the quick checks in section 5.
- A "How are you feeling?" section sits under the food logging. It records nausea, low energy, cramping, hot, cold, feeling good, and craving salty or sweet.
- Suggestions for the next loop reflect how the athlete feels.
- Reminders fire when nothing has been logged for the chosen time.
- Nothing logged is ever edited in place. A correction is a new entry, and totals come from the entries.

### Safety (must-have)
- If the crew marks confusion, vomiting, or inability to keep food or fluid down, the app shows a clear message to get medical help now. It doesn't guess or suggest more food as the fix.
- The app states that it isn't medical advice.

### Data
- Only the barcode and the town name leave the phone.
- Label photos are read on the phone and not kept.
- Data survives the app being closed or swiped away.

## 5. Tracking: what to measure

The goal is to learn how each athlete responds, so the app records a fixed set of measures at each loop. Three sources keep the athlete's load low: the crew, the device, and the athlete's check-in before the race.

### 5a. Crew, at each loop (logged at the stop)

Each loop, the crew records:

| Measure | How it's recorded | Why it matters |
|---|---|---|
| Food eaten (what, how much) | Logged in one or two taps. Totals come from the entries. | Carbs and calories against the goal |
| Fluids drunk (what, how much) | Quick entry | Fluid against the goal and the sweat estimate |
| Caffeine taken | Logged with the time | Total caffeine per day and sleep impact later |
| Planned items skipped | Tick each one missed | Shows what the athlete won't take |
| Urinated | Yes or no | Hydration |
| Urine colour | 1 to 4 chart | Hydration |
| Vomited | Yes or no | Safety, and a tolerance signal |
| Responsiveness | Alert, slow to respond, or confused | The most important one. Drives the safety message. |
| Mood and energy | Energy 1 to 5, and the feelings list | Pattern-finding later |
| Nausea | None, mild, or severe | Drives suggestions |
| Bloating, cramping, heartburn | Yes or no for each | GI tolerance |
| Feeling hot or cold | The feelings list | Heat and fluid needs |
| Pain or injury | Short note | Safety and later analysis |
| Free-text note | Optional | Anything the crew sees |

**Requirements:**
- Every entry has a time and the loop it belongs to.
- Each loop can be completed in under 30 seconds for a crew member.
- Missing entries are visible (for example, "no bathroom check logged this loop"), so the crew knows what is not yet recorded.

### 5b. Device data, automatic per loop (no tapping)

- **Heart rate:** average and maximum per loop, and drift (how much the average rises across the race at the same pace). Read from Apple Health when a watch is worn. A rising heart rate at the same effort can signal dehydration or heat stress.
- **Time on feet, distance, pace, and elevation gain** per loop.
- **Temperature and humidity** for the race town, from a weather lookup. Same privacy rule as the town: only the town name is sent.
- **Strava (proposed):** past runs and their heart rate, pace, and cadence for baseline and comparison. The app would need its own Strava sign-in to read this; the Strava link used during planning works only in that planning session.

### 5c. Optional, per loop, if the athlete can

- Perceived effort (1 to 10).
- Body weight before and after the race (measures sweat loss, so the crew can estimate fluid and sodium needs). Done before and after, not during.

### 5d. Athlete check-in (before the race)

- Sleep the night before the race, and any known stomach issues.
- Recent illness or injury.

**Measures we leave out for now:** sweat sodium (needs a lab test; varies widely between people), and blood tests (not practical at an aid station). Revisit if athletes ask for them.

## 6. Post-race debrief (after the first race, and each race after)

The athlete sits down after the race and taps one button. The app runs the analysis and proposes changes for the next race.

**What the debrief does, in order:**

1. **Data check.** Shows what was logged, what's missing, and how complete each loop is. Says how much confidence the rest can have.
2. **What happened.** Per loop: food and fluid against goals, caffeine, bathroom, feelings, heart rate and drift, pace, and anything flagged for safety.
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
- The app shows the source next to each default.
- A default is only a starting point. The debrief changes it only where the athlete's data supports the change.

## 8. Learning over time (Phase 3)

- Start with simple, explainable patterns: "nausea followed two sweet gels in a row," or "low energy came after a late caffeine time." Show the evidence, not only the conclusion.
- Needs several races before it says anything. Show how many loops back each pattern rests on, and don't present a pattern from one race as a rule.
- Suggestions change only where the athlete's own history supports it. The label-based defaults stay for new athletes.

## 9. Non-functional requirements

- **Offline:** everything works without signal, except barcode lookup, the town lookup, and the weather lookup.
- **Battery and heat:** the app must still work on a phone that's warm and low on battery. Keep the screen simple, and avoid heavy work during a race.
- **Accessibility:** text grows with the phone's text size setting. Buttons are big enough to tap with cold or gloved hands.
- **Colour:** follows the sun at the race or the phone's clock, and the athlete or crew can override it.
- **Reliability:** race state is saved on every change. Test by swiping the app away mid-loop and checking nothing is lost.
- **Privacy:** health data (heart rate, weight, medical items, emergency contact) stays on the phone. Only the barcode and the town name leave the phone.

## 10. Success measures (to agree)

- An athlete and crew can finish setup in under 20 minutes, the evening before the race, once the profile is done.
- A crew member can log a full stop in under 30 seconds.
- After a test race, the debrief's suggested changes are judged useful by the athlete at least half the time.
- The safety message appears whenever confusion or vomiting is logged. Tested on a phone.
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
| Heart rate or Strava data is missing or doesn't match the race | Debrief states what is missing and lowers confidence |
| The app presents a pattern from one race as a rule | Show loop counts and confidence; never a rule from one race |
| Medical or safety advice is wrong or too late | Clear safety message, a "not medical advice" note, and a doctor's check for caffeine and medication questions |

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
