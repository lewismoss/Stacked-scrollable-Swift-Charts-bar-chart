import SwiftUI
import Charts

// MARK: - Data Model
struct HealthDataPoint: Identifiable, Equatable {
    let id = UUID()
    let date: Date
    let value: Double
}

// MARK: - Main View
struct ContentView: View {
    // 1. Segmented Control State
    @State private var selectedTimeRange = "W"
    let timeRanges = ["W", "M", "6M", "Y"] // Removed "D" as we only have daily data
    
    // 2. Scroll State (Anchor date at the start of the screen)
    @State private var scrollPosition: Date = Date()
    
    // 3. Mock Data (Generates 365 days of random data for better zooming context)
    let data: [HealthDataPoint] = {
        var points: [HealthDataPoint] = []
        let calendar = Calendar.current
        let today = Date()
        
        // Generate 1 year of data
        for i in 0..<365 {
            if let date = calendar.date(byAdding: .day, value: -i, to: today) {
                let randomValue = Double.random(in: 40...120)
                points.append(HealthDataPoint(date: date, value: randomValue))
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
                    Text("AVERAGE")
                        .font(.caption)
                        .foregroundStyle(.gray)
                        .fontWeight(.semibold)
                    
                    HStack(alignment: .lastTextBaseline) {
                        Text("\(Int(currentAverage))")
                            .font(.system(size: 38, weight: .regular))
                            .foregroundStyle(.white)
                        Text("ms")
                            .foregroundStyle(.gray)
                            .fontWeight(.semibold)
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
                        .foregroundStyle(Color.pink)
                        // Dynamic corner radius based on zoom level (bars get thin in Year view)
                        .cornerRadius(selectedTimeRange == "Y" ? 0 : 4)
                    }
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
                    // Dynamic Axis Labels based on selection
                    if selectedTimeRange == "W" {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                                .foregroundStyle(.gray)
                        }
                    } else if selectedTimeRange == "M" {
                        AxisMarks(values: .stride(by: .day)) { value in
                            // Show fewer labels in Month view to avoid clutter
                            if let date = value.as(Date.self) {
                                let day = Calendar.current.component(.day, from: date)
                                if day == 1 || day % 7 == 0 { // Show 1st and every 7th day
                                    AxisValueLabel(format: .dateTime.day(), centered: true)
                                        .foregroundStyle(.gray)
                                }
                            }
                        }
                    } else {
                        // For 6M and Y, let Apple decide (usually Months)
                        AxisMarks(values: .automatic) { value in
                            AxisValueLabel(format: .dateTime.month(), centered: true)
                                .foregroundStyle(.gray)
                        }
                    }
                }
                // --- Scroll Logic ---
                .chartScrollableAxes(.horizontal)
                
                // DYNAMIC VISIBLE DOMAIN: This is what makes the Picker work
                .chartXVisibleDomain(length: currentVisibleInterval)
                
                .chartScrollPosition(x: $scrollPosition)
                
                .frame(height: 350)
                .padding(.horizontal, 10)
                // Disable animation to make the switch between ranges snappy
                .animation(.none, value: selectedTimeRange)
                
                Spacer()
            }
            .padding(.top)
        }
        .preferredColorScheme(.dark)
        .onAppear {
            scrollToEnd()
        }
        // When user changes the picker, jump to the most recent data
        .onChange(of: selectedTimeRange) {
            scrollToEnd()
        }
    }
    
    // MARK: - Logic Helpers
    
    // 1. Determine how many seconds visible on screen based on Picker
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
    
    // 2. Calculate Average based on visible window
    var currentAverage: Double {
        let calendar = Calendar.current
        let startDate = scrollPosition
        let endDate = startDate.addingTimeInterval(currentVisibleInterval)
        
        let visibleData = data.filter {
            $0.date >= startDate && $0.date < endDate
        }
        
        if visibleData.isEmpty { return 0 }
        let total = visibleData.reduce(0) { $0 + $1.value }
        return total / Double(visibleData.count)
    }
    
    // 3. Dynamic Date String (e.g., "8–14 Dec" or "Jan-Jun 2025")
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
        default:
            return ""
        }
    }
    
    // 4. Scroll Helper
    func scrollToEnd() {
        if let lastDate = data.last?.date {
            let offset = currentVisibleInterval
            // Scroll so the end of the window hits the last data point
            scrollPosition = lastDate.addingTimeInterval(-offset + (3600*24))
        }
    }
}

#Preview {
    ContentView()
}
