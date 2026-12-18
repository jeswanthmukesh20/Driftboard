import Cocoa
import SQLite3
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var activity: NSObjectProtocol?
  private var locked = false
  private var observedApps = [String:URL]()
  private func thumbnail(_ name: String) -> FlutterStandardTypedData? {
    guard !name.contains("/"), !name.isEmpty else { return nil }
    var url = observedApps[name] ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: name)
    if url == nil {
      for base in ["/Applications","/System/Applications","/System/Applications/Utilities","/Applications/Utilities"] {
        let candidate = URL(fileURLWithPath: base).appendingPathComponent(name + ".app")
        if FileManager.default.fileExists(atPath: candidate.path) { url = candidate; break }
      }
    }
    guard let path = url?.path,
      let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:48,pixelsHigh:48,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),
      let context = NSGraphicsContext(bitmapImageRep:bitmap) else {return nil}
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    NSWorkspace.shared.icon(forFile:path).draw(in:NSRect(x:0,y:0,width:48,height:48))
    NSGraphicsContext.restoreGraphicsState()
    guard let bytes = bitmap.representation(using:.png,properties:[:]) else {return nil}
    return FlutterStandardTypedData(bytes:bytes)
  }
  @objc private func lockScreen() { locked = true }
  @objc private func unlockScreen() { locked = false }

  override func awakeFromNib() {
    let notifications = DistributedNotificationCenter.default()
    notifications.addObserver(self, selector: #selector(lockScreen), name: Notification.Name("com.apple.screenIsLocked"), object: nil)
    notifications.addObserver(self, selector: #selector(unlockScreen), name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
    activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep], reason: "Record foreground app time while Driftboard is hidden")
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    FlutterMethodChannel(name: "drift/usage", binaryMessenger: flutterViewController.engine.binaryMessenger).setMethodCallHandler { call, result in
      if call.method == "icon", let name = call.arguments as? String {
        result(self.thumbnail(name)); return
      }
      if call.method == "history" {
        let picker = NSOpenPanel()
        picker.prompt = "Read app intervals"
        picker.message = "Choose a readable knowledgeC.db copy for this Mac."
        guard picker.runModal() == .OK, let url = picker.url else { result(nil); return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        var db: OpaquePointer?
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement); sqlite3_close(db) }
        let sql = "SELECT ZVALUESTRING,ZSTARTDATE,ZENDDATE FROM ZOBJECT WHERE ZSTREAMNAME='/app/usage' AND ZSTARTDATE>? AND ZENDDATE>ZSTARTDATE AND ZVALUESTRING IS NOT NULL ORDER BY ZSTARTDATE"
        guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_prepare_v2(db,sql,-1,&statement,nil) == SQLITE_OK else {
          result(FlutterError(code:"history", message:"This file is inaccessible or has no supported Mac usage history.", details:nil)); return
        }
        sqlite3_bind_double(statement,1,Date().timeIntervalSinceReferenceDate - 32*86400)
        var rows = [[Any]]()
        var names = [String:String]()
        while sqlite3_step(statement) == SQLITE_ROW {
          let bundle = String(cString: sqlite3_column_text(statement,0))
          if names[bundle] == nil {
            names[bundle] = NSWorkspace.shared.urlForApplication(withBundleIdentifier:bundle)?.deletingPathExtension().lastPathComponent ?? bundle
          }
          let times = [Int32(1),Int32(2)].map { (sqlite3_column_double(statement,$0)+978307200)*1000 }
          if times.allSatisfy({$0.isFinite && $0 > 0 && $0 < 4102444800000}) {
            rows.append([names[bundle] ?? bundle,Int64(times[0]),Int64(times[1])])
          }
        }
        result(rows); return
      }
      guard !self.locked, CGDisplayIsAsleep(CGMainDisplayID()) == 0,
            let app = NSWorkspace.shared.frontmostApplication,
            app.activationPolicy == .regular,
            [CGEventType.mouseMoved, .keyDown, .leftMouseDown, .scrollWheel].map({ CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }).min() ?? 180 < 180,
            !app.isHidden else { result(nil); return }
      if let name = app.localizedName, let url = app.bundleURL { self.observedApps[name] = url }
      result(app.localizedName)
    }
    super.awakeFromNib()
    title = "Driftboard"
    titlebarAppearsTransparent = true
    titleVisibility = .hidden
    backgroundColor = NSColor(calibratedRed: 0.055, green: 0.05, blue: 0.105, alpha: 1)
    if frame.width < 980 { setContentSize(NSSize(width: 1120, height: 730)); center() }

  }
}
