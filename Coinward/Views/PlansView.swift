import SwiftUI

struct PlansView: View {
    let profile: Profile
    @Environment(\.modelContext) private var context
    @State private var showingAdd = false

    var sortedPlans: [Plan] {
        profile.plans.sorted { $0.startMonth > $1.startMonth }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(sortedPlans, id: \.id) { plan in
                    NavigationLink(value: plan) {
                        VStack(alignment: .leading) {
                            Text(plan.name)
                                .font(.headline)
                            Text(planDateRange(plan))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets {
                        context.delete(sortedPlans[index])
                    }
                }
            }
            .navigationTitle("Plans")
            .navigationDestination(for: Plan.self) { plan in
                PlanDetailView(plan: plan, currency: profile.currency)
            }
            .toolbar {
                Button { showingAdd = true } label: {
                    Image(systemName: "plus")
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddPlanView(profile: profile)
            }
            .overlay {
                if profile.plans.isEmpty {
                    ContentUnavailableView("No Plans", systemImage: "list.clipboard",
                                           description: Text("Create a monthly budget plan"))
                }
            }
        }
    }

    private func planDateRange(_ plan: Plan) -> String {
        if let end = plan.endMonth {
            return "\(plan.startMonth) to \(end)"
        }
        return "From \(plan.startMonth)"
    }
}

struct AddPlanView: View {
    let profile: Profile
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var hasEnd = false
    @State private var startYear: Int
    @State private var startMonth: Int
    @State private var endYear: Int
    @State private var endMonth: Int

    init(profile: Profile) {
        self.profile = profile
        let (y, m) = Budget.currentYearMonth()
        _startYear = State(initialValue: y)
        _startMonth = State(initialValue: m)
        _endYear = State(initialValue: y)
        _endMonth = State(initialValue: 12)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Plan name", text: $name)

                Section("Start") {
                    Picker("Month", selection: $startMonth) {
                        ForEach(1...12, id: \.self) { Text(Format.shortMonth(month: $0)).tag($0) }
                    }
                    Stepper(value: $startYear, in: 2020...2040) {
                        Text(verbatim: "Year: \(startYear)")
                    }
                }

                Toggle("Has end date", isOn: $hasEnd)

                if hasEnd {
                    Section("End") {
                        Picker("Month", selection: $endMonth) {
                            ForEach(1...12, id: \.self) { Text(Format.shortMonth(month: $0)).tag($0) }
                        }
                        Stepper(value: $endYear, in: 2020...2040) {
                            Text(verbatim: "Year: \(endYear)")
                        }
                    }
                }
            }
            .navigationTitle("New Plan")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let start = Budget.ymString(year: startYear, month: startMonth)
                        let end = hasEnd ? Budget.ymString(year: endYear, month: endMonth) : nil
                        let plan = Plan(name: name.isEmpty ? "Budget" : name, startMonth: start, endMonth: end)
                        plan.profile = profile
                        context.insert(plan)
                        dismiss()
                    }
                }
            }
        }
    }
}
