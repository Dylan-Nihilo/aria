import Foundation

struct ReviewScheduler {
    private let intervalsInDays = [1, 3, 7, 14, 30]

    func nextReviewDate(reviewCount: Int, from date: Date) -> Date {
        let index = max(0, min(reviewCount, intervalsInDays.count - 1))
        let days = intervalsInDays[index]
        return Calendar.current.date(byAdding: .day, value: days, to: date) ?? date
    }
}
