import AppIntents
import UIKit

enum ShortcutStore {
  private static let db = UserDefaults.standard
  private static let lock = NSLock()
  private static var account: String? { db.string(forKey:"drift.shortcuts.owner") }
  private static func key(_ owner:String) -> String { "drift.shortcuts." + owner }
  private static func clock(_ owner:String) -> ShortcutClock {
    guard let data = db.data(forKey:key(owner)+".clock"),
          let value = try? JSONDecoder().decode(ShortcutClock.self, from:data) else { return ShortcutClock() }
    return value
  }
  private static func options(_ owner:String) -> [String:String] {
    db.dictionary(forKey:key(owner)+".apps") as? [String:String] ?? [:]
  }
  static func choices() -> [String:String] {
    lock.lock(); defer { lock.unlock() }
    guard let owner = account else { return [:] }
    return options(owner)
  }
  static func configure(_ owner:String, names:[String]) {
    lock.lock(); defer { lock.unlock() }
    let old = options(owner)
    let keep = Set(names)
    var apps = old.filter { keep.contains($0.value) }
    for name in keep.subtracting(old.values) { apps[UUID().uuidString] = name }
    db.set(apps,forKey:key(owner)+".apps")
    var state = clock(owner)
    if let id = state.active, apps[id] == nil {
      state.active = nil; state.start = nil
      db.set(try? JSONEncoder().encode(state),forKey:key(owner)+".clock")
    }
    db.set(owner,forKey:"drift.shortcuts.owner")
  }
  static func detach(_ owner:String) {
    lock.lock(); defer { lock.unlock() }
    guard account == owner else { return }
    db.removeObject(forKey:"drift.shortcuts.owner")
    var state = clock(owner)
    state.start = nil; state.active = nil
    db.set(try? JSONEncoder().encode(state),forKey:key(owner)+".clock")
  }
  static func snapshot(_ owner:String) -> [String:Any] {
    lock.lock(); defer { lock.unlock() }
    let state = clock(owner)
    var result:[String:Any] = ["days":state.days, "names":Array(options(owner).values).sorted()]
    if let date = state.lastClosed { result["closed"] = Int(date.timeIntervalSince1970) }
    if let id = state.active { result["active"] = options(owner)[id] }
    return result
  }
  static func record(_ id:String, opened:Bool) throws {
    lock.lock(); defer { lock.unlock() }
    guard let owner = account, options(owner)[id] != nil else {
      throw NSError(domain:"Driftboard",code:1,userInfo:[NSLocalizedDescriptionKey:"Sign in and choose the app in Driftboard first."])
    }
    var state = clock(owner)
    state.record(id, opened:opened, now:Date())
    db.set(try JSONEncoder().encode(state),forKey:key(owner)+".clock")
  }
}

@available(iOS 16.0, *)
struct TrackedApp: AppEntity {
  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Tracked app"
  static var defaultQuery = TrackedQuery()
  let id:String
  let name:String
  var displayRepresentation:DisplayRepresentation { DisplayRepresentation(title:"\(name)") }
}

@available(iOS 16.0, *)
struct TrackedQuery: EntityStringQuery {
  func suggestedEntities() async throws -> [TrackedApp] {
    ShortcutStore.choices().map { TrackedApp(id:$0.key, name:$0.value) }.sorted { $0.name < $1.name }
  }
  func entities(for identifiers:[String]) async throws -> [TrackedApp] {
    try await suggestedEntities().filter { identifiers.contains($0.id) }
  }
  func entities(matching string:String) async throws -> [TrackedApp] {
    try await suggestedEntities().filter { $0.name.localizedCaseInsensitiveContains(string) }
  }
}

@available(iOS 16.0, *)
struct StartDriftboardSession: AppIntent {
  static var title:LocalizedStringResource = "Start Driftboard Session"
  static var openAppWhenRun: Bool = false
  @Parameter(title:"App") var app:TrackedApp
  static var parameterSummary: some ParameterSummary { Summary("Start Driftboard session for \(\.$app)") }
  func perform() async throws -> some IntentResult {
    try ShortcutStore.record(app.id, opened:true)
    return .result()
  }
}

@available(iOS 16.0, *)
struct EndDriftboardSession: AppIntent {
  static var title:LocalizedStringResource = "End Driftboard Session"
  static var openAppWhenRun: Bool = false
  @Parameter(title:"App") var app:TrackedApp
  static var parameterSummary: some ParameterSummary { Summary("End Driftboard session for \(\.$app)") }
  func perform() async throws -> some IntentResult {
    try ShortcutStore.record(app.id, opened:false)
    return .result()
  }
}
