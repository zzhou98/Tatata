import Foundation
import CryptoKit

// The feed supplies data only. Both filenames, the application and the trust key are local constants.
final class Transfer: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
  let limit: Int64
  let file = work.appending(path: UUID().uuidString)
  let done = DispatchSemaphore(value: 0)
  var received = false
  var missingIndex = false
  init(_ limit: Int64) { self.limit = limit }

  func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                  newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
    completionHandler(request.url?.scheme == "https" ? request : nil)
  }
  func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                  totalBytesWritten total: Int64, totalBytesExpectedToWrite expected: Int64) {
    if total > limit || expected > limit { downloadTask.cancel() }
    if limit > 65536 { progress("download " + String(min(100, 100 * total / limit))) }
  }
  func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
    if limit == 65536 && (downloadTask.response as? HTTPURLResponse)?.statusCode == 404 { missingIndex = true }
    guard let response = downloadTask.response as? HTTPURLResponse, response.statusCode == 200,
          response.url?.scheme == "https" else { return }
    do { try fm.moveItem(at: location, to: file); received = true } catch {}
  }
  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) { done.signal() }

  func get(_ url: URL) throws -> URL {
    let source: URL
    if url.isFileURL {
      source = url
    } else {
      let config = URLSessionConfiguration.ephemeral
      config.timeoutIntervalForResource = limit <= 65536 ? 45 : 1800
      config.urlCache = nil
      let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
      defer { session.invalidateAndCancel() }
      session.downloadTask(with: url).resume()
      guard done.wait(timeout: .now() + config.timeoutIntervalForResource + 10) == .success
      else { throw Failure("network") }
      guard received else { throw Failure(missingIndex ? "unpublished" : "network") }
      source = file
    }
    guard let meta = try? source.resourceValues(forKeys: [.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]),
          meta.isRegularFile == true, meta.isSymbolicLink != true, let size = meta.fileSize,
          size > 0, size <= limit else { throw Failure("invalid") }
    return source
  }
}

struct Update {
  let index: URL
  let release: DeskRelease
  let key: Data

  init(_ request: DeskRequest) throws {
    if let folder = request.folder, folder.isFileURL {
      index = folder.appending(path: "Tatata-Update.json")
    } else if let url = DeskPolicy.source(request.source) { index = url }
    else { throw Failure("url") }
    let file = try Transfer(65536).get(index)
    let data = try Data(contentsOf: file)
    key = try Data(contentsOf: resources.appending(path: "Tatata-Publisher.pub"))
    let pub = try Curve25519.Signing.PublicKey(rawRepresentation: key)
    guard let envelope = try? JSONDecoder().decode([String:String].self, from: data),
          let body = Data(base64Encoded: envelope["manifest"] ?? ""),
          let sig = Data(base64Encoded: envelope["signature"] ?? ""),
          pub.isValidSignature(sig, for: body),
          let entry = try? JSONDecoder().decode(DeskRelease.self, from: body), entry.build > 0,
          entry.bytes > 0, entry.bytes <= 4294967296, entry.sha256.count == 64 else { throw Failure("invalid") }
    release = entry
  }

  func verify(_ bundle: URL) throws {
    guard try current(bundle) == (release.version, release.build),
          try Data(contentsOf: bundle.appending(path: "Contents/Resources/Tatata-Publisher.pub")) == key,
          fm.isExecutableFile(atPath: bundle.appending(path: "Contents/MacOS/TatataDesk").path),
          try bundle.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true
    else { throw Failure("invalid") }
    try run("codesign", ["--verify","--strict","--deep",bundle.path], "invalid")
  }

  func apply(_ request: DeskRequest) throws -> DeskReply {
    guard release == request.expected, release.build > (try current(app)).1 else { throw Failure("invalid") }
    let parent = app.deletingLastPathComponent()
    let allowed = [URL(filePath: "/Applications"),fm.homeDirectoryForCurrentUser.appending(path: "Applications")]
    guard app.lastPathComponent == "Tatata.app", allowed.contains(where: { $0.path == parent.path }),
          fm.isWritableFile(atPath: parent.path), try app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true
    else { throw Failure("location") }
    progress("download")
    let archive = try Transfer(release.bytes).get(index.deletingLastPathComponent().appendingPathComponent("Tatata-Mac-preview.zip"))
    // Keep an immutable private copy of removable media between hashing and extraction.
    let zip = work.appending(path: "mac.zip")
    if index.isFileURL { try fm.copyItem(at: archive, to: zip) } else { try fm.moveItem(at: archive, to: zip) }
    progress("prepare")
    let file = try FileHandle(forReadingFrom: zip)
    defer { try? file.close() }
    var digest = SHA256(), size: Int64 = 0
    while let chunk = try file.read(upToCount: 1048576), !chunk.isEmpty {
      digest.update(data: chunk)
      size += Int64(chunk.count)
    }
    guard size == release.bytes, digest.finalize().map({ String(format: "%02x", $0) }).joined() == release.sha256
    else { throw Failure("invalid") }
    let stage = parent.appending(path: ".Tatata-" + UUID().uuidString)
    try fm.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    var preserve = false
    defer { if !preserve { try? fm.removeItem(at: stage) } }
    try run("ditto", ["-x","-k",zip.path,stage.path], "invalid", timeout: 240)
    let next = stage.appending(path: "Tatata.app")
    try verify(next)
    guard release.build > (try current(app)).1, renamex_np(next.path, app.path, UInt32(RENAME_SWAP)) == 0
    else { throw Failure("location") }
    do { try verify(app) } catch {
      preserve = renamex_np(next.path, app.path, UInt32(RENAME_SWAP)) != 0
      throw error
    }
    let results: [DeskTarget]
    do { results = try install(request.targets, from: app) }
    catch {
      results = request.targets.map { var row = $0; row.status = (error as? Failure)?.key ?? "device"; return row }
    }
    return DeskReply(status: "restart", devices: results, release: release)
  }
}
