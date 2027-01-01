import Foundation

/// A finished backyard race with made-up records, written through the same log functions the app uses during a race.
/// For checking the summary and Analytics without running a real race. Loops fall on the hour from the start,
/// as in a real backyard race, and the athlete comes in 40 to 50 minutes into each loop.
public enum TestRace {
    public static let name = "TESTING ANALYTICS"

    /// `now` decides where the race ends: it finishes before the hour that `now` is in.
    public static func make(now: Date = .now, loops: Int = 12) -> RaceBook {
        let hour = Calendar.current.dateInterval(of: .hour, for: now)?.start ?? now
        let start = hour.addingTimeInterval(-Double(loops) * 3600)

        var race = Race(name: name, scheduledStart: start, format: .backyard, tracking: .loop)
        race.actualStart = start
        race.endedAt = start.addingTimeInterval(Double(loops) * 3600 - 900)
        // Eleven full loops. The twelfth was started and not finished.
        race.finishedMeters = Double(loops - 1) * Race.backyardLoopMeters

        let banana = Food(name: "Banana", serving: "1 banana", label: NutritionLabel([.carbs: 27, .sodium: 1, .calories: 105, .potassium: 420, .magnesium: 32]), isFavorite: true)
        var gel = Food(name: "Gel", serving: "1 gel", label: NutritionLabel([.carbs: 22, .sodium: 50, .calories: 100]), canSuggest: false)
        gel.supplementKind = .gel
        var caffeineGel = Food(name: "Caffeine gel", serving: "1 gel", label: NutritionLabel([.carbs: 22, .sodium: 50, .calories: 100, .caffeine: 100]), canSuggest: false)
        caffeineGel.supplementKind = .caffeine
        var salt = Food(name: "Salt tablet", serving: "1 tablet", label: NutritionLabel([.sodium: 300]), canSuggest: false)
        salt.supplementKind = .electrolytes
        var powder = Food(name: "Carb powder", serving: "1 scoop", label: NutritionLabel([.carbs: 25, .sodium: 100, .calories: 100]), canSuggest: false)
        powder.supplementKind = .carbPowder

        let plan = FuelingPlan(
            targets: [LoopTarget(startingLoop: 2, goal: LoopGoal(carbs: 60, sodium: 500, fluids: 500))],
            scheduled: [
                ScheduledItem(foodID: salt.id, amount: .servings(1), frequency: .everyLoops(1, startingLoop: 2), place: .atStop),
                ScheduledItem(foodID: powder.id, amount: .servings(1), frequency: .everyLoops(1, startingLoop: 2), place: .atStop),
                ScheduledItem(foodID: gel.id, amount: .servings(2), frequency: .everyLoops(1, startingLoop: 2), place: .carried),
            ],
            caffeine: [CaffeineTime(at: start.addingTimeInterval(4 * 3600), foodID: caffeineGel.id, servings: 1)],
            bottle: 500)

        var book = RaceBook(race: race, foods: [banana, gel, caffeineGel, salt, powder], plan: plan)
        let crew = "Crew", device = "Test race"

        for loop in 1...(loops - 1) {
            let loopStart = start.addingTimeInterval(Double(loop - 1) * 3600)
            let came = loopStart.addingTimeInterval(2400 + Double((loop * 97) % 600))
            let went = came.addingTimeInterval(180 + Double((loop * 53) % 120))
            _ = book.log.athleteIsIn(from: loop, at: came, device: device)
            _ = book.log.athleteIsOut(after: loop, at: went, device: device)

            // The stop for the next loop opens when the athlete comes in.
            let stop = loop + 1, t = came.addingTimeInterval(90)
            _ = book.log.log(banana.id, amount: 1, loop: stop, by: crew, device: device, at: t)
            _ = book.log.log(salt.id, amount: 1, loop: stop, by: crew, device: device, at: t.addingTimeInterval(30))
            _ = book.log.log(gel.id, amount: 2, loop: stop, by: crew, device: device, at: t.addingTimeInterval(60))
            if stop == 5 { _ = book.log.log(caffeineGel.id, amount: 1, loop: stop, by: crew, device: device, at: t.addingTimeInterval(75)) }
            book.logBottle([powder.id: 1], milliliters: 500, loop: stop, by: crew, device: device, at: t.addingTimeInterval(120))
            book.log.setPeed(stop % 3 != 0, inLoop: stop, device: device, at: t.addingTimeInterval(150))

            switch stop {
            case 4, 8: _ = book.log.addNote("Hot. Drank more of the bottle.", feelings: [.hot], loop: stop, by: crew, device: device, at: t)
            case 7: _ = book.log.addNote("Stomach unsettled, ate less.", feelings: [.nausea], loop: stop, by: crew, device: device, at: t)
            case 10: _ = book.log.addNote("Tired. Walked the last minutes.", feelings: [.lowEnergy, .cramping], loop: stop, by: crew, device: device, at: t)
            default: break
            }
        }
        return book
    }
}
