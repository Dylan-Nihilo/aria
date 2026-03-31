import XCTest
@testable import Aria

final class ReviewSchedulerTests: XCTestCase {
    func testFirstFiveIntervalsMatchRoadmapCadence() {
        let scheduler = ReviewScheduler()
        let referenceDate = ISO8601DateFormatter().date(from: "2026-03-31T08:00:00Z")!

        let offsets = (0..<5).map { reviewCount in
            let next = scheduler.nextReviewDate(reviewCount: reviewCount, from: referenceDate)
            return Calendar.current.dateComponents([.day], from: referenceDate, to: next).day
        }

        XCTAssertEqual(offsets, [1, 3, 7, 14, 30])
    }

    func testReviewCountClampsToLargestSupportedInterval() {
        let scheduler = ReviewScheduler()
        let referenceDate = ISO8601DateFormatter().date(from: "2026-03-31T08:00:00Z")!

        let next = scheduler.nextReviewDate(reviewCount: 12, from: referenceDate)
        let dayOffset = Calendar.current.dateComponents([.day], from: referenceDate, to: next).day

        XCTAssertEqual(dayOffset, 30)
    }
}
