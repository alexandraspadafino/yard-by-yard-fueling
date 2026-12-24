import Foundation
import YardCore

var failures = 0, checks = 0
func check(_ name: String, _ ok: Bool) { checks += 1; if !ok { failures += 1 }; print(ok ? "ok    " : "FAIL  ", name) }

let gel = Food(name: "Gel", nutrients: Nutrients(carbs: 24, sodium: 110), isFavorite: true)
let treat = Food(name: "Treat", nutrients: Nutrients(carbs: 17, sodium: 105))
let fruit = Food(name: "Fruit snacks", nutrients: Nutrients(carbs: 19, sodium: 35))
let pretzel = Food(name: "Pretzels", nutrients: Nutrients(carbs: 23, sodium: 320))
let banana = Food(name: "Banana", nutrients: Nutrients(carbs: 27, sodium: 1))
let cola = Food(name: "Cola", nutrients: Nutrients(carbs: 39, sodium: 45, caffeine: 34))
let mystery = Food(name: "Quesadilla", nutrients: nil)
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
check("missing nutrition is reported", one.total(inLoop: 2, foods: foods).missing == [mystery.id])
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
            ok = ok && abs(total.carbs - 75) <= 10 && total.caffeine == 0 && (!x.meetsGoals || abs(total.sodium - 500) <= 75)
        }
        for id in best.servings.keys { count[foods[id]!.name, default: 0] += 1 }
        recent = Array(([best.servings] + recent).prefix(3))
    }
    return (repeats, count, ok, short)
}
let plain = run(favorite: nil)
check("suggestions stay near the goals, with no caffeine", plain.ok)
for f in [gel, treat, fruit, pretzel, banana] {
    let r = run(favorite: f), n = r.count[f.name] ?? 0
    print("       favorite \(f.name): \(n) of 24 loops, \(plain.count[f.name] ?? 0) without the star")
    check("\(f.name): never the same twice in a row, still near the goals", r.repeats == 0 && r.ok && r.short == 0)
    check("\(f.name): starred at least as often as unstarred", n >= plain.count[f.name] ?? 0)
}
check("nothing suggested when carbs are covered", Suggester.suggest(foods: all, goal: goal, covered: Nutrients(carbs: 70)).isEmpty)
let many = (0..<30).map { Food(name: "Food \($0)", nutrients: Nutrients(carbs: Double(12 + $0), sodium: Double($0 * 13))) }
let clock = Date(); _ = Suggester.suggest(foods: many, goal: goal, covered: Nutrients()); let took = Date().timeIntervalSince(clock)
print("       30 foods took \(String(format: "%.2f", took)) seconds in a debug build")
print("\n\(checks - failures) of \(checks) checks passed")
exit(failures == 0 ? 0 : 1)
