import Flutter
import PDFKit
import UIKit
import UniformTypeIdentifiers
import Vision

// The few things only iOS itself can do for Tally Finder:
//  - pick a folder in Files and keep the right to look in it,
//  - read the words in a PDF,
//  - say how full the device is,
//  - look at a photo with Apple's Vision: faces (eyes open?), words, and what it shows.
// Everything runs on the device. Nothing is sent anywhere.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pendingPick: FlutterResult?
  private var openFolders: [String: URL] = [:]
  private let bookmarksKey = "tally.folder.bookmarks"
  private let work = DispatchQueue(label: "tally.vision", qos: .userInitiated)

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "tally/native",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "pickFolder":
      pickFolder(result)
    case "folders":
      result(restoreFolders())
    case "forget":
      if let path = call.arguments as? String { forget(path) }
      result(nil)
    case "storage":
      result(storage())
    case "pdfText":
      guard let path = call.arguments as? String else { return result("") }
      work.async {
        let text = self.pdfText(path)
        DispatchQueue.main.async { result(text) }
      }
    case "faces":
      guard let data = (call.arguments as? FlutterStandardTypedData)?.data else { return result(nil) }
      work.async {
        let found = self.faces(data)
        DispatchQueue.main.async { result(found) }
      }
    case "read":
      guard let data = (call.arguments as? FlutterStandardTypedData)?.data else { return result(nil) }
      work.async {
        let found = self.read(data)
        DispatchQueue.main.async { result(found) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: Folders

  private func topController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    let window = scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first
    var top = window?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }

  private func pickFolder(_ result: @escaping FlutterResult) {
    guard pendingPick == nil, let top = topController() else { return result(nil) }
    pendingPick = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder])
    picker.delegate = self
    picker.allowsMultipleSelection = false
    top.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let result = pendingPick
    pendingPick = nil
    guard let url = urls.first, url.startAccessingSecurityScopedResource() else {
      result?(nil)
      return
    }
    openFolders[url.path] = url
    if let mark = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
      var all = UserDefaults.standard.array(forKey: bookmarksKey) as? [Data] ?? []
      all.append(mark)
      UserDefaults.standard.set(all, forKey: bookmarksKey)
    }
    result?(url.path)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingPick?(nil)
    pendingPick = nil
  }

  private func restoreFolders() -> [String] {
    let marks = UserDefaults.standard.array(forKey: bookmarksKey) as? [Data] ?? []
    var kept: [Data] = []
    var paths: [String] = []
    for mark in marks {
      var stale = false
      guard let url = try? URL(resolvingBookmarkData: mark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { continue }
      if paths.contains(url.path) { continue }
      if openFolders[url.path] == nil {
        guard url.startAccessingSecurityScopedResource() else { continue }
        openFolders[url.path] = url
      }
      var fresh = mark
      if stale, let again = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
        fresh = again
      }
      kept.append(fresh)
      paths.append(url.path)
    }
    UserDefaults.standard.set(kept, forKey: bookmarksKey)
    return paths
  }

  private func forget(_ path: String) {
    if let url = openFolders.removeValue(forKey: path) {
      url.stopAccessingSecurityScopedResource()
    }
    let marks = UserDefaults.standard.array(forKey: bookmarksKey) as? [Data] ?? []
    let kept = marks.filter { mark in
      var stale = false
      guard let url = try? URL(resolvingBookmarkData: mark, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else { return false }
      return url.path != path
    }
    UserDefaults.standard.set(kept, forKey: bookmarksKey)
  }

  // MARK: Storage and PDFs

  private func storage() -> [String: Any]? {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    guard let v = try? home.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]),
      let total = v.volumeTotalCapacity
    else { return nil }
    let free: Int64 = v.volumeAvailableCapacityForImportantUsage ?? 0
    return ["total": NSNumber(value: Int64(total)), "free": NSNumber(value: free)]
  }

  private func pdfText(_ path: String) -> String {
    guard let doc = PDFDocument(url: URL(fileURLWithPath: path)) else { return "" }
    var text = ""
    for i in 0..<min(doc.pageCount, 150) {
      if let page = doc.page(at: i), let s = page.string {
        text += s
        text += "\n"
      }
      if text.count > 200_000 { break }
    }
    return text
  }

  // MARK: Vision

  private func openness(_ eye: VNFaceLandmarkRegion2D?, _ size: CGSize) -> Double? {
    guard let eye = eye else { return nil }
    let points = eye.pointsInImage(imageSize: size)
    guard points.count >= 4 else { return nil }
    let xs = points.map { $0.x }
    let ys = points.map { $0.y }
    let w = (xs.max() ?? 0) - (xs.min() ?? 0)
    let h = (ys.max() ?? 0) - (ys.min() ?? 0)
    return w > 0 ? Double(h / w) : nil
  }

  /// count = faces found; eyes = how open the most closed eye is (height / width); quality = Apple's 0...1 face score.
  private func faces(_ data: Data) -> [String: Any]? {
    guard let image = UIImage(data: data), let cg = image.cgImage else { return nil }
    let size = CGSize(width: cg.width, height: cg.height)
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    let landmarks = VNDetectFaceLandmarksRequest()
    let quality = VNDetectFaceCaptureQualityRequest()
    do {
      try handler.perform([landmarks, quality])
    } catch {
      do { try handler.perform([landmarks]) } catch { return nil }
    }
    let found: [VNFaceObservation] = landmarks.results ?? []
    var eyes = 1.0
    var measured = 0
    for face in found {
      // Tiny faces in the background are too small to judge.
      if face.boundingBox.width < 0.05 { continue }
      let l = openness(face.landmarks?.leftEye, size)
      let r = openness(face.landmarks?.rightEye, size)
      if let l = l, let r = r {
        eyes = min(eyes, (l + r) / 2)
        measured += 1
      }
    }
    let graded: [VNFaceObservation] = quality.results ?? []
    let scores: [Float] = graded.compactMap { $0.faceCaptureQuality }
    let score = scores.isEmpty ? 0.0 : Double(scores.reduce(0, +)) / Double(scores.count)
    return ["count": measured, "eyes": measured == 0 ? 1.0 : eyes, "quality": score]
  }

  /// The words in a photo and what it shows.
  private func read(_ data: Data) -> [String: Any]? {
    guard let image = UIImage(data: data), let cg = image.cgImage else { return nil }
    let handler = VNImageRequestHandler(cgImage: cg, options: [:])
    let words = VNRecognizeTextRequest()
    words.recognitionLevel = .accurate
    words.usesLanguageCorrection = true
    words.recognitionLanguages = ["en-GB", "fr-FR"]
    let shows = VNClassifyImageRequest()
    do {
      try handler.perform([words, shows])
    } catch {
      do { try handler.perform([words]) } catch { return nil }
    }
    let seen: [VNRecognizedTextObservation] = words.results ?? []
    let lines: [String] = seen.compactMap { $0.topCandidates(1).first?.string }
    var text = lines.joined(separator: " ")
    if text.count > 800 { text = String(text.prefix(800)) }
    let kinds: [VNClassificationObservation] = shows.results ?? []
    let labels: [String] = kinds
      .filter { $0.confidence >= 0.35 }
      .prefix(12)
      .map { $0.identifier.replacingOccurrences(of: "_", with: " ").lowercased() }
    return ["text": text, "labels": labels]
  }
}
