import Cocoa
import SwiftUI
import ServiceManagement
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private let model = Snapshot()
  private var channel: FlutterMethodChannel?
  private var item: NSStatusItem?
  private var dashboard: NSWindow?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)
    dashboard = NSApp.windows.first { $0 is MainFlutterWindow }
    dashboard?.isReleasedWhenClosed = false
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let icon = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { rect in
      NSApp.applicationIconImage.draw(in: rect)
      return true
    }
    status.button?.image = icon
    status.button?.toolTip = "Driftboard"
    let menu = NSMenu()
    let panel = NSMenuItem()
    let host = NSHostingView(rootView: QuickPanel(model: model))
    host.frame = NSRect(x: 0, y: 0, width: 310, height: 300)
    panel.view = host
    menu.addItem(panel)
    menu.addItem(.separator())
    if let flutter = dashboard?.contentViewController as? FlutterViewController {
      channel = FlutterMethodChannel(name:"drift/panel", binaryMessenger:flutter.engine.binaryMessenger)
      channel?.setMethodCallHandler { [weak self] call, reply in
        if call.method == "stats" {
          self?.model.values = call.arguments as? [String:Any] ?? [:]
          reply(nil)
        } else if call.method == "startup" {
          if #available(macOS 13.0, *) {
            let service = SMAppService.mainApp
            do {
              if let enabled = call.arguments as? Bool {
                if enabled && service.status == .notRegistered { try service.register() }
                if !enabled && service.status == .enabled { try service.unregister() }
              }
              switch service.status {
              case .enabled: reply("enabled")
              case .requiresApproval: reply("approval")
              case .notRegistered: reply("disabled")
              default: reply("unavailable")
              }
            } catch { reply("unavailable") }
          } else { reply("unavailable") }
        } else { reply(FlutterMethodNotImplemented) }
      }
    }
    let show = menu.addItem(withTitle: "Open Driftboard", action: #selector(showDashboard), keyEquivalent: "")
    show.target = self
    menu.addItem(.separator())
    let background = menu.addItem(withTitle: "Close Dashboard & Keep Tracking", action: #selector(backgroundDashboard), keyEquivalent: "q")
    background.target = self
    menu.addItem(withTitle: "Exit Driftboard Completely", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
    // Route the dashboard shortcut only. OS logout and termination remain available.
    if let quit = NSApp.mainMenu?.items.first?.submenu?.items.first(where: { $0.action == #selector(NSApplication.terminate(_:)) }) {
      quit.title = "Close Dashboard & Keep Tracking"
      quit.target = self
      quit.action = #selector(backgroundDashboard)
    }
    status.menu = menu
    item = status
  }

  @objc private func backgroundDashboard() {
    dashboard?.orderOut(nil)
    NSApp.setActivationPolicy(.accessory)
    item?.button?.toolTip = "Driftboard • Running in background"
  }

  @objc private func showDashboard() {
    NSApp.setActivationPolicy(.regular)
    item?.button?.toolTip = "Driftboard"
    NSApp.activate(ignoringOtherApps: true)
    dashboard?.makeKeyAndOrderFront(nil)
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    showDashboard()
    return true
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}

private final class Snapshot: ObservableObject {
  @Published var values: [String: Any] = [:]
}

private struct QuickPanel: View {
  @ObservedObject var model: Snapshot
  private func value(_ key: String) -> String { model.values[key] as? String ?? "—" }
  var body: some View {
    let percent = model.values["percent"] as? Int ?? 0
    let hours = model.values["hours"] as? [Int] ?? []
    let apps = model.values["apps"] as? [String] ?? []
    return VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Driftboard").font(.headline)
        Spacer()
        Text("TODAY").font(.caption.bold()).foregroundColor(.secondary)
      }
      if model.values.isEmpty {
        Text("Open Driftboard and sign in to see quick stats.").foregroundColor(.secondary)
      } else {
        HStack(spacing: 18) {
          ZStack {
            Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 8)
            Circle().trim(from: 0, to: min(1, CGFloat(percent)/100))
              .stroke(percent > 100 ? Color.pink : Color.mint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
              .rotationEffect(.degrees(-90))
            Text("\(percent)%").font(.headline.monospacedDigit())
          }.frame(width: 72, height: 72)
          VStack(alignment: .leading, spacing: 4) {
            Text("This Mac   " + value("time")).font(.headline)
            Text("Focus   " + value("focus"))
            Text("All   " + value("all") + " / " + value("goal")).foregroundColor(.secondary)
          }
        }.padding(.vertical, 5)
        HStack(alignment: .bottom, spacing: 3) {
          ForEach(hours.indices, id: \.self) { i in
            RoundedRectangle(cornerRadius: 2)
              .fill(hours[i] == 0 ? Color.secondary.opacity(0.4) : Color.cyan)
              .frame(height: max(2, min(42, CGFloat(hours[i])*42/3600)))
          }
        }.frame(height: 42, alignment: .bottom)
        HStack { Text("00"); Spacer(); Text("06"); Spacer(); Text("12"); Spacer(); Text("18"); Spacer(); Text("24") }
          .font(.caption2).foregroundColor(.secondary)
        Divider()
        ForEach(apps.indices, id: \.self) { i in
          Text("\(i+1)    " + apps[i]).font(.callout).lineLimit(1)
        }
      }
    }.padding(.horizontal, 18).frame(width: 310, height: 300)
  }
}
