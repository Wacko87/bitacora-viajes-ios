import Foundation

@Observable
@MainActor
public final class TripExpensesViewModel {
    public init() {}

    public func totalExpensesEUR(for trip: Trip) -> Double {
        trip.expenses.reduce(0.0) { $0 + $1.amountInEUR }
    }

    public func partner1PaidEUR(for trip: Trip) -> Double {
        trip.expenses.filter { $0.paidByPartnerIndex == 0 }.reduce(0.0) { $0 + $1.amountInEUR }
    }

    public func partner2PaidEUR(for trip: Trip) -> Double {
        trip.expenses.filter { $0.paidByPartnerIndex == 1 }.reduce(0.0) { $0 + $1.amountInEUR }
    }

    public func partner1ShareTotal(for trip: Trip) -> Double {
        trip.expenses.reduce(0.0) { $0 + $1.partner1ShareInEUR }
    }

    /// Positive means Partner 2 owes Partner 1; Negative means Partner 1 owes Partner 2.
    public func netBalance(for trip: Trip) -> Double {
        partner1PaidEUR(for: trip) - partner1ShareTotal(for: trip)
    }

    public func expensesByCategory(for trip: Trip) -> [(category: ExpenseCategory, total: Double)] {
        let grouped = Dictionary(grouping: trip.expenses, by: { $0.category })
        return ExpenseCategory.allCases.compactMap { cat in
            let total = (grouped[cat] ?? []).reduce(0.0) { $0 + $1.amountInEUR }
            return total > 0 ? (category: cat, total: total) : nil
        }.sorted { $0.total > $1.total }
    }

    public func parsedAmount(from text: String) -> Double {
        Double(text.replacingOccurrences(of: ",", with: ".")) ?? 0.0
    }

    public func parsedExchangeRate(currencyCode: String, exchangeRateText: String) -> Double {
        if currencyCode.uppercased() == "EUR" { return 1.0 }
        return Double(exchangeRateText.replacingOccurrences(of: ",", with: ".")) ?? 0.0
    }

    public func isExpenseFormValid(
        title: String,
        amountText: String,
        currencyCode: String,
        exchangeRateText: String
    ) -> Bool {
        let validTitle = !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let validAmount = parsedAmount(from: amountText) > 0
        let validRate = parsedExchangeRate(currencyCode: currencyCode, exchangeRateText: exchangeRateText) > 0
        return validTitle && validAmount && validRate
    }

    public func makeValidatedExpense(
        title: String,
        amountText: String,
        currencyCode: String,
        exchangeRateText: String,
        category: ExpenseCategory,
        paidByPartnerIndex: Int,
        split: ExpenseSplit,
        date: Date,
        notes: String,
        trip: Trip
    ) -> TripExpense? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanAmount = parsedAmount(from: amountText)
        let rate = parsedExchangeRate(currencyCode: currencyCode, exchangeRateText: exchangeRateText)
        guard !cleanTitle.isEmpty, cleanAmount > 0, rate > 0 else { return nil }

        return TripExpense(
            title: cleanTitle,
            amount: cleanAmount,
            currencyCode: currencyCode,
            exchangeRateToEUR: rate,
            category: category,
            paidByPartnerIndex: paidByPartnerIndex,
            split: split,
            date: date,
            notes: notes.isEmpty ? nil : notes,
            trip: trip
        )
    }
}
