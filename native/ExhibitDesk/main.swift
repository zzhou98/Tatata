import AppKit
import CryptoKit
import Security

typealias Fields = [String: Any]
struct Failure: Error {
  var key: String
  init(_ key: String) { self.key = key }
}
let fm = FileManager.default
let app = Bundle.main.executableURL!.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let resources = app.appending(path: "Contents/Resources")
let job = URL(filePath: CommandLine.arguments.last ?? "")
let work = fm.temporaryDirectory.appending(path: UUID().uuidString)
let xcode = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.dt.Xcode")
func progress(_ phase: String) {
  try? Data(phase.utf8).write(to: job.appending(path: "progress"), options: .atomic)
}

@discardableResult
func run(_ tool: String, _ args: [String], _ error: String, timeout: Double = 90) throws -> Data {
  let process = Process()
  process.executableURL = URL(filePath: "/usr/bin/" + tool)
  process.arguments = args
  process.currentDirectoryURL = work
  if let xcode {
    var env = ProcessInfo.processInfo.environment
    env["DEVELOPER_DIR"] = xcode.appending(path: "Contents/Developer").path
    process.environment = env
  }
  let output = Pipe()
  process.standardOutput = output
  process.standardError = FileHandle.nullDevice
  try process.run()
  let timer = DispatchWorkItem { if process.isRunning { process.terminate() } }
  DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: timer)
  defer { timer.cancel() }
  let data = output.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  guard process.terminationStatus == 0 else { throw Failure(error) }
  return data
}

func plist(_ data: Data) throws -> Fields {
  guard let d = try PropertyListSerialization.propertyList(from: data, format: nil) as? Fields
  else { throw Failure("invalid") }
  return d
}
func version(_ info: URL, _ bundle: String) throws -> (String, Int) {
  let fields = try plist(Data(contentsOf: info))
  guard fields["CFBundleIdentifier"] as? String == bundle, fields["CFBundleExecutable"] as? String == "Tatata",
        let v = fields["CFBundleShortVersionString"] as? String, let b = Int(fields["CFBundleVersion"] as? String ?? "")
  else { throw Failure("invalid") }
  return (v, b)
}
func current(_ url: URL) throws -> (String, Int) {
  try version(url.appending(path: "Contents/Info.plist"), DeskPolicy.bundle)
}

func control(_ args: [String], key: String, timeout: Int = 20) throws -> [Fields] {
  let file = work.appending(path: UUID().uuidString)
  defer { try? fm.removeItem(at: file) }
  try run("xcrun", ["devicectl"] + args + ["--timeout","\(timeout)","--json-output",file.path],
          key == "devices" ? "xcode" : "connect", timeout: Double(timeout + 10))
  let json = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? Fields
  guard let result = json?["result"] as? Fields, let array = result[key] as? [Fields] else { throw Failure("connect") }
  return array
}

struct Provision {
  let team: String, bundle: String, issued: Date, expires: Date, devices: [String]
  init(_ url: URL) throws {
    let p = try plist(run("security", ["cms","-D","-i",url.path], "sign"))
    guard let e = p["Entitlements"] as? Fields,
          let t = e["com.apple.developer.team-identifier"] as? String,
          let identifier = e["application-identifier"] as? String, identifier.hasPrefix(t + "."),
          let d = p["ProvisionedDevices"] as? [String],
          let i = p["CreationDate"] as? Date, let x = p["ExpirationDate"] as? Date,
          e["get-task-allow"] as? Bool == true
    else { throw Failure("sign") }
    team = t
    bundle = String(identifier.dropFirst(t.count + 1))
    guard DeskPolicy.valid(bundle, for: t) else { throw Failure("sign") }
    devices = d
    issued = i
    expires = x
  }
  static func list() -> [Provision] {
    ["Developer/Xcode/UserData","MobileDevice"].flatMap { path -> [Provision] in
      let folder = fm.homeDirectoryForCurrentUser.appending(path: "Library/\(path)/Provisioning Profiles")
      let files = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
      return files.filter { $0.pathExtension == "mobileprovision" }.compactMap { try? Provision($0) }
    }.sorted { $0.expires > $1.expires }
  }
}

func teams() -> [String] {
  var value: CFTypeRef?
  let query: [CFString: Any] = [kSecClass: kSecClassIdentity, kSecMatchLimit: kSecMatchLimitAll,
                                kSecReturnRef: true]
  guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess,
        let identities = value as? [SecIdentity] else { return [] }
  let keys = identities.compactMap { identity -> String? in
    var c: SecCertificate?
    guard SecIdentityCopyCertificate(identity, &c) == errSecSuccess, let cert = c,
          let name = SecCertificateCopySubjectSummary(cert) as String?, name.hasPrefix("Apple Development:"),
          let values = SecCertificateCopyValues(cert, [kSecOIDX509V1SubjectName] as CFArray, nil) as? [String: Any],
          let subject = values[kSecOIDX509V1SubjectName as String] as? Fields,
          let parts = subject[kSecPropertyKeyValue as String] as? [Fields],
          let field = parts.first(where: { $0[kSecPropertyKeyLabel as String] as? String == kSecOIDOrganizationalUnitName as String }),
          let id = field[kSecPropertyKeyValue as String] as? String, DeskPolicy.team(id)
    else { return nil }
    return id
  }
  return Set(keys).sorted()
}

func applications(_ id: String) throws -> [Fields] {
  try control(["device","info","apps","--device",id], key: "apps").filter {
    let name = $0["bundleIdentifier"] as? String ?? ""
    return name == DeskPolicy.bundle || name.hasPrefix(DeskPolicy.bundle + ".")
  }
}

func scan() throws -> DeskReply {
  guard xcode != nil else { throw Failure("xcode") }
  let devices = try control(["list","devices"], key: "devices")
  let profiles = Provision.list()
  let keys = teams()
  var rows = [DeskTarget]()
  for device in devices {
    guard let hw = device["hardwareProperties"] as? Fields,
          let id = hw["udid"] as? String, let kind = hw["deviceType"] as? String,
          ["iPhone","iPad"].contains(kind), let props = device["deviceProperties"] as? Fields else { continue }
    var row = DeskTarget(id: id, name: props["name"] as? String ?? kind, kind: kind, team: "", bundle: "")
    let connection = device["connectionProperties"] as? Fields
    if connection?["pairingState"] as? String != "paired" { row.status = "pair" }
    else if props["developerModeStatus"] as? String == "disabled" { row.status = "mode" }
    else if let apps = try? applications(id) {
      row.online = true
      if let a = DeskPolicy.choose(apps, kind: kind) {
        row.bundle = a["bundleIdentifier"] as? String ?? ""
        row.build = Int(a["bundleVersion"] as? String ?? "") ?? 0
        row.version = a["version"] as? String ?? ""
        row.installed = true
      }
      if let p = profiles.first(where: { $0.devices.contains(id) && (!row.installed || row.bundle == $0.bundle) }) {
        row.team = p.team
        row.bundle = p.bundle
        if row.installed { row.issued = p.issued; row.expires = p.expires }
      } else if row.installed && row.bundle != DeskPolicy.bundle {
        row.team = String(row.bundle.split(separator: ".").last ?? "")
      } else if keys.count == 1 { row.team = keys[0] }
      if !row.installed && !row.team.isEmpty && row.bundle.isEmpty {
        row.bundle = DeskPolicy.bundle + "." + row.team
      }
      if !keys.contains(row.team) { row.status = row.team.isEmpty && !keys.isEmpty ? "choose" : "account" }
    } else { row.status = "connect" }
    rows.append(row)
  }
  return DeskReply(status: keys.isEmpty ? "account" : (rows.isEmpty ? "pair" : "ready"), devices: rows, teams: keys)
}

func prepare(_ mac: URL) throws -> URL {
  let res = mac.appending(path: "Contents/Resources")
  let root = work.appending(path: "Kit")
  try run("ditto", ["-x","-k",res.appending(path: "DeviceKit.zip").path,root.path], "invalid")
  let names = try JSONDecoder().decode([String].self, from: Data(contentsOf: root.appending(path: "Shared.json")))
  for name in names {
    guard !name.hasPrefix("."), !name.contains("/") else { throw Failure("invalid") }
    try fm.copyItem(at: res.appending(path: name), to: root.appending(path: "Payload").appending(path: name))
  }
  guard try version(root.appending(path: "Info.plist"), "$(PRODUCT_BUNDLE_IDENTIFIER)") == current(mac)
  else { throw Failure("invalid") }
  return root
}

func sign(_ row: DeskTarget, root: URL, mac: URL, derived: URL, provision: Bool) throws -> (URL, Provision) {
  guard DeskPolicy.valid(row.bundle, for: row.team),
        row.id.range(of: "^[0-9A-Fa-f-]{20,42}$", options: .regularExpression) != nil
  else { throw Failure("account") }
  let project = root.appending(path: "Tatata.xcodeproj")
  var args = ["xcodebuild","-quiet","-project",project.path,"-scheme","Tatata","-configuration","Release",
              "-destination", provision ? "id=" + row.id : "generic/platform=iOS", "-derivedDataPath",derived.path,
              "DEVELOPMENT_TEAM=" + row.team, "PRODUCT_BUNDLE_IDENTIFIER=" + row.bundle,
              "CODE_SIGN_STYLE=Automatic", "CODE_SIGN_IDENTITY=Apple Development"]
  if provision {
    args.append("-allowProvisioningUpdates")
    if !row.installed { args.append("-allowProvisioningDeviceRegistration") }
  }
  try run("xcrun", args + ["build"], "sign", timeout: 300)
  let result = derived.appending(path: "Build/Products/Release-iphoneos/Tatata.app")
  let p = try Provision(result.appending(path: "embedded.mobileprovision"))
  try run("codesign", ["--verify","--strict",result.path], "sign")
  let e = try plist(run("codesign", ["-d","--entitlements",":-",result.path], "sign"))
  guard p.team == row.team, p.bundle == row.bundle, p.devices.contains(row.id), p.expires > Date(),
        e["application-identifier"] as? String == row.team + "." + row.bundle,
        e["com.apple.developer.team-identifier"] as? String == row.team,
        try version(result.appending(path: "Info.plist"), row.bundle) == current(mac) else { throw Failure("sign") }
  return (result, p)
}

func install(_ targets: [DeskTarget], from mac: URL) throws -> [DeskTarget] {
  guard !targets.isEmpty else { return [] }
  progress("prepare")
  try run("codesign", ["--verify","--deep","--strict",mac.path], "invalid")
  let (v,b) = try current(mac)
  let root = try prepare(mac)
  let available = try scan()
  return targets.map { target in
    var row = target
    let derived = work.appending(path: UUID().uuidString)
    defer { try? fm.removeItem(at: derived) }
    do {
      guard let match = available.devices.first(where: { $0.id == row.id }), match.online
      else { throw Failure("connect") }
      guard row.installed == match.installed, available.teams.contains(row.team),
            (match.installed ? (match.bundle == row.bundle && (match.team.isEmpty || match.team == row.team))
                             : (row.bundle == DeskPolicy.bundle + "." + row.team || row.bundle == match.bundle))
      else { throw Failure("account") }
      guard match.build <= b else { throw Failure("newer") }
      progress("signing")
      let renew = match.installed && match.build == b
      let fresh = !match.installed || (match.expires ?? .distantPast) <= Date()
      let (product, profile) = try sign(row, root: root, mac: mac, derived: derived, provision: renew || fresh)
      progress("installing")
      try run("xcrun", ["devicectl","device","install","app","--device",row.id,product.path,"--timeout","420"],
              "device", timeout: 440)
      guard let apps = try? applications(row.id), apps.contains(where: {
        $0["bundleIdentifier"] as? String == row.bundle && $0["version"] as? String == v
          && $0["bundleVersion"] as? String == String(b)
      }) else { throw Failure("verify") }
      row.status = DeskPolicy.installedStatus(previous: row.expires, expiry: profile.expires, renewal: renew)
      row.expires = profile.expires
      row.issued = profile.issued
      row.receipt = true
      row.online = true
      row.installed = true
      row.build = b
      row.version = v
      do { try DeskReceipts.write(row) } catch { row.status = "record" }
    } catch { row.status = (error as? Failure)?.key ?? "device" }
    return row
  }
}


func perform(_ r: DeskRequest) throws -> DeskReply {
  switch r.action {
  case .scan: return try scan()
  case .xcode:
    guard let xcode, NSWorkspace.shared.open(xcode) else { throw Failure("xcode") }
    return DeskReply(status: "instructions")
  case .check:
    let item = try Update(r)
    return DeskReply(status: item.release.build > (try current(app)).1 ? "available" : "latest", release: item.release)
  case .install:
    let results = try install(r.targets, from: app)
    let complete = results.allSatisfy { ["installed","same","earlier"].contains($0.status) }
    return DeskReply(status: complete ? "done" : "partial", devices: results)
  case .update: return try Update(r).apply(r)
  case .restart:
    guard let parent = NSRunningApplication(processIdentifier: getppid()), parent.bundleURL?.path == app.path,
          parent.bundleIdentifier == DeskPolicy.bundle else { throw Failure("manual") }
    let config = NSWorkspace.OpenConfiguration()
    config.createsNewApplicationInstance = true
    let done = job.appending(path: "reply.json")
    let restartWork = work
    NSWorkspace.shared.openApplication(at: app, configuration: config) { new, error in
      try? fm.removeItem(at: restartWork)
      if error == nil, new != nil, new?.processIdentifier != parent.processIdentifier {
        try? fm.removeItem(at: done.deletingLastPathComponent().appending(path: "request.json"))
        parent.terminate()
      }
      exit(0)
    }
    RunLoop.main.run()
    return DeskReply(status: "manual")
  }
}

func execute() -> DeskReply {
  do {
    try fm.createDirectory(at: work, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? fm.removeItem(at: work) }
    let request = try JSONDecoder().decode(DeskRequest.self, from: Data(contentsOf: job.appending(path: "request.json")))
    return try perform(request)
  } catch { return DeskReply(status: (error as? Failure)?.key ?? "failed") }
}

if CommandLine.arguments.count == 2 {
  try JSONEncoder().encode(execute()).write(to: job.appending(path: "reply.json"), options: .atomic)
}
