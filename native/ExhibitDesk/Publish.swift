import CryptoKit
import Foundation

// This tool is used only while publishing. Its private key never goes into either app or archive.
@main struct Publisher {
  static func main() throws {
    let fm = FileManager.default
    let args = CommandLine.arguments
    let dir = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask,
                         appropriateFor: nil, create: true).appendingPathComponent("Tatata Publisher")
    try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let location = dir.appendingPathComponent("updates.ed25519")
    if !fm.fileExists(atPath: location.path) {
      let secret = Curve25519.Signing.PrivateKey().rawRepresentation
      let fd = open(location.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
      guard fd >= 0 else { throw CocoaError(.fileWriteUnknown) }
      let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
      try file.write(contentsOf: secret)
      try file.close()
    }
    let key = try Curve25519.Signing.PrivateKey(rawRepresentation: Data(contentsOf: location))
    let out = URL(fileURLWithPath: args[1])
    if args.count == 2 {
      try key.publicKey.rawRepresentation.write(to: out, options: .atomic)
    } else {
      let message = try Data(contentsOf: URL(fileURLWithPath: args[2]))
      let signature = try key.signature(for: message)
      let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation:
        Data(contentsOf: URL(fileURLWithPath: args[3])))
      guard publicKey.isValidSignature(signature, for: message) else { throw CocoaError(.fileReadCorruptFile) }
      let doc = ["manifest": message.base64EncodedString(), "signature": signature.base64EncodedString()]
      try JSONEncoder().encode(doc).write(to: out, options: .atomic)
    }
  }
}
