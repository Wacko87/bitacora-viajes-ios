import SwiftUI
import SwiftData

public struct AddExpenseSheet: View {
    @Bindable var trip: Trip
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dependencies) private var dependencies
    @AppStorage("partner1_name") private var partner1Name: String = "Viajero 1"
    @AppStorage("partner2_name") private var partner2Name: String = "Viajero 2"

    @State private var viewModel = TripExpensesViewModel()
    @State private var title: String = ""
    @State private var amountText: String = ""
    @State private var currencyCode: String = "EUR"
    @State private var exchangeRateText: String = "1.0"
    @State private var category: ExpenseCategory = .food
    @State private var paidByIndex: Int = 0
    @State private var split: ExpenseSplit = .equal
    @State private var notes: String = ""
    @State private var date: Date = Date()
    @State private var saveErrorMessage: String?

    public init(trip: Trip) {
        self.trip = trip
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Concepto e Importe") {
                    TextField("Ej: Cena tradicional, Taxi al aeropuerto", text: $title)

                    HStack {
                        TextField("0.00", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.title3.bold())

                        Picker("Moneda", selection: $currencyCode) {
                            Text("EUR (€)").tag("EUR")
                            Text("USD ($)").tag("USD")
                            Text("JPY (¥)").tag("JPY")
                            Text("GBP (£)").tag("GBP")
                            Text("CHF").tag("CHF")
                        }
                        .pickerStyle(.menu)
                    }

                    if currencyCode != "EUR" {
                        HStack {
                            Text("Tipo de cambio a EUR")
                            Spacer()
                            TextField("1.00", text: $exchangeRateText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 90)
                        }
                    }

                    Picker("Categoría", selection: $category) {
                        ForEach(ExpenseCategory.allCases, id: \.self) { cat in
                            Label(cat.localizedTitle, systemImage: cat.iconName).tag(cat)
                        }
                    }
                }

                Section("División de Gastos") {
                    Picker("¿Quién ha pagado?", selection: $paidByIndex) {
                        Text(partner1Name).tag(0)
                        Text(partner2Name).tag(1)
                    }
                    .pickerStyle(.segmented)

                    Picker("Reparto", selection: $split) {
                        ForEach(ExpenseSplit.allCases, id: \.self) { s in
                            Text(s.localizedTitle).tag(s)
                        }
                    }
                }

                Section("Detalles Opcionales") {
                    DatePicker("Fecha", selection: $date, displayedComponents: .date)
                    TextField("Notas adicionales o enlaces", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Nuevo Gasto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        saveExpense()
                    }
                    .disabled(!viewModel.isExpenseFormValid(
                        title: title,
                        amountText: amountText,
                        currencyCode: currencyCode,
                        exchangeRateText: exchangeRateText
                    ))
                }
            }
            .alert("Error al guardar gasto", isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )) {
                Button("Aceptar", role: .cancel) {}
            } message: {
                Text(saveErrorMessage ?? "")
            }
        }
    }

    private func saveExpense() {
        guard let newExpense = viewModel.makeValidatedExpense(
            title: title,
            amountText: amountText,
            currencyCode: currencyCode,
            exchangeRateText: exchangeRateText,
            category: category,
            paidByPartnerIndex: paidByIndex,
            split: split,
            date: date,
            notes: notes,
            trip: trip
        ) else { return }

        do {
            try dependencies.repository.addExpense(newExpense, to: trip, in: modelContext)
            dependencies.haptics.notification(.success)
            dismiss()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }
}
