import SwiftUI
import SwiftData
import Charts

public struct TripExpensesView: View {
    @Bindable var trip: Trip
    @AppStorage("partner_1_profile") private var partner1ProfileData: Data = Data()
    @AppStorage("partner_2_profile") private var partner2ProfileData: Data = Data()
    @State private var viewModel = TripExpensesViewModel()
    @State private var showingAddExpenseSheet: Bool = false

    private var partner1Name: String {
        (try? JSONDecoder().decode(PartnerProfile.self, from: partner1ProfileData))?.name ?? "Viajero 1"
    }

    private var partner2Name: String {
        (try? JSONDecoder().decode(PartnerProfile.self, from: partner2ProfileData))?.name ?? "Viajero 2"
    }

    public init(trip: Trip) {
        self.trip = trip
    }

    private var totalExpensesEUR: Double {
        viewModel.totalExpensesEUR(for: trip)
    }

    private var partner1PaidEUR: Double {
        viewModel.partner1PaidEUR(for: trip)
    }

    private var partner2PaidEUR: Double {
        viewModel.partner2PaidEUR(for: trip)
    }

    private var netBalance: Double {
        viewModel.netBalance(for: trip)
    }

    private var expensesByCategory: [(category: ExpenseCategory, total: Double)] {
        viewModel.expensesByCategory(for: trip)
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header Summary Card
                VStack(spacing: 12) {
                    Text("Total Gastado en el Viaje")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(totalExpensesEUR, format: .currency(code: "EUR"))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.accentColor)

                    Divider()

                    // Balance Breakdown
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(partner1Name)
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Text("Aportó:")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(partner1PaidEUR, format: .currency(code: "EUR"))
                                .font(.headline)
                        }

                        Spacer()

                        Image(systemName: "arrow.left.arrow.right.circle.fill")
                            .font(.title2)
                            .foregroundStyle(.tertiary)

                        Spacer()

                        VStack(alignment: .trailing, spacing: 4) {
                            Text(partner2Name)
                                .font(.caption.bold())
                                .foregroundStyle(.secondary)
                            Text("Aportó:")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text(partner2PaidEUR, format: .currency(code: "EUR"))
                                .font(.headline)
                        }
                    }
                    .padding(.top, 4)

                    // Settle up banner
                    HStack {
                        Image(systemName: netBalance == 0 ? "checkmark.circle.fill" : "scalemass.fill")
                            .foregroundStyle(netBalance == 0 ? .green : .blue)
                        if netBalance > 0.01 {
                            Text("\(partner2Name) debe abonar \(abs(netBalance), format: .currency(code: "EUR")) a \(partner1Name)")
                                .font(.footnote.weight(.medium))
                        } else if netBalance < -0.01 {
                            Text("\(partner1Name) debe abonar \(abs(netBalance), format: .currency(code: "EUR")) a \(partner2Name)")
                                .font(.footnote.weight(.medium))
                        } else {
                            Text("¡Cuentas perfectamente equilibradas al 50%!")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(.green)
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 14)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .padding()
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 4)

                // Category Chart
                if !expensesByCategory.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Distribución por Categoría")
                            .font(.headline)

                        Chart(expensesByCategory, id: \.category) { item in
                            SectorMark(
                                angle: .value("Gasto", item.total),
                                innerRadius: .ratio(0.6),
                                angularInset: 1.5
                            )
                            .cornerRadius(5)
                            .foregroundStyle(by: .value("Categoría", item.category.localizedTitle))
                        }
                        .frame(height: 180)
                        .chartLegend(position: .bottom, spacing: 12)
                    }
                    .padding()
                    .background(Color(.systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
                }

                // Expenses List
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Detalle de Gastos (\(trip.expenses.count))")
                            .font(.headline)
                        Spacer()
                        Button {
                            showingAddExpenseSheet = true
                        } label: {
                            Label("Añadir", systemImage: "plus.circle.fill")
                                .font(.subheadline.bold())
                        }
                    }

                    if trip.expenses.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "creditcard")
                                .font(.system(size: 40))
                                .foregroundStyle(.tertiary)
                            Text("No hay gastos registrados aún")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Button("Registrar Primer Gasto") {
                                showingAddExpenseSheet = true
                            }
                            .buttonStyle(.borderedProminent)
                            .padding(.top, 4)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 32)
                    } else {
                        ForEach(trip.expenses.sorted(by: { $0.date > $1.date })) { exp in
                            HStack(spacing: 14) {
                                Image(systemName: exp.category.iconName)
                                    .font(.title3)
                                    .foregroundStyle(.white)
                                    .frame(width: 40, height: 40)
                                    .background(Color.accentColor.gradient)
                                    .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(exp.title)
                                        .font(.subheadline.weight(.semibold))
                                    Text("Pagado por: \(exp.paidByPartnerIndex == 0 ? partner1Name : partner2Name) • \(exp.split.localizedTitle)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(exp.amountInEUR, format: .currency(code: "EUR"))
                                        .font(.subheadline.bold())
                                    if exp.currencyCode.uppercased() != "EUR" {
                                        Text("\(exp.amount, specifier: "%.2f") \(exp.currencyCode)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                            Divider()
                        }
                    }
                }
                .padding()
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.06), radius: 8, y: 4)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Gastos del Viaje")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAddExpenseSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddExpenseSheet) {
            AddExpenseSheet(trip: trip)
        }
    }
}
