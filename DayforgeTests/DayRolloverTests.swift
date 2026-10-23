import XCTest
@testable import Dayforge

final class DayRolloverTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int = 9, minute: Int = 0) -> Date {
        // October 2026: the 19th is a Monday, the 23rd a Friday.
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))!
    }

    private func key(_ day: Int) -> String { HabitHistory.key(for: date(day), calendar: calendar) }

    private func habit(doneDays: [String] = []) -> Habit {
        Habit(id: "walk", title: "Walk", detail: "", icon: "figure.walk", accent: .moss,
              streak: 0, isDone: false, doneDays: doneDays)
    }

    // MARK: Habits

    func testStreakCountsConsecutiveDaysEndingToday() {
        let days = [key(18), key(20), key(21), key(22), key(23)]
        XCTAssertEqual(HabitHistory.streak(doneDays: days, on: date(23), calendar: calendar), 4)
    }

    func testUnfinishedTodayKeepsYesterdaysStreak() {
        let days = [key(21), key(22)]
        XCTAssertEqual(HabitHistory.streak(doneDays: days, on: date(23), calendar: calendar), 2)
    }

    func testMissedDayEndsTheStreak() {
        let days = [key(20), key(21)]
        XCTAssertEqual(HabitHistory.streak(doneDays: days, on: date(23), calendar: calendar), 0)
    }

    func testTickingAndUntickingTodayMovesTheStreak() {
        var walk = habit(doneDays: [key(21), key(22)])
        walk.refresh(on: date(23), calendar: calendar)
        XCTAssertFalse(walk.isDone)
        XCTAssertEqual(walk.streak, 2)

        walk.setDone(true, on: date(23), calendar: calendar)
        XCTAssertTrue(walk.isDone)
        XCTAssertEqual(walk.streak, 3)
        XCTAssertEqual(walk.doneDays.last, key(23))

        walk.setDone(false, on: date(23), calendar: calendar)
        XCTAssertFalse(walk.isDone)
        XCTAssertEqual(walk.streak, 2)
    }

    func testNextDayClearsTheTickButKeepsTheStreak() {
        var walk = habit()
        walk.setDone(true, on: date(22), calendar: calendar)
        walk.refresh(on: date(23, 7), calendar: calendar)
        XCTAssertFalse(walk.isDone)
        XCTAssertEqual(walk.streak, 1)

        walk.refresh(on: date(24, 7), calendar: calendar)
        XCTAssertEqual(walk.streak, 0)
    }

    func testOldSavesBecomeHistory() {
        let ticked = HabitHistory.migratedDays(isDone: true, streak: 3, on: date(23), calendar: calendar)
        XCTAssertEqual(ticked, [key(21), key(22), key(23)])

        let unticked = HabitHistory.migratedDays(isDone: false, streak: 2, on: date(23), calendar: calendar)
        XCTAssertEqual(unticked, [key(21), key(22)])

        XCTAssertEqual(HabitHistory.migratedDays(isDone: false, streak: 0, on: date(23), calendar: calendar), [])
    }

    func testDecodingAHabitSavedBeforeHistoryExisted() throws {
        let json = #"{"id":"read","title":"Read","detail":"","icon":"book.fill","accent":"clay","streak":2,"isDone":true}"#
        let decoded = try JSONDecoder().decode(Habit.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.doneDays.count, 2)
        XCTAssertEqual(decoded.doneDays.last, HabitHistory.key(for: Date()))

        let encoded = try JSONEncoder().encode(decoded)
        let roundTrip = try JSONDecoder().decode(Habit.self, from: encoded)
        XCTAssertEqual(roundTrip.doneDays, decoded.doneDays)
    }

    func testWeekStartsOnTheCalendarsFirstWeekday() {
        let week = HabitHistory.week(containing: date(23), calendar: calendar)
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(HabitHistory.key(for: week[0], calendar: calendar), key(19))
        XCTAssertEqual(HabitHistory.key(for: week[6], calendar: calendar), key(25))
    }

    // MARK: Alarm

    func testWeekdayAlarmSkipsTheWeekend() {
        let friday = date(23, 23)
        let next = AlarmTiming.nextFire(hour: 6, minute: 30, repeatText: "Mon to Fri", after: friday, calendar: calendar)
        XCTAssertEqual(next, date(26, 6, minute: 30))
    }

    func testDailyAlarmRingsTomorrowAfterTodaysTimePassed() {
        let next = AlarmTiming.nextFire(hour: 6, minute: 30, repeatText: "Every day", after: date(23, 7), calendar: calendar)
        XCTAssertEqual(next, date(24, 6, minute: 30))
    }

    func testWeekendAlarmFromMidweek() {
        let next = AlarmTiming.nextFire(hour: 9, minute: 0, repeatText: "Weekends", after: date(21, 12), calendar: calendar)
        XCTAssertEqual(next, date(24, 9))
    }

    func testAlarmKitWeekdaysMatchTheRepeatOption() {
        let alarm = Alarm(hour: 6, minute: 30, label: "Wake", repeatText: "Weekends", isOn: true)
        XCTAssertEqual(AlarmScheduler.localeWeekdays(for: alarm), [.sunday, .saturday])
    }

    // MARK: Widget

    func testHabitsWidgetClearsTicksFromAnEarlierDay() {
        let item = HabitWidgetItem(id: "walk", title: "Walk", detail: "", icon: "figure.walk", accent: "moss", streak: 3, isDone: true)
        let stale = HabitsWidgetSnapshot(completed: 1, total: 1, items: [item], day: "2000-01-01")
        let fresh = stale.asOf(Date())
        XCTAssertEqual(fresh.completed, 0)
        XCTAssertFalse(fresh.items[0].isDone)

        let current = HabitsWidgetSnapshot(completed: 1, total: 1, items: [item], day: DayforgeDayKey.today)
        XCTAssertEqual(current.asOf(Date()), current)
    }
}
