import SwiftUI
import Charts

// MARK: - Data Model

// 1. Define categories for the stack
enum HealthCategory: String, CaseIterable, Plottable {
    case rest = "Rest"
    case active = "Active"
    case intense = "Intense"
    
    var color: Color {
        switch self {
        case .rest: return Color.blue
        case .active: return Color.green
        case .intense: return Color.pink
        }
    }
}

struct HealthDataPoint: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let value: Double
    let category: HealthCategory // 2. Add category to model
}

// MARK: - Main View
struct ContentView: View {
    @State private var selectedTimeRange = "W"
    let timeRanges = ["W", "M", "6M", "Y"]
    
    @State private var scrollPosition: Date = Date()
    
    // 3. Mock Data: Generates 3 points per day (Stacked)
    let data: [HealthDataPoint] = {
        var points: [HealthDataPoint] = []
        let calendar = Calendar.current
        let today = Date()
        
        for i in 0..<365 {
            if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                // Generate a point for each category for the same day
                for cat in HealthCategory.allCases {
                    // Random values customized per category for realism
                    let val: Double
                    switch cat {
                    case .rest: val = Double.random(in: 20...50)
                    case .active: val = Double.random(in: 10...40)
                    case .intense: val = Double.random(in: 5...25)
                    }
                    points.append(HealthDataPoint(date: date, value: val, category: cat))
                }
            }
        }
        return points.sorted { $0.date < $1.date }
    }()
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(alignment: .leading, spacing: 20) {
                
                // MARK: Segmented Controller
                Picker("Time Range", selection: $selectedTimeRange) {
                    ForEach(timeRanges, id: \.self) { range in
                        Text(range).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                
                // MARK: Average & Date Info
                VStack(alignment: .leading, spacing: 5) {
                    Text("AVERAGE BASDAI")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .fontWeight(.semibold)
                    
                    HStack(alignment: .lastTextBaseline) {
                        Text("\(Int(currentAverage))")
                            .font(.system(size: 38, weight: .regular))
                            .foregroundStyle(.white)
                    }
                    
                    Text(currentDateRangeString)
                        .foregroundStyle(.gray)
                        .font(.caption)
                }
                .padding(.horizontal)
                
                // MARK: The Chart
                Chart {
                    ForEach(data) { point in
                        BarMark(
                            x: .value("Date", point.date, unit: .day),
                            y: .value("Value", point.value)
                        )
                        // 4. This enables the Stacking & Legend
                        .foregroundStyle(by: .value("Type", point.category))
                        .cornerRadius(selectedTimeRange == "Y" ? 0 : 2)
                    }
                }
                // 5. Custom Color Mapping & Legend Setup
                .chartForegroundStyleScale([
                    HealthCategory.rest: HealthCategory.rest.color,
                    HealthCategory.active: HealthCategory.active.color,
                    HealthCategory.intense: HealthCategory.intense.color
                ])
                .chartLegend(position: .top, alignment: .leading, spacing: 20) {
                    HStack {
                        ForEach(HealthCategory.allCases, id: \.self) { cat in
                            HStack(spacing: 4) {
                                Circle().fill(cat.color).frame(width: 8, height: 8)
                                Text(cat.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(.gray)
                            }
                        }
                    }
                    .padding(.bottom, 10)
                }
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
                            .foregroundStyle(.gray.opacity(0.3))
                        AxisValueLabel()
                            .foregroundStyle(.gray)
                    }
                }
                .chartXAxis {
                    if selectedTimeRange == "W" {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                                .foregroundStyle(.gray)
                        }
                    } else if selectedTimeRange == "M" {
                        AxisMarks(values: .stride(by: .day)) { value in
                            if let date = value.as(Date.self) {
                                let day = Calendar.current.component(.day, from: date)
                                if day == 1 || day % 7 == 0 {
                                    AxisValueLabel(format: .dateTime.day(), centered: true)
                                        .foregroundStyle(.gray)
                                }
                            }
                        }
                    } else {
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel(format: .dateTime.month(), centered: true)
                                .foregroundStyle(.gray)
                        }
                    }
                }
                .chartScrollableAxes(.horizontal)
                .chartXVisibleDomain(length: currentVisibleInterval)
                .chartScrollPosition(x: $scrollPosition)
                .frame(height: 350)
                .padding(.horizontal, 10)
                .animation(.none, value: selectedTimeRange)
                
                Spacer()
            }
            .padding(.top)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            scrollToEnd()
        }
        .onChange(of: selectedTimeRange) {
            scrollToEnd()
        }
    }
    
    // MARK: - Logic Helpers
    
    var currentVisibleInterval: TimeInterval {
        let oneDay: TimeInterval = 3600 * 24
        switch selectedTimeRange {
        case "W": return oneDay * 7
        case "M": return oneDay * 30
        case "6M": return oneDay * 180
        case "Y": return oneDay * 365
        default: return oneDay * 7
        }
    }
    
    // Updated Logic: Calculate Sum of Stack per day, then average the days
    var currentAverage: Double {
        let startDate = scrollPosition
        let endDate = startDate.addingTimeInterval(currentVisibleInterval)
        
        let visibleData = data.filter {
            $0.date >= startDate && $0.date < endDate
        }
        
        if visibleData.isEmpty { return 0 }
        
        // Group by day to get total stack height per day
        let groupedByDay = Dictionary(grouping: visibleData) { element in
            Calendar.current.startOfDay(for: element.date)
        }
        
        let dailyTotals = groupedByDay.values.map { dayPoints in
            dayPoints.reduce(0) { $0 + $1.value }
        }
        
        let totalSum = dailyTotals.reduce(0, +)
        return totalSum / Double(dailyTotals.count)
    }
    
    var currentDateRangeString: String {
        let startDate = scrollPosition
        let endDate = startDate.addingTimeInterval(currentVisibleInterval)
        let formatter = DateFormatter()
        
        switch selectedTimeRange {
        case "W", "M":
            formatter.dateFormat = "d MMM"
            return "\(formatter.string(from: startDate)) – \(formatter.string(from: endDate))"
        case "6M", "Y":
            formatter.dateFormat = "MMM yyyy"
            return "\(formatter.string(from: startDate)) – \(formatter.string(from: endDate))"
        default: return ""
        }
    }
    
    func scrollToEnd() {
        if let lastDate = data.last?.date {
            let offset = currentVisibleInterval
            scrollPosition = lastDate.addingTimeInterval(-offset + (3600*24))
        }
    }
}

#Preview {
    ContentView()
}
