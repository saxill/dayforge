import XCTest
@testable import Dayforge

final class BrainTrainingTests: XCTestCase {
    func testNudgePlannerCreatesOneDaytimeNudgeForEachUpcomingDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let start = calendar.date(from: DateComponents(year: 2026, month: 10, day: 21, hour: 8, minute: 15))!
        var rng = SeededRandom(dateKey: "brain-training-test")

        let dates = BrainTrainingNudgePlanner.dates(startingAfter: start, calendar: calendar, using: &rng)

        XCTAssertEqual(dates.count, BrainTrainingNudgePlanner.horizonDays)
        XCTAssertEqual(Set(dates.map { DayforgeDayKey.key(for: $0, calendar: calendar) }).count, dates.count)
        XCTAssertTrue(dates.allSatisfy { date in
            let components = calendar.dateComponents([.hour, .minute], from: date)
            guard let hour = components.hour, let minute = components.minute else { return false }
            return BrainTrainingNudgePlanner.startHour <= hour && hour < BrainTrainingNudgePlanner.endHour && (0..<60).contains(minute)
        })
    }

    func testBrainTrainingWidgetSnapshotOnlyMarksTheCurrentDailyAsComplete() {
        var snapshot = BrainTrainingWidgetSnapshot(dailyDate: DayforgeDayKey.today,
                                                   dailyScore: 13,
                                                   dailyStreak: 2,
                                                   bestSprint: 20,
                                                   bestMarathon: 15,
                                                   rounds: 7)
        XCTAssertTrue(snapshot.playedDailyToday)
        XCTAssertEqual(snapshot.dailyStatus, "Daily 13/15")

        snapshot.dailyDate = "2000-01-01"
        XCTAssertFalse(snapshot.playedDailyToday)
        XCTAssertEqual(snapshot.dailyStatus, "Daily ready")
    }
}
