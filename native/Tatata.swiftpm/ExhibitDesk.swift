#if targetEnvironment(macCatalyst) || TATATA_DESK
import Foundation

// Only this data crosses the boundary between the Catalyst UI and its signed Mac tool.
struct DeskRequest: Codable {
  enum Action: String, Codable { case scan, install, check, update, xcode, restart }
  var action: Action
  var targets: [DeskTarget] = []
  var source = ""
  var folder: URL?
  var expected: DeskRelease?
  static let github = "https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Update.json"
}

struct DeskTarget: Codable, Identifiable {
  var id: String
  var name: String
  var kind: String
  var team: String
  var bundle: String
  var version = ""
  var build = 0
  var expires: Date?
  var issued: Date?
  var installed = false
  var receipt = false
  var online = false
  var status = ""
}

struct DeskRelease: Codable, Equatable {
  let version: String
  let build: Int
  let bytes: Int64
  let sha256: String
}

struct DeskReply: Codable {
  var status: String
  var devices: [DeskTarget] = []
  var teams: [String] = []
  var release: DeskRelease?
}

// A successful install is recorded even if the user closed the window before it finished.
// Keep only the last verified installation of Tatata per device, on this Mac.
enum DeskReceipts {
  private static var folder: URL {
    URL(filePath: NSHomeDirectory()).appending(path: "Library/Application Support/Tatata/Device Receipts")
  }
  static func read() -> [DeskTarget] {
    let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    return files.filter { $0.pathExtension == "json" }.compactMap { file in
      guard let data = try? Data(contentsOf: file), let row = try? JSONDecoder().decode(DeskTarget.self, from: data),
            row.receipt, file.lastPathComponent == row.id + ".json" else { return nil }
      return row
    }
  }
  static func merge(_ live: [DeskTarget], records: [DeskTarget]) -> [DeskTarget] {
    var rows = live
    for saved in records {
      if let index = rows.firstIndex(where: { $0.id == saved.id }) {
        if !rows[index].online {
          let issue = rows[index].status
          rows[index] = saved
          rows[index].online = false
          rows[index].status = issue
        } else if rows[index].bundle == saved.bundle && rows[index].build == saved.build
          && (rows[index].team.isEmpty || rows[index].team == saved.team) {
          if rows[index].team.isEmpty { rows[index].team = saved.team }
          rows[index].issued = saved.issued
          rows[index].expires = saved.expires
          rows[index].receipt = true
        }
      } else {
        var previous = saved
        previous.online = false
        previous.status = "connect"
        rows.append(previous)
      }
    }
    return rows
  }
  #if TATATA_DESK
  static func write(_ row: DeskTarget) throws {
    guard row.receipt, row.id.range(of: "^[0-9A-Fa-f-]{20,42}$", options: .regularExpression) != nil else { return }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try JSONEncoder().encode(row).write(to: folder.appending(path: row.id + ".json"), options: .atomic)
  }
  #endif
}

enum DeskPolicy {
  static let bundle = "com.tatatastudio.botanical.library"
  static func team(_ name: String) -> Bool {
    name.range(of: "^[A-Z0-9]{10}$", options: .regularExpression) != nil && name.utf8.count == 10
  }
  static func valid(_ identifier: String, for team: String) -> Bool {
    Self.team(team) && (identifier == bundle || identifier == bundle + "." + team)
  }
  static func installedStatus(previous: Date?, expiry: Date, renewal: Bool) -> String {
    guard renewal, let previous else { return "installed" }
    if expiry == previous { return "same" }
    return expiry < previous ? "earlier" : "installed"
  }
  static func seconds(_ expiry: Date, now: Date) -> Int {
    max(0, Int(ceil(expiry.timeIntervalSince(now))))
  }
  static func choose(_ apps: [[String:Any]], kind: String) -> [String:Any]? {
    // When the iPad holds a second test install, always keep it separate.
    if kind == "iPad", let original = apps.first(where: { $0["bundleIdentifier"] as? String == bundle }) {
      return original
    }
    let candidates = kind == "iPhone" ? apps.filter {
      ($0["bundleIdentifier"] as? String ?? "").hasPrefix(bundle + ".")
    } : []
    return (candidates.isEmpty ? apps : candidates).max { (Int($0["bundleVersion"] as? String ?? "") ?? 0)
      < (Int($1["bundleVersion"] as? String ?? "") ?? 0) }
  }
  static func source(_ string: String) -> URL? {
    guard let url = URL(string: string), url.scheme?.lowercased() == "https",
          url.host?.isEmpty == false, url.user == nil, url.password == nil, url.fragment == nil,
          url.query == nil else { return nil }
    return url.lastPathComponent == "Tatata-Update.json" ? url : url.appendingPathComponent("Tatata-Update.json")
  }
}
#endif

#if targetEnvironment(macCatalyst)
import SwiftUI
import UniformTypeIdentifiers
import Darwin

private enum DeskTool {
  static let binary = Bundle.main.bundleURL.appending(path: "Contents/MacOS/TatataDesk")
  static func execute(_ request: DeskRequest, directory: URL) throws -> DeskReply {
    let fm = FileManager.default
    guard fm.isExecutableFile(atPath: binary.path) else { return DeskReply(status: "missing") }
    try fm.createDirectory(at: directory, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? fm.removeItem(at: directory) }
    try JSONEncoder().encode(request).write(to: directory.appending(path: "request.json"), options: .atomic)
    let argv = [strdup(binary.path), strdup(directory.path), nil]
    let env = ["HOME","TMPDIR","USER","LOGNAME","LANG"].compactMap { key in
      ProcessInfo.processInfo.environment[key].map { key + "=" + $0 }
    } + ["PATH=/usr/bin:/bin:/usr/sbin:/sbin"]
    let variables = env.map { strdup($0) } + [nil]
    defer { (argv + variables).forEach { free($0) } }
    var pid: pid_t = -1
    let result = posix_spawn(&pid, binary.path, nil, nil, argv, variables)
    guard result == 0 else { return DeskReply(status: "missing") }
    var status: Int32 = 0
    while waitpid(pid, &status, 0) < 0 {
      if errno != EINTR { return DeskReply(status: "failed") }
    }
    guard let data = try? Data(contentsOf: directory.appending(path: "reply.json")) else {
      return DeskReply(status: request.action == .restart ? "manual" : "failed")
    }
    return try JSONDecoder().decode(DeskReply.self, from: data)
  }
}

@MainActor private final class DeskSession: ObservableObject {
  static let shared = DeskSession()
  @Published var devices: [DeskTarget] = []
  @Published var teams: [String] = []
  @Published var selection = Set<String>()
  @Published var busy = false
  @Published var phase = ""
  @Published var status = ""
  @Published var update: DeskRelease?
  @Published var folder: URL?
  @Published var restart = false
  init() {
    devices = DeskReceipts.read().map { var row = $0; row.online = false; row.status = "connect"; return row }
  }

  func eligible(_ d: DeskTarget) -> Bool {
    d.online && teams.contains(d.team) && DeskPolicy.valid(d.bundle, for: d.team)
  }
  var selected: [DeskTarget] { devices.filter { selection.contains($0.id) && eligible($0) } }

  func submit(_ request: DeskRequest) {
    guard !busy, !restart || request.action == .restart else { return }
    busy = true
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    phase = request.action == .scan ? "scan" : request.action == .check ? "check" : "prepare"
    if request.action == .check { update = nil; folder = request.folder }
    Task {
      let access = request.folder?.startAccessingSecurityScopedResource() == true
      defer { if access { request.folder?.stopAccessingSecurityScopedResource() } }
      let timer = Task {
        while !Task.isCancelled {
          try? await Task.sleep(for: .milliseconds(400))
          if !Task.isCancelled, let text = try? String(contentsOf: dir.appending(path: "progress"), encoding: .utf8) {
            phase = text
          }
        }
      }
      let reply = await Task.detached(priority: .userInitiated) {
        (try? DeskTool.execute(request, directory: dir)) ?? DeskReply(status: "failed")
      }.value
      timer.cancel()
      busy = false
      status = reply.status
      if request.action == .scan {
        teams = reply.teams
        let rows = DeskReceipts.merge(reply.devices, records: DeskReceipts.read())
        devices = rows
        selection = selection.intersection(rows.filter(eligible).map(\.id))
      } else if request.action == .check {
        update = status == "available" ? reply.release : nil
      } else if request.action == .install || request.action == .update {
        for row in reply.devices {
          if let i = devices.firstIndex(where: { $0.id == row.id }) { devices[i] = row }
        }
        if status == "restart" { restart = true; update = nil }
      }
    }
  }
}

struct DeskButton: View {
  @EnvironmentObject private var studio: Studio
  @State private var show = false
  var body: some View {
    Button { show = true } label: {
      HStack(spacing: 10) {
        Image(systemName: "laptopcomputer.and.iphone")
        Text(studio.wording("更新与设备", "Updates & devices", "Aggiornamenti e dispositivi"))
          .translating(studio.letterPhase)
        Spacer()
        Image(systemName: "chevron.right").font(.caption.bold())
      }.font(.subheadline.weight(.medium)).padding(.horizontal, 15).frame(minHeight: 42)
        .background(Tone.ink.opacity(0.055), in: Capsule())
    }.sheet(isPresented: $show) { ExhibitDesk().environmentObject(studio) }
  }
}

struct ExhibitDesk: View {
  @EnvironmentObject private var studio: Studio
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduce
  @Environment(\.scenePhase) private var scene
  @StateObject private var desk = DeskSession.shared
  @State private var address = UserDefaults.standard.string(forKey: "tatata.desk.address") ?? DeskRequest.github
  @State private var importing = false
  @State private var editSource = false
  @State private var guide = false
  @State private var pending: DeskRequest?

  private func t(_ zh: String, _ en: String, _ it: String) -> String { studio.wording(zh,en,it) }
  private func copy(_ text: String) -> some View {
    Text(text).translating(studio.letterPhase).fixedSize(horizontal: false, vertical: true)
  }
  private func action(_ text: String, _ symbol: String, primary: Bool = false,
                      _ tap: @escaping () -> Void) -> some View {
    Button(action: tap) {
      HStack(spacing: 7) { Image(systemName: symbol); copy(text) }
        .font(.subheadline.weight(.medium)).padding(.horizontal, 14).frame(minHeight: 38)
        .foregroundStyle(primary ? Tone.paper : Tone.ink)
        .background(primary ? Tone.ink : Tone.ink.opacity(0.06), in: Capsule())
    }
  }
  private func message(_ key: String) -> String {
    if key.hasPrefix("download ") { return message("download") + "  " + key.dropFirst(9) + "%" }
    switch key {
    case "scan": return t("正在识别设备和签名…","Checking devices and signing…","Verifica dispositivi e firme…")
    case "check": return t("正在核对更新…","Checking for updates…","Verifica aggiornamenti…")
    case "ready": return t("已读取设备信息","Devices checked","Dispositivi verificati")
    case "xcode": return t("请安装并启动完整版 Xcode，完成首次设置。","Install and open the full Xcode app to finish setup.","Installa e apri Xcode per completare la configurazione.")
    case "instructions", "account": return t("请在 Xcode 登录并准备 Apple Development 证书，再刷新设备。","Sign in and set up an Apple Development certificate in Xcode, then refresh.","Accedi a Xcode e prepara un certificato Apple Development, poi aggiorna.")
    case "choose": return t("请先选择签名团队。","Choose a signing team.","Scegli un team di firma.")
    case "pair": return t("用数据线连接并解锁设备，点「信任」。","Connect by cable, unlock and tap Trust.","Collega con il cavo, sblocca e tocca Autorizza.")
    case "mode": return t("请在设备上开启开发者模式。","Enable Developer Mode on this device.","Attiva la modalità sviluppatore sul dispositivo.")
    case "connect": return t("请连接并解锁设备，再刷新。","Connect and unlock the device, then refresh.","Collega e sblocca il dispositivo, poi aggiorna.")
    case "unpublished": return t("此地址还没有更新清单。可更换地址或选择离线更新。","No feed at this address yet. Try another source or an offline update.","Indice non ancora pubblicato. Prova un altro indirizzo o l’aggiornamento offline.")
    case "network": return t("没有取得更新清单。请检查网络或确认该地址已发布新格式。","No manifest. Check the network and that the feed has been published.","Indice non disponibile. Controlla la rete e la pubblicazione.")
    case "url": return t("请填写 HTTPS 目录地址，不含密码或参数。","Use an HTTPS folder without credentials or parameters.","Usa una cartella HTTPS senza credenziali o parametri.")
    case "latest": return t("此来源没有更高版本。","No newer version at this source.","Nessuna versione più recente da questa fonte.")
    case "available": return t("发现已签名的更新","Signed update available","Aggiornamento firmato disponibile")
    case "invalid": return t("文件不全或校验未通过，已停止。","Stopped. Missing or unverified files.","Operazione interrotta. File mancanti o non verificati.")
    case "location": return t("请将 Tatata 放入可写的「应用程序」文件夹。","Move Tatata to a writable Applications folder.","Sposta Tatata in una cartella Applicazioni scrivibile.")
    case "download": return t("正在下载","Downloading","Download")
    case "prepare": return t("正在准备并校验文件…","Preparing and verifying files…","Preparazione e verifica dei file…")
    case "signing": return t("正在用本机 Xcode 签名…","Signing with Xcode on this Mac…","Firma con Xcode su questo Mac…")
    case "installing": return t("正在安装，请保持设备连接并解锁…","Installing. Keep the device connected and unlocked…","Installazione. Lascia il dispositivo connesso e sbloccato…")
    case "newer": return t("设备版本更新，已跳过。","Skipped a newer version.","Versione più recente, operazione saltata.")
    case "sign": return t("签名未完成。请检查 Xcode 账号、证书、网络和设备额度。","Signing failed. Check Xcode sign-in, certificates, network and device limits.","Firma non riuscita. Controlla accesso a Xcode, certificati, rete e limiti.")
    case "device": return t("安装未完成。请检查设备解锁状态和剩余空间。","Installation failed. Check device lock and free space.","Installazione non riuscita. Verifica blocco e spazio libero.")
    case "verify": return t("安装后未能核实版本，请刷新。","Version unconfirmed after install. Refresh to check.","Versione non confermata dopo l’installazione. Aggiorna.")
    case "same": return t("已重装，Xcode 沿用原到期日。","Reinstalled. Xcode kept the expiry date.","Reinstallata. Xcode ha mantenuto la stessa scadenza.")
    case "record": return t("已核实安装，本机未能保存到期记录。","Installation verified. Could not save expiry on this Mac.","Installazione verificata. Impossibile salvare la scadenza sul Mac.")
    case "earlier": return t("已重装，签名到期日比原记录早。","Reinstalled with an earlier expiry date.","Reinstallata con scadenza anticipata.")
    case "installed": return t("已安装并核实版本","Installation verified","Installazione verificata")
    case "partial": return t("部分设备未完成，请查看每台设备的提示。","Some devices need attention. See each result.","Controlla i dispositivi con operazioni incomplete.")
    case "done": return t("请查看各设备的安装结果。","See results under each device.","Vedi l’esito per ogni dispositivo.")
    case "restart": return t("Mac 已更新，重新打开以完成切换。","Mac updated. Reopen to finish.","Mac aggiornato. Riapri per completare.")
    case "manual": return t("请退出并重新打开 Tatata。","Quit and reopen Tatata.","Esci e riapri Tatata.")
    case "missing": return t("此构建未包含设备工具，请使用完整 Mac 包。","Use the full Mac release with device tools.","Usa la versione Mac completa con gli strumenti per dispositivi.")
    case "": return ""
    default: return t("未完成，请检查剩余空间后重试。","Check free space and retry.","Controlla lo spazio libero e riprova.")
    }
  }

  private var setup: some View {
    VStack(alignment: .leading, spacing: 10) {
      Button {
        withAnimation(reduce ? .easeInOut(duration: 0.18) : Tone.resize) { guide.toggle() }
      } label: {
        HStack {
          Image(systemName: "list.number")
          copy(t("首次设置", "First-time setup", "Configurazione iniziale"))
          Spacer()
          Image(systemName: guide ? "chevron.up" : "chevron.down")
        }.font(.headline).frame(minHeight: 34).contentShape(Rectangle())
      }
      if guide {
        VStack(alignment: .leading, spacing: 9) {
          copy(t("1   用自己的 Apple 账号登录 Xcode → 设置 → 账户。在管理证书中添加 Apple Development。Tatata 不收集密码。",
                 "1   Sign in with your own Apple Account in Xcode → Settings → Accounts. Add Apple Development in Manage Certificates. Tatata never asks for a password.",
                 "1   Accedi con il tuo Apple Account in Xcode → Settings → Accounts. Aggiungi Apple Development in Manage Certificates. Tatata non chiede la password."))
          HStack {
            action(t("打开 Xcode","Open Xcode","Apri Xcode"),"arrow.up.forward.app") { desk.submit(.init(action: .xcode)) }
            Link(destination: URL(string: "https://apps.apple.com/app/xcode/id497799835")!) {
              copy(t("获取 Xcode","Get Xcode","Scarica Xcode")).underline()
            }
          }
          copy(t("2   用数据线连接，解锁并信任这台 Mac。在设备的「设置 → 隐私与安全性」开启开发者模式，按提示重启并确认。",
                 "2   Connect by cable, unlock and trust this Mac. Enable Developer Mode under Settings → Privacy & Security, restart and confirm.",
                 "2   Collega con il cavo, sblocca e autorizza il Mac. Attiva la modalità sviluppatore in Impostazioni → Privacy e sicurezza, riavvia e conferma."))
          copy(t("3   回到此处刷新，核对团队，点安装。若设备要求信任开发者，请在「通用 → VPN 与设备管理」核对本人账号。",
                 "3   Refresh here, check the team and install. If asked, verify your developer account under General → VPN & Device Management.",
                 "3   Aggiorna qui, verifica il team e installa. Se richiesto, verifica il tuo account in Generali → VPN e gestione dispositivo."))
          Link(destination: URL(string: "https://developer.apple.com/help/account/basics/about-your-developer-account")!) {
            copy(t("Apple 免费账号规则","Apple’s free account limits","Limiti dell’account gratuito Apple")).underline()
          }
        }.lineSpacing(3).transition(.opacity)
      }
    }.font(.subheadline)
  }

  private func countdown(_ row: DeskTarget, expiry: Date) -> some View {
    TimelineView(.periodic(from: .now, by: 1)) { context in
      let left = DeskPolicy.seconds(expiry, now: context.date)
      let locale = Locale(identifier: studio.lang == "zh" ? "zh_CN" : studio.lang == "it" ? "it_IT" : "en_GB")
      let total = expiry.timeIntervalSince(row.issued ?? expiry.addingTimeInterval(-604800))
      let clock = String(format: "%02d:%02d:%02d", left / 3600 % 24, left / 60 % 60, left % 60)
      let days = left / 86400
      VStack(alignment: .leading, spacing: 6) {
        HStack {
          copy(left == 0 ? t("已到期","Expired","Scaduta") :
            "\(days)" + t(" 天 "," d "," g ") + clock).font(.headline.monospacedDigit())
          Spacer()
          copy(row.receipt ? t("上次安装记录","Last installation","Ultima installazione")
               : t("本机描述文件估算","Local profile estimate","Stima dal profilo locale"))
            .font(.caption).opacity(0.75)
        }
        ProgressView(value: min(Double(left) / max(1,total), 1)).tint(left <= 172800 ? .orange : Tone.ink)
        copy(expiry.formatted(.dateTime.year().month().day().hour().minute().locale(locale))).font(.caption.monospacedDigit())
      }
    }
  }

  private func ask(_ r: DeskRequest) {
    if r.action == .update || !r.targets.allSatisfy(\.installed) { pending = r }
    else { desk.submit(r) }
  }
  private func device(_ row: DeskTarget) -> some View {
    let checked = desk.selection.contains(row.id)
    let can = desk.eligible(row)
    return VStack(alignment: .leading, spacing: 12) {
      Button {
        if checked { desk.selection.remove(row.id) } else { desk.selection.insert(row.id) }
      } label: {
        HStack(spacing: 10) {
          Image(systemName: row.kind == "iPad" ? "ipad" : "iphone").font(.title2)
          VStack(alignment: .leading, spacing: 3) {
            Text(row.name).font(.headline)
            if row.installed { Text("\(row.version)  (\(row.build))").font(.caption.monospacedDigit()) }
            else if row.online { copy(t("尚未安装","Not installed","Non installata")).font(.caption) }
          }
          Spacer()
          Image(systemName: checked ? "checkmark.circle.fill" : "circle").font(.title3)
        }.contentShape(Rectangle())
      }.disabled(!can)
      if row.online && !desk.teams.isEmpty && (!row.installed || row.team.isEmpty) {
        HStack {
          copy(t("签名团队","Signing team","Team di firma"))
          ForEach(desk.teams, id: \.self) { team in
            Button {
              guard let i = desk.devices.firstIndex(where: { $0.id == row.id }) else { return }
              desk.devices[i].team = team
              if !row.installed { desk.devices[i].bundle = DeskPolicy.bundle + "." + team }
              desk.devices[i].status = ""
              desk.selection.remove(row.id)
            } label: {
              Text(team).padding(7).background(Tone.ink.opacity(row.team == team ? 0.14 : 0.04), in: Capsule())
            }
          }
        }.font(.caption.monospacedDigit())
      } else if !row.team.isEmpty {
        Text(row.team + "   ·   " + row.bundle).font(.caption2).opacity(0.75).textSelection(.enabled)
      }
      if let expiry = row.expires { countdown(row, expiry: expiry) }
      if !row.status.isEmpty { copy(message(row.status)).font(.subheadline.weight(.medium)) }
      if can {
        let renew = row.build == Int(Release.buildNumber)
        let button = !row.installed ? t("安装 Tatata","Install Tatata","Installa Tatata")
          : renew ? t("一键续签","Renew signing","Rinnova firma") : t("更新至 Mac 版本","Match Mac version","Aggiorna come sul Mac")
        action(button,renew ? "arrow.triangle.2.circlepath" : "arrow.down.to.line",primary: true) {
          ask(.init(action: .install, targets: [row]))
        }.disabled(row.build > (Int(Release.buildNumber) ?? 0))
      }
    }.padding(16).background(Tone.ink.opacity(0.045), in: RoundedRectangle(cornerRadius: 19))
  }

  private var mac: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Mac").font(Tone.title(24))
        Spacer()
        Text("\(Release.versionName)  (\(Release.buildNumber))").font(.subheadline.monospacedDigit())
      }
      HStack(spacing: 8) {
        action(t("检查更新","Check for updates","Cerca aggiornamenti"),"arrow.clockwise", primary: true) {
          guard DeskPolicy.source(address) != nil else { editSource = true; desk.status = "url"; return }
          UserDefaults.standard.set(address, forKey: "tatata.desk.address")
          desk.submit(.init(action: .check,source: address))
        }
        action(t("离线更新","Offline update","Da cartella"),"folder") { importing = true }
        Spacer(minLength: 0)
        Button {
          withAnimation(reduce ? .easeInOut(duration: 0.18) : Tone.resize) { editSource.toggle() }
        } label: {
          Image(systemName: editSource ? "chevron.up.circle.fill" : "slider.horizontal.3")
            .font(.title3).frame(width: 38, height: 38)
        }
        .accessibilityLabel(t("更新来源","Update source","Fonte aggiornamenti"))
        .help(t("更新来源","Update source","Fonte aggiornamenti"))
      }
      if editSource {
        VStack(alignment: .leading, spacing: 9) {
          HStack {
            copy(t("更新地址 · HTTPS","Update address · HTTPS","Indirizzo aggiornamenti · HTTPS"))
            Spacer()
            Button {
              address = DeskRequest.github
              UserDefaults.standard.removeObject(forKey: "tatata.desk.address")
            } label: { copy(t("恢复默认","Reset","Ripristina")).underline() }
          }.font(.caption)
          TextField("", text: $address).textFieldStyle(.plain).autocorrectionDisabled().textInputAutocapitalization(.never)
            .padding(10).background(Tone.ink.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
            .accessibilityLabel(t("更新地址","Update address","Indirizzo aggiornamenti"))
          copy(t("离线时选择同时含有以下两个文件的文件夹。","For offline use, select the folder with both files.","Per l’uso offline scegli la cartella con entrambi i file."))
            .font(.caption)
          Text("Tatata-Update.json  +  Tatata-Mac-preview.zip").font(.caption.monospaced()).textSelection(.enabled)
        }.transition(.opacity)
      }
      if let next = desk.update {
        Text("\(next.version)  (\(next.build))  ·  " + ByteCountFormatter.string(fromByteCount: next.bytes, countStyle: .file))
          .font(.headline)
        action(desk.selected.isEmpty ? t("更新 Mac","Update Mac","Aggiorna Mac")
          : t("更新 Mac 并同步所选设备","Update Mac and selected devices","Aggiorna Mac e dispositivi scelti"),
               "arrow.down.circle", primary: true) {
          ask(.init(action: .update, targets: desk.selected,source: address,folder: desk.folder,expected: next))
        }
        if desk.selected.isEmpty {
          copy(t("勾选下方设备，可在更新 Mac 时一起安装。","Select devices below to install this update on them too.","Seleziona i dispositivi sotto per aggiornarli insieme al Mac.")).font(.caption)
        }
      }
    }.font(.subheadline)
      .onChange(of: address) { _,_ in desk.update = nil; desk.folder = nil; desk.status = "" }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text(t("更新与设备","Updates & devices","Aggiornamenti e dispositivi")).font(Tone.title(25))
          .lineLimit(1).minimumScaleFactor(0.68).translating(studio.letterPhase)
        Spacer()
        LanguageStrip()
        Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 38,height: 38) }
          .keyboardShortcut(.cancelAction).accessibilityLabel(studio.t("close"))
      }
      if desk.busy || (!desk.status.isEmpty && desk.status != "ready") {
        HStack {
          if desk.busy { ProgressView().controlSize(.small) }
          copy(message(desk.busy ? desk.phase : desk.status)).font(.subheadline)
          if desk.restart && !desk.busy {
            action(t("重启 Tatata","Relaunch Tatata","Riavvia Tatata"),"arrow.clockwise") {
              desk.submit(.init(action: .restart))
            }
          }
        }.padding(.vertical, 4)
      }
      PageScroll(margin: 22) {
        VStack(alignment: .leading, spacing: 14) {
          Divider()
          mac
          Divider()
          setup
          copy(t("免费个人团队仅供本人设备测试，描述文件通常 7 天有效。安装和续签由 Xcode 联网管理设备与签名，以实际到期日为准。",
                 "Personal Team is for testing on your own devices only. Profiles usually last 7 days. Xcode manages registration and signing online. Check the actual expiry.",
                 "Il team personale è solo per test sui tuoi dispositivi. I profili durano in genere 7 giorni. Xcode gestisce registrazione e firma online. Verifica la scadenza."))
            .font(.caption).lineSpacing(2).opacity(0.78)
          HStack {
            Text("iPhone  ·  iPad").font(Tone.title(23))
            Spacer()
            action(t("刷新设备","Refresh devices","Aggiorna dispositivi"),"arrow.clockwise") { desk.submit(.init(action: .scan)) }
          }
          ForEach(desk.devices) { row in device(row) }
          if !desk.selected.isEmpty {
            action(t("同步所选设备","Sync selected devices","Sincronizza selezione") + "  (\(desk.selected.count))",
                   "arrow.triangle.2.circlepath",primary: true) { ask(.init(action: .install,targets: desk.selected)) }
          }
        }.padding(.bottom, 22).disabled(desk.busy || desk.restart)
          .animation(reduce ? nil : Tone.resize, value: studio.lang)
      }.scrollIndicators(.hidden)
    }.padding(.horizontal,22).padding(.top,18)
      .frame(maxWidth: 680, maxHeight: .infinity).frame(maxWidth: .infinity)
      .background(Tone.paper.ignoresSafeArea()).foregroundStyle(Tone.ink).tint(Tone.ink)
      .buttonStyle(TouchStyle()).environment(\.colorScheme,.light)
      .onAppear {
        if desk.update == nil && !desk.restart { desk.submit(.init(action: .scan)) }
        if ["xcode","account","instructions","mode","pair"].contains(desk.status) { guide = true }
      }
      .onChange(of: scene) { _,phase in
        if phase == .active && !desk.busy && !importing && pending == nil && desk.update == nil
          && ["xcode","account","instructions","mode","pair"].contains(desk.status) {
          desk.submit(.init(action: .scan))
        }
      }
      .onChange(of: desk.status) { _,status in
        if ["url","unpublished","network","invalid"].contains(status) {
          withAnimation(reduce ? .easeInOut(duration: 0.18) : Tone.resize) { editSource = true }
        }
        if ["xcode","account","pair","mode","sign"].contains(status)
          || desk.devices.contains(where: { ["pair","mode","account","sign"].contains($0.status) }) { guide = true }
      }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.folder]) { result in
        if let folder = try? result.get() { desk.submit(.init(action: .check,folder: folder)) }
      }
      .disabled(pending != nil)
      .accessibilityHidden(pending != nil)
      .overlay {
        if let request = pending {
          ZStack {
            Tone.paper.ignoresSafeArea()
            VStack(alignment: .leading,spacing: 18) {
              if let next = request.expected {
                copy(t("更新 Mac","Update Mac","Aggiorna Mac") + "  ·  " + next.version).font(.headline)
              }
              if !request.targets.isEmpty {
                copy(t("Xcode 将为以下设备管理注册与签名，并安装 Tatata。","Xcode will manage registration and signing and install Tatata on these devices.","Xcode gestirà registrazione e firma e installerà Tatata sui seguenti dispositivi."))
                ForEach(request.targets) { row in Text(row.name + "  ·  " + row.team).font(.subheadline) }
              }
              HStack {
                action(t("取消","Cancel","Annulla"),"xmark") { pending = nil }
                action(t("确认安装","Install","Installa"),"checkmark",primary: true) { pending = nil; desk.submit(request) }
              }
            }.padding(28)
          }
        }
      }
  }
}
#endif
