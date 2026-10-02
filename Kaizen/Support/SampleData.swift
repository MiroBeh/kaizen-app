import Foundation
import SwiftData

/// Seeds a plausible history on first launch so the prototype has something to
/// show before Apple Health is linked.
///
/// The shape mirrors the design mock: a slow cut from ~86 kg down to ~82 kg with
/// realistic daily noise, and four check-ins roughly a month apart.
@MainActor
enum SampleData {

    /// Inserts sample content if the store is empty. Safe to call on every launch.
    static func seedIfNeeded(in context: ModelContext) {
        let existingWeights = (try? context.fetchCount(FetchDescriptor<WeightEntry>())) ?? 0
        guard existingWeights == 0 else { return }

        seedWeights(in: context)
        seedCheckIns(in: context)
        seedTraining(in: context)
        _ = PlanTargets.current(in: context)
        try? context.save()
    }

    /// Removes everything and re-seeds. Wired to the debug reset action.
    static func reset(in context: ModelContext) {
        for photo in (try? context.fetch(FetchDescriptor<ProgressPhoto>())) ?? [] {
            PhotoStore.shared.delete(fileName: photo.fileName)
        }
        try? context.delete(model: ProgressPhoto.self)
        try? context.delete(model: CheckIn.self)
        try? context.delete(model: WeightEntry.self)
        try? context.delete(model: PlanTargets.self)

        // Child-to-parent. With `.nullify` the wrong order is not fatal, but it
        // is silently wasteful: deleting the Exercises first makes SwiftData nil
        // out every reference on rows that are about to be deleted anyway.
        // `CatalogSeedState` goes last, because it is what makes the catalog
        // seed itself again afterwards.
        try? context.delete(model: SetEntry.self)
        try? context.delete(model: SessionExercise.self)
        try? context.delete(model: Session.self)
        try? context.delete(model: RoutineExercise.self)
        try? context.delete(model: Routine.self)
        try? context.delete(model: Exercise.self)
        try? context.delete(model: CatalogSeedState.self)
        try? context.save()

        seedWeights(in: context)
        seedCheckIns(in: context)
        seedTraining(in: context)
        _ = PlanTargets.current(in: context)
        try? context.save()
    }

    // MARK: - Weights

    private static func seedWeights(in context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        for daysAgo in stride(from: historyDays, through: 0, by: -1) {
            // Roughly five weigh-ins a week, skipping a predictable couple of days.
            guard daysAgo % 7 != 3, daysAgo % 11 != 5 else { continue }
            guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: today) else { continue }

            // Weigh-ins happen in the morning.
            let stamped = calendar.date(bySettingHour: 7, minute: 20, second: 0, of: date) ?? date
            context.insert(
                WeightEntry(
                    date: stamped,
                    kilograms: weight(daysAgo: daysAgo, withNoise: true),
                    source: .sample
                )
            )
        }
    }

    // MARK: - The demo weight curve

    private static let historyDays = 120
    /// Where the curve ends up today.
    private static let currentWeight = 82.4
    /// A steady cut of roughly 1.25 kg a month.
    private static let dailyDrift = 0.042

    /// One shared curve, so the sparkline, the trend deltas and the weights
    /// shown next to each check-in photo all tell the same story.
    ///
    /// - Parameter withNoise: adds deterministic day-to-day water-weight swing.
    ///   Check-ins read off the smooth curve instead, since they stand in for a
    ///   number the user would have recorded deliberately.
    private static func weight(daysAgo: Int, withNoise: Bool) -> Double {
        let trend = currentWeight + dailyDrift * Double(daysAgo)
        guard withNoise else { return (trend * 10).rounded() / 10 }

        // Two out-of-phase sine waves stand in for water weight: the series
        // wobbles like a real one without changing between launches.
        let elapsed = Double(historyDays - daysAgo)
        let noise = sin(elapsed * 0.9) * 0.35 + sin(elapsed * 0.31) * 0.28
        return ((trend + noise) * 10).rounded() / 10
    }

    // MARK: - Training

    /// Two Routines and eight finished Sessions, chosen so that a surface which
    /// cannot render a case the closed tickets pinned down fails visibly: two
    /// Sessions on one day, an ad-hoc Session with no Routine, one trained under
    /// a Routine that has since been deleted, one listing the same exercise
    /// twice, and one holding nothing but bodyweight sets.
    ///
    /// **No Session in progress.** That would put every simulator launch into
    /// the resume state and hide the three paths most in need of looking at: the
    /// empty tab, the start flow, and the replaced start affordance.
    private static func seedTraining(in context: ModelContext) {
        // The catalog is the app's own content, not sample data — but the
        // Routines below need rows to point at, and it is idempotent.
        ExerciseCatalog.seedIfNeeded(in: context)

        let existingRoutines = (try? context.fetchCount(FetchDescriptor<Routine>())) ?? 0
        guard existingRoutines == 0 else { return }

        let catalog = Dictionary(
            ((try? context.fetch(FetchDescriptor<Exercise>())) ?? [])
                .compactMap { exercise in exercise.catalogID.map { ($0, exercise) } },
            uniquingKeysWith: { first, _ in first }
        )
        func exercise(_ id: String) -> Exercise? { catalog[id] }

        let push = routine(
            "PUSH DAY",
            position: 0,
            plan: [
                ("barbell-bench-press", Prescription(sets: 3, reps: 8, weightKilograms: 80)),
                ("incline-dumbbell-bench-press", Prescription(sets: 3, reps: 10, weightKilograms: 26)),
                ("overhead-press", Prescription(sets: 3, reps: 8, weightKilograms: 45)),
                ("cable-triceps-pushdown", Prescription(sets: 3, reps: 12, weightKilograms: 30)),
                ("dip", Prescription(sets: 3, reps: 10)),
            ],
            catalog: catalog,
            in: context
        )
        let pull = routine(
            "PULL DAY",
            position: 1,
            plan: [
                ("barbell-row", Prescription(sets: 4, reps: 8, weightKilograms: 70)),
                ("lat-pulldown", Prescription(sets: 3, reps: 12, weightKilograms: 55)),
                ("pull-up", Prescription(sets: 3, reps: 8)),
                ("barbell-curl", Prescription(sets: 3, reps: 10, weightKilograms: 30)),
            ],
            catalog: catalog,
            in: context
        )
        // A tombstone from the start: invisible on every surface, and kept only
        // so the Session trained under it still resolves a name.
        let retired = routine(
            "OLD UPPER",
            position: 2,
            plan: [("barbell-bench-press", Prescription(sets: 5, reps: 5, weightKilograms: 72.5))],
            catalog: catalog,
            in: context
        )
        retired.deletedAt = calendarDate(daysAgo: 60)

        let plan: [(daysAgo: Int, hour: Int, routine: Routine?, performed: [(String, [(Int, Double?)])])] = [
            (96, 18, retired, [
                ("barbell-bench-press", [(5, 72.5), (5, 72.5), (5, 72.5), (5, 70), (4, 70)]),
            ]),
            (82, 7, pull, [
                ("barbell-row", [(8, 62.5), (8, 62.5), (8, 62.5), (7, 62.5)]),
                ("lat-pulldown", [(12, 50), (11, 50), (10, 50)]),
                ("pull-up", [(8, nil), (7, nil), (5, nil)]),
                ("barbell-curl", [(10, 27.5), (10, 27.5), (9, 27.5)]),
            ]),
            (54, 18, push, [
                ("barbell-bench-press", [(8, 75), (8, 75), (7, 75)]),
                ("incline-dumbbell-bench-press", [(10, 24), (10, 24), (9, 24)]),
                ("overhead-press", [(8, 42.5), (7, 42.5), (7, 42.5)]),
                ("cable-triceps-pushdown", [(12, 27.5), (12, 27.5), (12, 27.5)]),
                ("dip", [(10, nil), (9, nil), (8, nil)]),
            ]),
            // An ad-hoc Session: no Routine, and so no plan on any of its rows.
            (40, 12, nil, [
                ("goblet-squat", [(12, 24), (12, 24)]),
                ("plank", [(60, nil)]),
            ]),
            // The same exercise twice in one Session: heavy rows first, a
            // back-off set at the end.
            (26, 7, pull, [
                ("barbell-row", [(8, 70), (8, 70), (8, 70), (6, 70)]),
                ("lat-pulldown", [(12, 55), (12, 55), (11, 55)]),
                ("pull-up", [(9, nil), (8, nil), (6, nil)]),
                ("barbell-row", [(12, 50)]),
            ]),
            // Bodyweight only, so a surface that assumes a weight shows itself.
            (12, 19, nil, [
                ("pull-up", [(10, nil), (8, nil), (7, nil)]),
                ("dip", [(12, nil), (10, nil)]),
                ("plank", [(75, nil)]),
            ]),
            // Two on one day, which one day header has to hold without either
            // of them being special.
            (5, 7, push, [
                ("barbell-bench-press", [(8, 80), (8, 80), (8, 80), (6, 80)]),
                ("overhead-press", [(8, 45), (8, 45), (7, 45)]),
                ("cable-triceps-pushdown", [(12, 30), (12, 30), (12, 30)]),
            ]),
            (5, 19, pull, [
                ("barbell-row", [(8, 72.5), (8, 72.5), (8, 72.5), (8, 72.5)]),
                ("pull-up", [(10, nil), (9, nil), (8, nil)]),
                ("barbell-curl", [(10, 30), (10, 30), (10, 30)]),
            ]),
        ]

        for entry in plan {
            let session = Session(
                date: calendarDate(daysAgo: entry.daysAgo, hour: entry.hour),
                isFinished: true,
                routine: entry.routine
            )
            context.insert(session)

            for (position, performed) in entry.performed.enumerated() {
                guard let exercise = exercise(performed.0) else { continue }
                let node = SessionExercise(
                    position: position,
                    exercise: exercise,
                    // The plan as it stood when the exercise came up — a copy,
                    // and nil wherever nothing prescribed it.
                    prescription: entry.routine?.orderedExercises
                        .first { $0.exercise === exercise }?
                        .prescription
                )
                context.insert(node)
                node.session = session

                for (index, performedSet) in performed.1.enumerated() {
                    let logged = SetEntry(
                        position: index,
                        reps: performedSet.0,
                        weightKilograms: performedSet.1,
                        // Sample history reads as typed throughout: a flag that
                        // says "nobody chose this" is an audit signal, and
                        // seeding it would put noise in the only place it is
                        // ever read from.
                        repsFromPrescription: false,
                        weightFromPrescription: false
                    )
                    context.insert(logged)
                    logged.sessionExercise = node
                }
            }
        }
    }

    private static func routine(
        _ name: String,
        position: Int,
        plan: [(String, Prescription)],
        catalog: [String: Exercise],
        in context: ModelContext
    ) -> Routine {
        let routine = Routine(name: name, position: position)
        context.insert(routine)
        for (index, entry) in plan.enumerated() {
            guard let exercise = catalog[entry.0] else { continue }
            let row = RoutineExercise(position: index, exercise: exercise, prescription: entry.1)
            context.insert(row)
            row.routine = routine
        }
        return routine
    }

    private static func calendarDate(daysAgo: Int, hour: Int = 18, minute: Int = 30) -> Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: today) ?? today
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    // MARK: - Check-ins

    private static func seedCheckIns(in context: ModelContext) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        // Matches the mock: four check-ins, the two outer ones fully posed.
        let plan: [(daysAgo: Int, poses: [Pose])] = [
            (91, [.front, .side, .back]),
            (58, [.front, .side]),
            (28, [.front, .side, .back]),
            (2,  [.front, .side, .back]),
        ]

        for entry in plan {
            guard let date = calendar.date(byAdding: .day, value: -entry.daysAgo, to: today) else { continue }
            let checkIn = CheckIn(
                date: date,
                weightKilograms: weight(daysAgo: entry.daysAgo, withNoise: false)
            )
            context.insert(checkIn)

            for pose in entry.poses {
                guard
                    let image = PlaceholderPhoto.make(),
                    let fileName = PhotoStore.shared.save(image)
                else { continue }
                let photo = ProgressPhoto(pose: pose, fileName: fileName)
                context.insert(photo)
                photo.checkIn = checkIn
            }
        }
    }
}
