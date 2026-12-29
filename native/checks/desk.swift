import Foundation

@main struct DeskCheck {
  static func main() throws {
    let now = Date(timeIntervalSinceReferenceDate: 700_000_000)
    for value in [-10, 0, 1, 3599, 86400, 604800, 31536000] {
      precondition(DeskPolicy.seconds(now.addingTimeInterval(Double(value)), now: now) == max(0,value))
    }
    for source in ["http://example.test/one", "file:///tmp/test", "https://a:b@example.test/",
                   "https://host/path?token=test", "https://example.test/#other", ""] {
      precondition(DeskPolicy.source(source) == nil)
    }
    let full = "https://example.test/tatata/Tatata-Update.json"
    precondition(DeskPolicy.source("https://example.test/tatata")?.absoluteString == full)
    precondition(DeskPolicy.source(full)?.absoluteString == full)
    let team = "ABCDEF1234"
    precondition(DeskPolicy.valid(DeskPolicy.bundle, for: team))
    precondition(DeskPolicy.valid(DeskPolicy.bundle + "." + team, for: team))
    precondition(!DeskPolicy.valid(DeskPolicy.bundle + ".DIFFERENT1", for: team))
    precondition(!DeskPolicy.valid("com.example.Test", for: team))
    precondition(!DeskPolicy.valid(DeskPolicy.bundle, for: ""))
    let apps = [["bundleIdentifier": DeskPolicy.bundle, "bundleVersion": "91"],
                ["bundleIdentifier": DeskPolicy.bundle + "." + team, "bundleVersion": "92"]]
    precondition(DeskPolicy.choose(apps, kind: "iPad")?["bundleVersion"] as? String == "91")
    precondition(DeskPolicy.choose(apps, kind: "iPhone")?["bundleVersion"] as? String == "92")
    let older = apps + [["bundleIdentifier": DeskPolicy.bundle, "bundleVersion": "93"]]
    precondition(DeskPolicy.choose(older, kind: "iPhone")?["bundleVersion"] as? String == "92")
    var phone = DeskTarget(id:"TEST",name:"Test",kind:"iPhone",team:team,bundle:DeskPolicy.bundle)
    phone.expires = now
    let original = DeskRequest(action:.install, targets:[phone])
    let data = try JSONEncoder().encode(original)
    let record = try JSONDecoder().decode(DeskRequest.self, from: data)
    precondition(record.targets.first?.expires == now && record.action == .install)
    phone.receipt = true
    phone.installed = true
    phone.build = 92
    phone.online = true
    let offline = DeskReceipts.merge([], records: [phone])
    precondition(offline.count == 1 && !offline[0].online && offline[0].expires == now)
    var live = phone
    live.receipt = false
    live.expires = nil
    precondition(DeskReceipts.merge([live], records: [phone])[0].expires == now)
    live.team = "DIFFERENT1"
    precondition(DeskReceipts.merge([live], records: [phone])[0].expires == nil)
    live.team = team
    live.build += 1
    precondition(!DeskReceipts.merge([live], records: [phone])[0].receipt)
    precondition(DeskPolicy.installedStatus(previous: now, expiry: now, renewal: true) == "same")
    precondition(DeskPolicy.installedStatus(previous: now, expiry: now.addingTimeInterval(-1), renewal: true) == "earlier")
    precondition(DeskPolicy.installedStatus(previous: now, expiry: now.addingTimeInterval(1), renewal: true) == "installed")
    print("Signing scope, countdown, receipt matching, renewal and update URLs checked")
  }
}
