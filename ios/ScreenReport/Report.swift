import ExtensionKit
import DeviceActivity
import SwiftUI
import FamilyControls
import ManagedSettings

@main
struct ScreenReport: DeviceActivityReportExtension {
  var body: some DeviceActivityReportScene { DailyReport() }
}

struct Usage {
  var hours = Array(repeating: 0.0, count: 24)
  var apps = [ApplicationToken: TimeInterval]()
}

struct DailyReport: DeviceActivityReportScene {
  let context = DeviceActivityReport.Context("Driftboard.day")
  let content: (Usage) -> UsageView = { UsageView(data: $0) }

  func makeConfiguration(representing results: DeviceActivityResults<DeviceActivityData>) async -> Usage {
    var usage = Usage()
    for await result in results {
      for await segment in result.activitySegments {
        let hour = Calendar.current.component(.hour, from: segment.dateInterval.start)
        usage.hours[hour] += segment.totalActivityDuration
        for await category in segment.categories {
          for await app in category.applications {
            if let token = app.application.token {
              usage.apps[token, default: 0] += app.totalActivityDuration
            }
          }
        }
      }
    }
    return usage
  }
}

struct UsageView: View {
  let data: Usage
  func duration(_ seconds: Double) -> String {
    "\(Int(seconds)/3600)h \(Int(seconds)/60 % 60)m"
  }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        Text(duration(data.hours.reduce(0,+))).font(.largeTitle.bold())
        HStack(alignment: .bottom, spacing: 3) {
          ForEach(0..<24, id: \.self) { hour in
            Capsule().fill(data.hours[hour] > 0 ? Color.mint : Color.secondary)
              .frame(height: max(3, min(120, data.hours[hour]/30)))
              .accessibilityLabel("\(hour) hours, \(duration(data.hours[hour]))")
          }
        }
        HStack {
          ForEach(["00","06","12","18"], id: \.self) { Text($0).frame(maxWidth: .infinity,alignment:.leading) }
        }.font(.caption).foregroundStyle(.secondary)
        if data.hours.reduce(0,+) == 0 { Text("No Screen Time data available for this day.") }
        ForEach(data.apps.keys.sorted { data.apps[$0]! > data.apps[$1]! }, id: \.self) { token in
          HStack {
            Label(token).labelStyle(.titleAndIcon)
            Spacer()
            Text(duration(data.apps[token]!)).monospacedDigit()
          }
        }
      }.padding()
    }
  }
}
