import workmanager_apple
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    WorkmanagerPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
      if let registrar = registry.registrar(forPlugin: "DriftScreen") {
        AppDelegate.registerScreen(registrar.messenger())
      }
    }
    WorkmanagerPlugin.registerPeriodicTask(withIdentifier: "dev.glassminute.driftboard.sync", earliestBeginInSeconds: 900)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    Self.registerScreen(engineBridge.applicationRegistrar.messenger())
  }

  static func registerScreen(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "drift/screen", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      if call.method == "isPhone" {
        result(UIDevice.current.userInterfaceIdiom == .phone)
        return
      }
      if UIDevice.current.userInterfaceIdiom == .phone {
        if call.method == "shortcutMatches" {
          let schemes = Bundle.main.object(forInfoDictionaryKey:"LSApplicationQueriesSchemes") as? [String] ?? []
          result(schemes.filter { scheme in
            guard let url = URL(string:scheme + "://") else { return false }
            return UIApplication.shared.canOpenURL(url)
          })
          return
        }
        if call.method == "openShortcuts" {
          UIApplication.shared.open(URL(string:"shortcuts://")!,options:[:]) { result($0) }
          return
        }
        if let owner = call.arguments as? String {
          if call.method == "shortcutState" {
            if #available(iOS 16, *) { result(ShortcutStore.snapshot(owner)) } else { result(nil) }
            return
          }
          if call.method == "detachShortcuts" {
            ShortcutStore.detach(owner)
            result(nil)
            return
          }
        }
        if call.method == "configureShortcuts", let args = call.arguments as? [String:Any],
           let owner = args["owner"] as? String, !owner.isEmpty, let names = args["names"] as? [String] {
          ShortcutStore.configure(owner,names:names)
          result(true)
          return
        }
      }
      #if SCREEN_REPORT
      if #available(iOS 16.0, *), UIDevice.current.userInterfaceIdiom == .phone,
         let store = UserDefaults(suiteName: "group.dev.glassminute.driftboard"),
         let owner = call.arguments as? String, !owner.isEmpty {
        let key = "daily-" + owner
        if call.method == "totals" {
          result(store.string(forKey: "monitor") == key && AuthorizationCenter.shared.authorizationStatus == .approved
            ? store.dictionary(forKey: key) ?? [:] : [:])
          return
        }
        if call.method == "stop" {
          if store.string(forKey: "monitor") == key {
            store.removeObject(forKey: "monitor")
            DeviceActivityCenter().stopMonitoring([DeviceActivityName(key)])
          }
          result(nil)
          return
        }
        if call.method == "available" { result(true); return }
        Task { @MainActor in
          do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            if call.method == "enable" {
              let center = DeviceActivityCenter()
              if let old = store.string(forKey: "monitor"), old != key {
                center.stopMonitoring([DeviceActivityName(old)])
              }
              let name = DeviceActivityName(key)
              if !center.activities.contains(name) {
                let schedule = DeviceActivitySchedule(intervalStart: DateComponents(hour: 0, minute: 0),
                  intervalEnd: DateComponents(hour: 23, minute: 59, second: 59), repeats: true)
                var events = [DeviceActivityEvent.Name: DeviceActivityEvent]()
                for minutes in stride(from: 15, through: 1440, by: 15) {
                  let threshold = DateComponents(hour: minutes / 60, minute: minutes % 60)
                  if #available(iOS 17.4, *) {
                    events[.init(String(minutes))] = DeviceActivityEvent(threshold: threshold, includesPastActivity: false)
                  } else {
                    events[.init(String(minutes))] = DeviceActivityEvent(threshold: threshold)
                  }
                }
                do {
                  try center.startMonitoring(name, during: schedule, events: events)
                } catch {
                  result(FlutterError(code: "monitor", message: "Could not schedule Screen Time monitoring. Try again.", details: nil))
                  return
                }
              }
              store.set(key, forKey: "monitor")
              result(true)
              return
            }
            guard let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
                  let root = scene.keyWindow?.rootViewController else {
              result(FlutterError(code: "window", message: "Reopen Driftboard and try again.", details: nil))
              return
            }
            root.present(UIHostingController(rootView: HistoryView()), animated: true)
            result(nil)
          } catch {
            result(FlutterError(code: "permission", message: "Allow Screen Time access in Settings to see history.", details: nil))
          }
        }
        return
      }
      #endif
      result(false)
    }
  }
}

#if SCREEN_REPORT
import SwiftUI
import FamilyControls
import DeviceActivity

@available(iOS 16.0, *)
private struct HistoryView: View {
  @Environment(\.dismiss) private var dismiss
  @State private var date = Date()
  var body: some View {
    NavigationStack {
      VStack {
        DatePicker("Day", selection: $date, in: ...Date(), displayedComponents: .date).padding()
        DeviceActivityReport(.init("Driftboard.day"), filter: DeviceActivityFilter(
          segment: .hourly(during: Calendar.current.dateInterval(of: .day, for: date)!),
          devices: .init([.iPhone])
        )).id(date)
        Text("iPhone activity stays inside this report.").font(.footnote).foregroundStyle(.secondary)
      }
      .navigationTitle("Screen Time")
      .toolbar { Button("Done") { dismiss() } }
    }
  }
}
#endif
