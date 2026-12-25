import CoreText
import Foundation
import YardCore

var failures = 0, checks = 0
func check(_ name: String, _ ok: Bool) { checks += 1; if !ok { failures += 1 }; print(ok ? "ok    " : "FAIL  ", name) }

/// A complete label: anything not given is a real 0.
func listed(carbs: Double = 0, sodium: Double = 0, caffeine: Double = 0, fluids: Double = 0) -> NutritionLabel {
    NutritionLabel([.carbs: carbs, .sodium: sodium, .caffeine: caffeine, .calories: carbs * 4, .potassium: 0, .magnesium: 0, .fluids: fluids])
}

let gel = Food(name: "Gel", label: listed(carbs: 24, sodium: 110), isFavorite: true)
let treat = Food(name: "Treat", label: listed(carbs: 17, sodium: 105))
let fruit = Food(name: "Fruit snacks", label: listed(carbs: 19, sodium: 35))
let pretzel = Food(name: "Pretzels", label: listed(carbs: 23, sodium: 320))
let banana = Food(name: "Banana", label: listed(carbs: 27, sodium: 1))
let cola = Food(name: "Cola", label: listed(carbs: 39, sodium: 45, caffeine: 34))
let mystery = Food(name: "Quesadilla")
let all = [gel, treat, fruit, pretzel, banana, cola, mystery]
let foods = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
let t0 = Date(timeIntervalSince1970: 1_800_000_000)

// Two crew phones start from the same log, lose signal, and both keep logging.
var start = RaceLog()
start.athleteIsIn(from: 1, at: t0, device: "sam")
let shared = start.log(gel.id, amount: 2, loop: 2, by: "Sam", device: "sam", at: t0)!
var sam = start, jordan = start
sam.log(banana.id, loop: 2, by: "Sam", device: "sam", at: t0 + 10)
jordan.log(pretzel.id, loop: 2, by: "Jordan", device: "jordan", at: t0 + 12)
var a = sam, b = jordan
a.merge(jordan); b.merge(sam)
check("both phones agree after syncing", a == b)
check("nothing logged offline is lost", a.entries(inLoop: 2).count == 3)
check("totals include both people's food", a.total(inLoop: 2, foods: foods).nutrients.carbs == 98)
let before = a
a.merge(jordan); a.merge(sam); a.merge(b)
check("syncing again never counts food twice", a == before)

sam = start; jordan = start
sam.athleteIsIn(from: 2, at: t0 + 3600, device: "sam")
jordan.athleteIsIn(from: 2, at: t0 + 3604, device: "jordan")
sam.merge(jordan); jordan.merge(sam)
check("two 'Athlete is in' taps make one loop", sam.currentLoop == 3 && sam == jordan)
check("a late tap from an old screen does nothing", !sam.athleteIsIn(from: 2, at: t0 + 3610, device: "sam") && sam.currentLoop == 3)
sam.undoArrival(from: 2, device: "sam"); jordan.merge(sam)
check("undoing an arrival reaches the other phone", jordan.currentLoop == 2)

sam = start; jordan = start
sam.correct(shared, amount: 1, device: "sam")
jordan.correct(shared, amount: 0.5, device: "jordan")
jordan.correct(shared, amount: 1.5, device: "jordan")
a = sam; a.merge(jordan); b = jordan; b.merge(sam)
check("both fix one entry: phones agree on one answer", a == b && a.entries[shared]?.amount == 1.5)
sam = start; jordan = start
sam.delete(shared, device: "sam"); jordan.merge(sam); sam.merge(start)
check("a deleted entry does not come back", sam.entries(inLoop: 2).isEmpty && jordan.entries(inLoop: 2).isEmpty)

sam = start; jordan = start
sam.log(treat.id, loop: 2, by: "Sam", device: "sam", at: t0 + 60)
jordan.log(treat.id, loop: 2, by: "Jordan", device: "jordan", at: t0 + 90)
sam.merge(jordan)
check("same food from two people is flagged, not removed", sam.possibleDuplicates(inLoop: 2).count == 1 && sam.entries(inLoop: 2).count == 3)
var one = start
one.log(treat.id, loop: 2, by: "Sam", device: "sam", at: t0 + 60); one.log(treat.id, loop: 2, by: "Sam", device: "sam", at: t0 + 70)
check("one person logging two is not flagged", one.possibleDuplicates(inLoop: 2).isEmpty)

// Three phones, random changes, random sync order.
var rng = SystemRandomNumberGenerator(), agreed = true, kept = true
for _ in 0..<300 {
    var phones = [start, start, start], made = Set<UUID>([shared])
    for step in 0..<30 {
        let i = Int.random(in: 0..<3, using: &rng), d = "phone\(i)", ids = Array(phones[i].entries.keys)
        switch Int.random(in: 0..<6, using: &rng) {
        case 0: phones[i].correct(ids.randomElement()!, amount: Double.random(in: 0.25...3), device: d)
        case 1: phones[i].delete(ids.randomElement()!, device: d)
        case 2: phones[i].athleteIsIn(from: phones[i].currentLoop, at: t0 + Double(step), device: d)
        case 3: phones[i].merge(phones[Int.random(in: 0..<3, using: &rng)])
        default: made.insert(phones[i].log(all.randomElement()!.id, loop: phones[i].currentLoop, by: d, device: d, at: t0 + Double(step))!)
        }
    }
    let ends = [[0, 1, 2], [2, 0, 1], [1, 2, 0]].map { order in order.reduce(into: RaceLog()) { $0.merge(phones[$1]) } }
    agreed = agreed && ends[0] == ends[1] && ends[1] == ends[2]
    kept = kept && Set(ends[0].entries.keys) == made
}
check("300 random three-phone races: any sync order gives the same log", agreed)
check("300 random three-phone races: no entry lost", kept)

let restored = try JSONDecoder().decode(RaceLog.self, from: JSONEncoder().encode(before))
check("log saves and loads unchanged", restored == before)
one.log(mystery.id, loop: 2, by: "Sam", device: "sam", at: t0 + 80)
check("missing nutrition is reported", one.total(inLoop: 2, foods: foods).missing[.carbs] == [mystery.id])
check("bad amounts are refused", one.log(gel.id, amount: 0, loop: 2, by: "Sam", device: "sam", at: t0) == nil && one.log(gel.id, amount: .nan, loop: 2, by: "Sam", device: "sam", at: t0) == nil)

// Suggestions over 24 loops: carb powder and a sodium pill on even loops, electrolytes on odd loops.
let goal = LoopGoal(carbs: 75, sodium: 500)
func run(favorite: Food?) -> (repeats: Int, count: [String: Int], ok: Bool, short: Int) {
    let list = all.map { f in var f = f; f.isFavorite = f.id == favorite?.id; return f }
    var recent: [[UUID: Int]] = [], repeats = 0, count: [String: Int] = [:], ok = true, short = 0
    for loop in 2..<26 {
        let covered = loop % 2 == 0 ? Nutrients(carbs: 25, sodium: 200) : Nutrients(sodium: 300)
        let s = Suggester.suggest(foods: list, goal: goal, covered: covered, recent: recent)
        guard let best = s.first else { ok = false; continue }
        if best.servings == recent.first { repeats += 1 }
        if s.count < 3 { short += 1 }
        for x in s {
            let total = covered + x.adds
            ok = ok && abs(total.carbs - 75) <= 10 && (!x.meetsGoals || abs(total.sodium - 500) <= 75)
        }
        for id in best.servings.keys { count[foods[id]!.name, default: 0] += 1 }
        recent = Array(([best.servings] + recent).prefix(3))
    }
    return (repeats, count, ok, short)
}
let plain = run(favorite: nil)
check("suggestions stay near the goals, drinks with caffeine included", plain.ok)
for f in [gel, treat, fruit, pretzel, banana] {
    let r = run(favorite: f), n = r.count[f.name] ?? 0
    print("       favorite \(f.name): \(n) of 24 loops, \(plain.count[f.name] ?? 0) without the star")
    check("\(f.name): never the same twice in a row, still near the goals", r.repeats == 0 && r.ok && r.short == 0)
    check("\(f.name): starred at least as often as unstarred", n >= plain.count[f.name] ?? 0)
}
check("nothing suggested when carbs are covered", Suggester.suggest(foods: all, goal: goal, covered: Nutrients(carbs: 70)).isEmpty)
let many = (0..<30).map { Food(name: "Food \($0)", label: listed(carbs: Double(12 + $0), sodium: Double($0 * 13))) }
let clock = Date(); _ = Suggester.suggest(foods: many, goal: goal, covered: Nutrients()); let took = Date().timeIntervalSince(clock)
print("       30 foods took \(String(format: "%.2f", took)) seconds in a debug build")

// Nutrition that isn't on the label
var scanned = Food(name: "Scanned gel", label: listed(carbs: 25, sodium: 100)); scanned.label[.caffeine] = nil
var caffeinated = scanned; caffeinated.label[.caffeine] = 80
var caffeineSupplement = caffeinated; caffeineSupplement.canSuggest = false
check("a caffeine supplement is never suggested, but a caffeinated drink is", Suggester.suggest(foods: [caffeineSupplement], goal: LoopGoal(carbs: 25, sodium: 100), covered: Nutrients()).isEmpty && !Suggester.suggest(foods: [caffeinated], goal: LoopGoal(carbs: 25, sodium: 100), covered: Nutrients()).isEmpty)
var withScan = RaceLog(); withScan.log(scanned.id, loop: 2, by: "Sam", device: "sam", at: t0)
let scanTotal = withScan.total(inLoop: 2, foods: [scanned.id: scanned])
check("its total says only caffeine is missing", scanTotal.missing == [.caffeine: [scanned.id]] && scanTotal.nutrients.carbs == 25)

// The plan, in a backyard race
let hour = 3600.0
let pill = Food(name: "Sodium pill", label: listed(sodium: 200), canSuggest: false)
let powder = Food(name: "Carb powder", label: listed(carbs: 25), canSuggest: false)
let plan = FuelingPlan(
    targets: [LoopTarget(goal: LoopGoal(carbs: 75, sodium: 500)), LoopTarget(startingLoop: 10, goal: LoopGoal(carbs: 60, sodium: 600))],
    scheduled: [ScheduledItem(foodID: pill.id, amount: .nutrient(.sodium, 400), frequency: .everyHours(2, startingHour: 1), place: .atStop),
                ScheduledItem(foodID: powder.id, amount: .servings(1), frequency: .everyLoops(3, startingLoop: 2), place: .carried),
                ScheduledItem(foodID: powder.id, amount: .servings(2), frequency: .onlyLoops([1, 4]), place: .carried)],
    caffeine: [CaffeineTime(at: t0 + 3.5 * hour, foodID: cola.id, servings: 1), CaffeineTime(at: t0 + 0.5 * hour, foodID: cola.id, servings: 1)])
var yard = RaceBook(race: Race(name: "Yard", scheduledStart: t0, format: .backyard, tracking: .loop), foods: all + [pill, powder], plan: plan)
func servings(_ book: RaceBook, _ food: Food, _ loops: ClosedRange<Int>) -> [Double] {
    loops.map { l in book.due(inLoop: l).filter { $0.foodID == food.id }.reduce(0) { $0 + ($1.servings ?? 0) } }
}
check("nothing is planned for loop 1", yard.due(inLoop: 1).isEmpty && plan.goal(forLoop: 1) == nil && yard.suggestions(forLoop: 1).isEmpty)
check("goals change from the chosen loop", plan.goal(forLoop: 9)?.carbs == 75 && plan.goal(forLoop: 10)?.carbs == 60 && plan.goal(forLoop: 40)?.carbs == 60)
check("every 2 hours lands on every other yard, and mg become servings", servings(yard, pill, 1...7) == [0, 2, 0, 2, 0, 2, 0])
check("every 3 loops, plus chosen loops", servings(yard, powder, 1...8) == [0, 1, 0, 2, 1, 0, 0, 1])
check("caffeine comes up only in the loop with its clock time", servings(yard, cola, 1...6) == [0, 0, 0, 1, 0, 0])
check("the race needs goals before it can start", plan.isReady && !FuelingPlan().isReady && !FuelingPlan(targets: [LoopTarget(startingLoop: 3, goal: goal)]).isReady)

yard.log.athleteIsIn(from: 1, at: t0 + 3000, device: "sam")
check("food due later in the loop is counted before suggesting", yard.covered(inLoop: 2).carbs == 25 && yard.covered(inLoop: 2).sodium == 400)
let firstIdea = yard.suggestions(forLoop: 2).first
check("suggestions fill only the rest of the goal", firstIdea.map { abs($0.adds.carbs - 50) <= 10 } == true)
yard.log.log(pill.id, amount: 2, loop: 2, by: "Sam", device: "sam", at: t0 + 3010)
check("logging a scheduled item doesn't count it twice", yard.covered(inLoop: 2).sodium == 400 && yard.stillDue(inLoop: 2).map(\.foodID) == [powder.id])
for (id, n) in firstIdea?.servings ?? [:] { yard.log.log(id, amount: Double(n), loop: 2, by: "Sam", device: "sam", at: t0 + 3020) }
yard.log.athleteIsIn(from: 2, at: t0 + 6600, device: "sam")
check("the next loop suggests something different", yard.suggestions(forLoop: 3).first.map { $0.servings != firstIdea?.servings } == true)

// Hourly items when loops aren't an hour long: none skipped, none doubled
var hourlyOK = true
for _ in 0..<500 {
    var book = RaceBook(race: Race(name: "100", scheduledStart: t0, format: .distance(meters: 160_934), tracking: .aidStation), foods: [pill],
                        plan: FuelingPlan(scheduled: [ScheduledItem(foodID: pill.id, amount: .servings(1), frequency: .everyHours(1, startingHour: 2), place: .carried)]))
    var at = 0.0
    for l in 1...15 { at += Double.random(in: 0.3...3) * hour; book.log.athleteIsIn(from: l, at: t0 + at, device: "sam") }
    let windows = (2...16).compactMap { book.window(forLoop: $0) }
    let given = servings(book, pill, 2...16).reduce(0, +)
    let from = windows[0].lowerBound / hour, to = windows[14].upperBound / hour
    let expected = Double((1...100).filter { Double($0) >= from && Double($0) < to }.count)
    hourlyOK = hourlyOK && windows.count == 15 && zip(windows, windows.dropFirst()).allSatisfy { $0.upperBound == $1.lowerBound } && given == expected
}
check("500 random trail races: no hourly item skipped or sent twice", hourlyOK)
let timed = RaceBook(race: Race(name: "24h", scheduledStart: t0, format: .fixedTime, tracking: .time(hours: 2)))
check("time tracking moves on by the clock", timed.currentLoop(at: t0 - 60) == 1 && timed.currentLoop(at: t0 + 1.9 * hour) == 1 && timed.currentLoop(at: t0 + 2 * hour) == 2)
check("race saves and loads unchanged", try JSONDecoder().decode(RaceBook.self, from: JSONEncoder().encode(yard)) == yard)

// Light: New York on December 24, 2026. Sunrise 7:18 am and sunset 4:33 pm Eastern.
let iso = ISO8601DateFormatter()
func newYork(_ s: String) -> SunClock { SunClock(at: iso.date(from: s)!, latitude: 40.7128, longitude: -74.006) }
let up = newYork("2026-12-24T12:18:00Z"), down = newYork("2026-12-24T21:33:00Z")
check("sunrise and sunset match New York to within 3 minutes", abs(up.minutes + up.halfDay) < 3 && abs(down.minutes - down.halfDay) < 3)
let june = iso.date(from: "2026-06-21T12:00:00Z")!, december = iso.date(from: "2026-12-21T12:00:00Z")!
check("midnight sun and polar night are handled", SunClock(at: june, latitude: 78, longitude: 15).halfDay == 720 && SunClock(at: december, latitude: 78, longitude: 15).halfDay == 0)

var worstText = 99.0, worstButton = 99.0, worstBar = 99.0, biggestStep = 0.0
for half in [90.0, 200, 322, 450, 600] {
    var last: Theme?
    for m in stride(from: -720.0, through: 720, by: 1) {
        let t = Theme(SunClock(minutes: m, halfDay: half))
        worstText = min(worstText, t.ink.contrast(with: t.background), t.mutedInk.contrast(with: t.background), t.cardInk.contrast(with: t.card), t.cardMutedInk.contrast(with: t.card))
        worstButton = min(worstButton, t.onButton.contrast(with: t.button), t.onAccent.contrast(with: t.accent))
        worstBar = min(worstBar, t.bar.contrast(with: t.card))
        if let last, half >= 200, half <= 600 {
            for (a, b) in zip(last.colors, t.colors) { biggestStep = max(biggestStep, abs(a.r - b.r), abs(a.g - b.g), abs(a.b - b.b)) }
        }
        last = t
    }
}
print(String(format: "       lowest contrast: text %.2f, buttons %.2f. Biggest color change in one minute: %.0f%%", worstText, worstButton, biggestStep * 100))
check("text and buttons stay readable every minute of the day", worstText >= 4 && worstButton >= 4)
check("bars stand out from their card every minute of the day", worstBar >= 3)
check("colors blend with no sudden switch", biggestStep < 0.1)

// Race questions
var draft = RaceDraft(start: DateComponents(year: 2027, month: 2, day: 20, hour: 7, minute: 0))
check("questions can't be skipped", !draft.isAnswered(1) && !draft.isAnswered(3) && !draft.isAnswered(4) && draft.race() == nil)
draft.name = " Pine Hollow Backyard "; draft.choose(.backyard); draft.tracking = .loop
draft.town = "Boise"; draft.foundTown = Town(name: "Boise, ID", latitude: 43.6, longitude: -116.2, timeZone: "America/Boise")
let eastern = TimeZone(identifier: "America/New_York")!
check("start time uses the race town's time zone, not the phone's", draft.race(phoneTimeZone: eastern)?.scheduledStart == iso.date(from: "2027-02-20T14:00:00Z"))
draft.use(.kilometers); let km = draft.loopDistance; draft.use(.miles)
check("a backyard loop is 4.17 miles or 6.71 km", km == 6.71 && draft.loopDistance == 4.17 && draft.race()?.name == "Pine Hollow Backyard")
draft.choose(.distance); draft.raceDistance = 100
check("a distance race can have no loops", draft.isAnswered(3) && draft.race()?.loopMeters == nil && draft.race()?.format == .distance(meters: 160934.4))
check("answers save and load unchanged", try JSONDecoder().decode(RaceDraft.self, from: JSONEncoder().encode(draft)) == draft)

// Barcodes and the food database. These are real answers, shortened.
check("barcodes are checked for misreads", Barcode.clean("0850046337598") != nil && Barcode.clean("049000006346") != nil && Barcode.clean("0850046337589") == nil && Barcode.clean("12345") == nil && Barcode.clean("000000000000") == nil)
check("small-package barcodes are expanded", Barcode.candidates("04252614") == ["042100005264"] && Barcode.candidates("0850046337598") == ["0850046337598"])
func off(_ json: String) -> ScannedFood? { OpenFoodFacts.food(from: Data(json.utf8)) }
let bpn = off(#"{"product":{"product_name":"BPN GO Gel","brands":"BPN","serving_size":"1 gel (41 g)","serving_quantity":41,"serving_quantity_unit":"g","nutriments":{"carbohydrates_serving":24,"energy-kcal_serving":100,"potassium_serving":0.145,"sodium_serving":0.11}}}"#)
check("a gel is read in the right units, with caffeine not listed", bpn?.name == "BPN GO Gel" && bpn?.label == NutritionLabel([.carbs: 24, .calories: 100, .potassium: 145, .sodium: 110]))
let coke = off(#"{"product":{"product_name":"Cola can","brands":"Coca-Cola","serving_size":"355ml","serving_quantity":"355","serving_quantity_unit":"ml","nutriments":{"carbohydrates_100g":10.9859154929577,"sodium_serving":45,"caffeine_serving":0.034}}}"#)
check("impossible sodium in the database is thrown out", coke?.label == NutritionLabel([.carbs: 39, .caffeine: 34, .fluids: 355]) && coke?.name == "Coca-Cola Cola can")
check("unknown products are reported as not found", off(#"{"code":"1","status":0}"#) == nil && off("oops") == nil)
let gu = off(#"{"product":{"product_name":"Energy Gel","brands":"Gu","nutriments":{"carbohydrates_100g":68.75}}}"#)
check("amounts per 100 g are never shown as per serving", gu?.label == NutritionLabel() && gu?.name == "Gu Energy Gel")

// Nutrition label photos
let rows = LabelReader.parse(rows: ["Serving size: 1 bar (22g)", "Calories", "90", "Calories from Fat 20", "Total Fat 2g 3%", "Sodium Omg 0%", "Total Carb. 17,5g 6%", "Includes 8g Added Sugars", "Potassium 1,200mg", "Caffeine <1mg"])
check("tricky label text is read safely", rows.label == NutritionLabel([.calories: 90, .sodium: 0, .carbs: 17.5, .potassium: 1200]) && rows.serving == "1 bar (22g)")
let calorieForms: [([String], Double?)] = [
    (["Calories 110"], 110), (["110 Calories"], 110), (["Energy 460kJ 110kcal"], 110), (["Calories 110kcal"], 110),
    (["Calories 11O"], 110), (["Calories 1l0"], 110), (["Calories"], nil), (["Calories from Fat 45"], nil),
    (["Calories", "110"], 110), (["Calories 90 Total Fat 2g"], 90), (["Calories: 200."], 200),
]
for (row, expected) in calorieForms {
    let read = LabelReader.parse(rows: row).label[.calories]
    check("calories read from \(row.joined(separator: " / "))", read == expected)
}
check("a label with calories in the first column and the value far right is read", LabelReader.parse(rows: ["Calories                    150"]).label[.calories] == 150)

func labelPhoto(tilt: Double) -> CGImage {
    let c = CGContext(data: nil, width: 900, height: 1100, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.setFillColor(CGColor(red: 0.96, green: 0.95, blue: 0.93, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 900, height: 1100))
    c.translateBy(x: 450, y: 550); c.rotate(by: tilt * .pi / 180); c.translateBy(x: -450, y: -550)
    func draw(_ text: String, _ x: Double, _ y: Double, _ size: Double) {
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, size, nil)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
        c.textPosition = CGPoint(x: x, y: y); CTLineDraw(line, c)
    }
    draw("Nutrition Facts", 100, 960, 80); draw("Serving size", 100, 890, 36); draw("1 gel (32g)", 590, 890, 36)
    draw("Calories", 100, 800, 60); draw("100", 680, 800, 80)
    for (i, line) in [("Total Fat 0g", "0%"), ("Sodium 125mg", "5%"), ("Total Carbohydrate 22g", "8%"), ("Total Sugars 7g", ""), ("Protein 0g", ""), ("Potassium 40mg", "0%"), ("Caffeine 35mg", "")].enumerated() {
        draw(line.0, 100, 710 - Double(i) * 70, 38); draw(line.1, 730, 710 - Double(i) * 70, 38)
    }
    return c.makeImage()!
}
let expected = NutritionLabel([.calories: 100, .sodium: 125, .carbs: 22, .potassium: 40, .caffeine: 35])
let straight = try LabelReader.read(labelPhoto(tilt: 0)), tilted = try LabelReader.read(labelPhoto(tilt: 2))
check("a printed label is read from a picture", straight.label == expected && straight.serving.contains("1 gel"))
check("a slightly tilted label is read too", tilted.label == expected)
if straight.label != expected || tilted.label != expected { print(straight, tilted) }

draft.foods = [scanned]
check("foods save with the other answers", try JSONDecoder().decode(RaceDraft.self, from: JSONEncoder().encode(draft)).foods == [scanned] && scanned.neededForSuggestions.isEmpty)

check("goals start empty and must be set", draft.carbGoal == nil && draft.sodiumGoal == nil && !draft.isAnswered(6) && !draft.plan().isReady)
draft.carbGoal = 75; draft.sodiumGoal = 500
draft.laterTarget = LoopTarget(startingLoop: 12, goal: LoopGoal(carbs: 60, sodium: 500))
check("setup goals become the race plan", draft.isAnswered(6) && draft.plan().isReady && draft.plan().goal(forLoop: 1) == nil && draft.plan().goal(forLoop: 11)?.carbs == 75 && draft.plan().goal(forLoop: 12)?.carbs == 60)
check("a carb powder added under another category moves to carb powder, and a gel stays a gel", { var p = Food(name: "Powder", label: listed(carbs: 25), canSuggest: false); p.supplementKind = .other; var g = Food(name: "Gel", label: listed(carbs: 25), canSuggest: false); g.supplementKind = .gel; return p.kind == .carbPowder && g.kind == .gel }())
check("supplements are grouped by kind, guessed from the label when not chosen", Food(name: "Cola", label: listed(caffeine: 80)).kind == .caffeine && Food(name: "Powder", label: listed(carbs: 25), canSuggest: false).kind == .carbPowder && Food(name: "Salt", label: listed(sodium: 300), canSuggest: false).kind == .electrolytes && { var gel = Food(name: "Gel", label: listed(carbs: 25), canSuggest: false); gel.supplementKind = .gel; return gel }().kind == .gel)
let nauseaPick = Suggester.suggest(foods: all, goal: LoopGoal(carbs: 75, sodium: 500), covered: Nutrients(), prefers: [.nausea])
check("when nauseous, suggestions are one or two small items", !nauseaPick.isEmpty && nauseaPick.allSatisfy { $0.servings.values.reduce(0, +) <= 2 })
let saltGoal = LoopGoal(carbs: 75, sodium: 500)
let plainTop = Suggester.suggest(foods: all, goal: saltGoal, covered: Nutrients()).first, saltyTop = Suggester.suggest(foods: all, goal: saltGoal, covered: Nutrients(), prefers: [.salty]).first
func saltPerGram(_ x: Suggestion?) -> Double { guard let x, x.adds.carbs > 0 else { return 0 }; return x.adds.sodium / x.adds.carbs }
check("craving salty moves the top suggestion to a saltier option", saltPerGram(saltyTop) > saltPerGram(plainTop))
var raced = draft; raced.raceGoalChanges = [LoopTarget(startingLoop: 13, goal: LoopGoal(carbs: 50, sodium: 400))]
check("a goal changed in the race starts at its loop and leaves earlier loops alone", raced.plan().goal(forLoop: 12)?.carbs == 60 && raced.plan().goal(forLoop: 13)?.carbs == 50 && raced.plan().goal(forLoop: 40)?.carbs == 50)
draft.carbGoal = 0
check("impossible goals are refused", !draft.isAnswered(6))

// Caffeine times and the schedule
check("typed loop lists are understood", LoopList.parse("2, 5,10-12") == [2, 5, 10, 11, 12] && LoopList.parse("3 7 9") == [3, 7, 9] && LoopList.parse("1") == nil && LoopList.parse("5-3") == nil && LoopList.parse("x") == nil && LoopList.parse(" ") == nil)
check("loop lists read back the same", LoopList.text([2, 5, 10, 11, 12]) == "2, 5, 10-12" && LoopList.parse(LoopList.text([2, 3, 7, 8, 9])) == [2, 3, 7, 8, 9])
let boise = TimeZone(identifier: "America/Boise")!
var full = RaceDraft(start: DateComponents(year: 2027, month: 3, day: 13, hour: 7, minute: 0)) // Clocks go forward that night.
full.name = "Yard"; full.choose(.backyard); full.tracking = .loop; full.foods = all + [pill, powder]; full.carbGoal = 75; full.sodiumGoal = 500
full.town = "Boise"; full.foundTown = Town(name: "Boise, ID", latitude: 43.6, longitude: -116.2, timeZone: "America/Boise")
let night = CaffeinePick(day: 1, hour: 5, minute: 0, foodID: cola.id, servings: 2)
full.caffeine = [night]
check("a clock time stays right when the clocks change overnight", full.date(of: night, phone: eastern) == iso.date(from: "2027-03-14T11:00:00Z"))
func pick(_ day: Int, _ hour: Int, _ minute: Int) -> CaffeinePick { CaffeinePick(day: day, hour: hour, minute: minute, foodID: cola.id, servings: 1) }
check("caffeine can't be set for loop 1 or before the start", full.isTooEarly(pick(0, 7, 59)) && full.isTooEarly(pick(0, 2, 0)) && !full.isTooEarly(pick(0, 8, 0)) && !full.isTooEarly(pick(1, 2, 0)))
let opening = full.firstCaffeinePick(phone: eastern)
check("the time picker starts at loop 2", opening.day == 0 && opening.hour == 8 && opening.minute == 0)
full.scheduled = [ScheduledItem(foodID: powder.id, amount: .servings(1), frequency: .everyLoops(2, startingLoop: 2), place: .carried)]
let fullBook = full.book(phone: eastern)!
check("caffeine lands on the right loop, and only there", (1...40).filter { l in fullBook.due(inLoop: l).contains(where: \.isCaffeine) } == [22])
check("ideas in setup count the schedule", fullBook.covered(inLoop: 2).carbs == 25 && fullBook.covered(inLoop: 3).carbs == 0)
check("the whole setup saves and loads unchanged", try full.isAnswered(8) && JSONDecoder().decode(RaceDraft.self, from: JSONEncoder().encode(full)) == full)
var moved = full; moved.start.hour = 9; moved.caffeine = [pick(0, 8, 30)]
check("a caffeine time is flagged if the start moves past it", !moved.isAnswered(7) && !moved.isAnswered(8))
full.removeFood(cola.id); full.removeFood(powder.id)
check("deleting a food takes it out of the plan", full.caffeine.isEmpty && full.scheduled.isEmpty)

// Race day
var day = fullBook
day.start(at: t0); day.start(at: t0 + 50)
check("a second tap on Start race changes nothing", day.race.actualStart == t0 && day.canCancelStart)
check("the start can be fixed, but not into the future", day.fixStart(to: t0 - 600, now: t0) && !day.fixStart(to: t0 + 60, now: t0) && day.race.start == t0 - 600)
day.log.athleteIsIn(from: 1, at: t0 + 3000, device: "sam")
check("the start can't move past the first arrival or be canceled after it", !day.fixStart(to: t0 + 3000, now: t0 + 4000) && !day.canCancelStart)
day.log.log(gel.id, loop: 2, by: "Sam", device: "sam", at: t0 + 3010)
var changed = full; changed.removeFood(gel.id); changed.name = "New name"; changed.carbGoal = 60
let beforeChange = day
day.apply(changed, phone: eastern)
check("changing the plan mid-race keeps the log, start and eaten food", day.log == beforeChange.log && day.race == beforeChange.race && day.plan.goal(forLoop: 2)?.carbs == 60
    && day.log.total(inLoop: 2, foods: day.foods).nutrients.carbs == 24 && day.foods[gel.id]?.canSuggest == false)
var waiting = fullBook; waiting.apply(changed, phone: eastern)
check("before the start, race details can change too", waiting.race.name == "New name" && waiting.id == fullBook.id)
check("nudging an amount never reaches 0", Amount.servings(1).nudged(-1) == .servings(1) && Amount.servings(2).nudged(-1) == .servings(1) && Amount.nutrient(.sodium, 400).nudged(1) == .nutrient(.sodium, 450) && Amount.servings(0.5).nudged(-1) == .servings(0.5))
let noTown = Race(name: "x", scheduledStart: t0, format: .backyard, tracking: .loop)
check("without a town, the sky still follows the clock", (0..<96).map { Theme(noTown.sunClock(at: t0 + Double($0) * 900)).isDark }.filter { $0 }.count > 40)

// Athlete is in
var stopBook = fullBook; stopBook.start(at: t0)
stopBook.log.athleteIsIn(from: 1, at: t0 + 3000, device: "sam")
let idea = stopBook.suggestions(forLoop: 2)[0]
let dueNow = Dictionary(uniqueKeysWithValues: stopBook.stillDue(inLoop: 2).map { ($0.foodID, $0.servings!) })
stopBook.logTogether(dueNow, loop: 2, by: "Sam", device: "sam", at: t0 + 3005)
check("logging scheduled items keeps the same suggestion", stopBook.stillDue(inLoop: 2).isEmpty && !stopBook.hasLoggedFood(inLoop: 2) && stopBook.suggestions(forLoop: 2).first == idea)
stopBook.logTogether(idea.servings.mapValues(Double.init), loop: 2, by: "Sam", device: "sam", at: t0 + 3010)
let loopTwo = stopBook.log.total(inLoop: 2, foods: stopBook.foods).nutrients
check("suggestion plus schedule lands on the carb goal", stopBook.hasLoggedFood(inLoop: 2) && abs(loopTwo.carbs - 75) <= 10)
stopBook.undoLast(inLoop: 2, device: "sam")
check("one Undo takes back the whole suggestion and nothing else", stopBook.amounts(stopBook.log.entries(inLoop: 2)) == dueNow && !stopBook.hasLoggedFood(inLoop: 2))
stopBook.undoLast(inLoop: 2, device: "sam")
check("a second Undo takes back the scheduled items", stopBook.log.entries(inLoop: 2).isEmpty && stopBook.stillDue(inLoop: 2).count == dueNow.count)
check("a typed food reuses one with the same name", stopBook.food(named: " gel ").id == gel.id && stopBook.food(named: "Quesadilla 2").label == NutritionLabel())
check("next caffeine", stopBook.nextCaffeine(after: .distantPast)?.foodID == cola.id && stopBook.nextCaffeine(after: .distantFuture) == nil)
let noteID = stopBook.log.addNote("Wants salt", feelings: [.nausea], loop: 2, by: "Sam", device: "sam", at: t0)!
var otherPhone = stopBook.log; otherPhone.addNote("", feelings: [.good], loop: 2, by: "Jordan", device: "jordan", at: t0 + 5)
stopBook.log.deleteNote(noteID, device: "sam"); otherPhone.merge(stopBook.log); stopBook.log.merge(otherPhone)
check("notes sync, and a removed note stays removed", stopBook.log == otherPhone && stopBook.log.notes(inLoop: 2).map(\.feelings) == [[.good]])
var partial = fullBook
let onlySodium = Food(name: "Salt cap", label: NutritionLabel([.sodium: 200]), canSuggest: false), blank = Food(name: "Quesadilla")
for f in [onlySodium, blank, gel] { partial.foods[f.id] = f; partial.log.log(f.id, loop: 2, by: "Sam", device: "sam", at: t0) }
check("missing nutrition is flagged for food, not for a pill that lists only sodium", partial.incompleteFoods(inLoop: 2) == ["Quesadilla"])
check("an empty note isn't saved", stopBook.log.addNote("", feelings: [], loop: 2, by: "Sam", device: "sam", at: t0) == nil)
var oldLog = try JSONSerialization.jsonObject(with: JSONEncoder().encode(before)) as! [String: Any]; oldLog["savedNotes"] = nil
check("races saved before notes still open", try JSONDecoder().decode(RaceLog.self, from: JSONSerialization.data(withJSONObject: oldLog)) == before)

// Log and finish
check("nutrition no label lists is never shown as 0", Nutrient.sodium.text(0, mayBeMore: true) == "Not listed" && Nutrient.sodium.text(0, mayBeMore: false) == "0 mg" && Nutrient.sodium.text(200, mayBeMore: true) == "200+ mg")
var fin = fullBook; fin.start(at: t0)
fin.log.log(banana.id, loop: 1, by: "Sam", device: "sam", at: t0 + 100)
for l in 1...3 { fin.log.athleteIsIn(from: l, at: t0 + Double(l) * 3500, device: "sam"); if l < 3 { fin.log.log(gel.id, amount: 2, loop: l + 1, by: "Sam", device: "sam", at: t0 + Double(l) * 3500 + 5) } }
let bars = fin.chart(.carbs, at: t0 + 10600)
check("the chart has every loop, with goals from loop 2", bars.map(\.loop) == [1, 2, 3, 4] && bars.map(\.amount) == [27, 48, 48, 0] && bars.map(\.goal) == [nil, 75, 75, 75])
check("only carbs and sodium have a goal mark", fin.chart(.potassium, at: t0 + 10600).allSatisfy { $0.goal == nil })
check("race totals add up every loop", fin.raceTotal().nutrients.carbs == 123)
check("a race can't end before the last arrival or in the future", !fin.end(at: t0 + 9000, meters: nil, now: t0 + 11000) && !fin.end(at: t0 + 12000, meters: nil, now: t0 + 11000) && !fin.hasEnded)
check("distance is worked out from finished loops", fin.loopsFinished == 3 && abs(fin.expectedMeters! / 1609.344 - 12.51) < 0.001)
check("ending works, with per-hour amounts", fin.end(at: t0 + 10800, meters: fin.expectedMeters, now: t0 + 11000) && abs(fin.perHour(at: t0 + 99999)!.carbs - 41) < 0.001)
check("the loop never started isn't in the summary", fin.chart(.carbs, at: t0 + 99999).map(\.loop) == [1, 2, 3])
let wrong = fin.log.entries(inLoop: 2)[0]; fin.log.correct(wrong.id, amount: 1, device: "sam")
check("entries can be fixed after the race", fin.raceTotal().nutrients.carbs == 99 && fin.hasEnded)
fin.reopen()
check("a race ended by mistake can go on", !fin.hasEnded && fin.log.currentLoop == 4)
var clocked = RaceBook(race: Race(name: "6h", scheduledStart: t0, format: .fixedTime, tracking: .time(hours: 1)), foods: all, plan: plan); clocked.start(at: t0)
check("a 6-hour race shows 6 hours, not 7", clocked.end(at: t0 + 6 * hour, meters: nil, now: t0 + 6 * hour) && clocked.lastLoop(at: t0 + 9 * hour) == 6 && clocked.expectedMeters == nil)

let saltPill = Food(name: "Pill", label: NutritionLabel([.sodium: 200]), canSuggest: false), unfilled = Food(name: "Blank", canSuggest: false)
var pills = RaceBook(race: fin.race, foods: [saltPill, unfilled, gel], plan: plan)
pills.log.log(saltPill.id, loop: 2, by: "Sam", device: "sam", at: t0); pills.log.log(gel.id, loop: 2, by: "Sam", device: "sam", at: t0)
check("a sodium pill doesn't make the carbs look incomplete", !pills.chart(.carbs, at: t0).last!.mayBeMore && !pills.raceTotal().missing.contains(.carbs) && pills.raceTotal().missing.contains(.caffeine))
pills.log.log(unfilled.id, loop: 2, by: "Sam", device: "sam", at: t0)
check("a food with nothing filled in does", pills.chart(.carbs, at: t0).last!.mayBeMore && pills.raceTotal().missing.contains(.carbs))

// Reminder
var quiet = fullBook; quiet.race.reminderAfter = 3600; quiet.start(at: t0)
check("no reminder on loop 1", quiet.reminders(after: t0 + 9000).isEmpty)
quiet.log.athleteIsIn(from: 1, at: t0 + 3000, device: "sam")
check("the reminder counts from the start of loop 2, then repeats", quiet.reminders(after: t0 + 3001, limit: 2) == [Reminder(at: t0 + 6600, quiet: 3600), Reminder(at: t0 + 10200, quiet: 7200)])
let late = quiet.log.log(gel.id, loop: 2, by: "Sam", device: "sam", at: t0 + 4000)!
check("logging starts the reminder again", quiet.reminders(after: t0 + 4001).first?.at == t0 + 7600)
check("a missed reminder isn't sent late", quiet.reminders(after: t0 + 7600).first == Reminder(at: t0 + 11200, quiet: 7200))
quiet.log.delete(late, device: "sam")
check("undoing a log puts the reminder back", quiet.reminders(after: t0 + 4001).first?.at == t0 + 6600)
quiet.race.reminderAfter = nil
check("no reminder unless it was chosen", quiet.reminders(after: t0 + 4001).isEmpty)
quiet.race.reminderAfter = 3600; quiet.end(at: t0 + 5000, meters: nil, now: t0 + 5000)
check("no reminder after the race", quiet.reminders(after: t0 + 5001).isEmpty)
var byClock = RaceBook(race: Race(name: "6h", scheduledStart: t0, format: .fixedTime, tracking: .time(hours: 1), reminderAfter: 2700), foods: all, plan: plan); byClock.start(at: t0)
check("by time, the reminder counts from hour 2", byClock.reminders(after: t0 + 60).first?.at == t0 + 6300)

// Loop and break times
var timedRace = fullBook; timedRace.start(at: t0)
check("loop 1 is timed from the start", timedRace.loopBegan == t0 && timedRace.breakNow(at: t0 + 100) == nil)
timedRace.log.athleteIsIn(from: 1, at: t0 + 3000, device: "sam")
check("a backyard break ends when the next loop starts", timedRace.breakNow(at: t0 + 3100) == Break(since: t0 + 3000, until: t0 + 3600) && timedRace.breakNow(at: t0 + 3600) == nil && timedRace.loopBegan == t0 + 3600)
check("a break isn't counted until it's over", timedRace.loopTimes(at: t0 + 3100).first?.rest == nil && timedRace.loopTimes(at: t0 + 3700).first?.rest == 600 && timedRace.loopTimes(at: t0 + 3700).first?.running == 3000)
timedRace.log.athleteIsIn(from: 2, at: t0 + 6900, device: "sam")
check("the last loop has no break after it", timedRace.end(at: t0 + 7000, meters: nil, now: t0 + 7000) && timedRace.loopTimes(at: t0 + 9999).map(\.rest) == [600, nil] && timedRace.loopTimes(at: t0 + 9999).map(\.running) == [3000, 3300])
var hilly = RaceBook(race: Race(name: "50", scheduledStart: t0, format: .distance(meters: 80000), tracking: .loop), foods: all, plan: plan); hilly.start(at: t0)
hilly.log.athleteIsIn(from: 1, at: t0 + 4000, device: "sam")
check("other breaks last until the athlete is out", hilly.breakNow(at: t0 + 9000) == Break(since: t0 + 4000, until: nil) && hilly.loopBegan == nil)
check("the athlete can only go out once, and not before coming in", !hilly.log.athleteIsOut(after: 1, at: t0 + 3000, device: "sam") && hilly.log.athleteIsOut(after: 1, at: t0 + 4300, device: "sam") && !hilly.log.athleteIsOut(after: 1, at: t0 + 4400, device: "sam"))
check("loop 2 is timed from going out", hilly.breakNow(at: t0 + 4400) == nil && hilly.loopBegan == t0 + 4300 && hilly.loopTimes(at: t0 + 4400)[0].rest == 300)
hilly.log.undoDeparture(after: 1, device: "sam")
check("going out can be undone", hilly.breakNow(at: t0 + 4400) != nil && hilly.log.athleteIsOut(after: 1, at: t0 + 4500, device: "sam"))
hilly.log.athleteIsIn(from: 2, at: t0 + 8000, device: "sam"); hilly.log.athleteIsIn(from: 3, at: t0 + 12000, device: "sam")
check("a forgotten tap leaves a gap, not a wrong time", hilly.loopTimes(at: t0 + 12100).map(\.rest) == [500, nil, nil] && hilly.loopTimes(at: t0 + 12100).map(\.running) == [4000, 3500, nil])
check("times can't be put out of order", !hilly.fixTimes(ofLoop: 2, cameIn: t0 + 4400, wentOut: nil, device: "sam", now: t0 + 12100) && !hilly.fixTimes(ofLoop: 2, cameIn: t0 + 8000, wentOut: t0 + 12001, device: "sam", now: t0 + 12100) && !hilly.fixTimes(ofLoop: 3, cameIn: t0 + 12200, wentOut: nil, device: "sam", now: t0 + 12100))
check("a forgotten time can be filled in", hilly.fixTimes(ofLoop: 2, cameIn: t0 + 7900, wentOut: t0 + 8200, device: "sam", now: t0 + 12100) && hilly.loopTimes(at: t0 + 12100).map(\.rest) == [500, 300, nil] && hilly.loopTimes(at: t0 + 12100)[2].running == 3800)
var fullPhone = hilly.log; fullPhone.merge(RaceLog()); var newPhone = RaceLog(); newPhone.merge(hilly.log)
check("break times survive syncing and saving", try fullPhone == hilly.log && newPhone == hilly.log && (JSONDecoder().decode(RaceBook.self, from: JSONEncoder().encode(hilly))) == hilly)

// Opening colors follow the phone's clock
func look(_ text: String, _ zone: String) -> Theme { Theme(SunClock(at: ISO8601DateFormatter().date(from: text)!, timeZone: TimeZone(identifier: zone)!)) }
check("the app is purple at midnight and golden at noon", look("2026-12-25T05:14:00Z", "America/New_York") == Theme(.midnight) && look("2026-12-25T17:00:00Z", "America/New_York") == Theme(.midday))
check("7 PM is night in December but still light in June", look("2026-12-26T00:00:00Z", "America/New_York").isDark && !look("2026-06-25T23:00:00Z", "America/New_York").isDark)
check("the same moment looks different across time zones", look("2026-12-25T17:00:00Z", "Asia/Tokyo").isDark && !look("2026-12-25T17:00:00Z", "America/Los_Angeles").isDark)
check("summer evenings are light in Sydney in December", !look("2026-12-25T08:00:00Z", "Australia/Sydney").isDark)

print("\n\(checks - failures) of \(checks) checks passed")
exit(failures == 0 ? 0 : 1)
