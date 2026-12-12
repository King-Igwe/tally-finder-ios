import AVFoundation
import Flutter
import ImageIO
import PDFKit
import Photos
import UIKit
import UniformTypeIdentifiers
import Vision

// The few things only iOS itself can do for Tally Finder:
//  - pick a folder in Files and keep the right to look in it,
//  - read the words in a PDF,
//  - say how full the device is,
//  - look at a photo with Apple's Vision: faces (eyes open?), words, and what it shows,
//  - make a smaller copy of a video or photo (the original is never touched here).
// Everything runs on the device. Nothing is sent anywhere.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pendingPick: FlutterResult?
  private var openFolders: [String: URL] = [:]
  private let bookmarksKey = "tally.folder.bookmarks"
  private let work = DispatchQueue(label: "tally.vision", qos: .userInitiated)
  private var export: AVAssetExportSession?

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
    case "shrinkVideo":
      guard let a = call.arguments as? [String: Any] else { return result(["error": "Nothing to shrink."]) }
      shrinkVideo(a, result)
    case "shrinkPhoto":
      guard let a = call.arguments as? [String: Any] else { return result(["error": "Nothing to shrink."]) }
      shrinkPhoto(a, result)
    case "shrinkProgress":
      result(Double(export?.progress ?? -1))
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

  // MARK: Smaller copies

  private func done(_ result: @escaping FlutterResult, _ value: [String: Any]) {
    DispatchQueue.main.async { result(value) }
  }

  private func asset(_ a: [String: Any]) -> PHAsset? {
    guard let id = a["id"] as? String else { return nil }
    return PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
  }

  /// Saves the file as a new item in Photos with the original's date, place and favourite mark.
  private func save(_ file: URL, as type: PHAssetResourceType, like original: PHAsset, bytes: Int, _ result: @escaping FlutterResult) {
    var newId = ""
    PHPhotoLibrary.shared().performChanges({
      let request = PHAssetCreationRequest.forAsset()
      let options = PHAssetResourceCreationOptions()
      options.shouldMoveFile = true
      request.addResource(with: type, fileURL: file, options: options)
      request.creationDate = original.creationDate
      request.location = original.location
      request.isFavorite = original.isFavorite
      newId = request.placeholderForCreatedAsset?.localIdentifier ?? ""
    }) { ok, error in
      try? FileManager.default.removeItem(at: file)
      if ok {
        self.done(result, ["id": newId, "bytes": bytes])
      } else {
        self.done(result, ["error": error?.localizedDescription ?? "Could not save the smaller copy."])
      }
    }
  }

  /// A smaller copy of a video. size: "1080", "720", or "same" (cut only, picture untouched).
  /// start/end in seconds keep only that part. If the copy would not be clearly smaller, nothing is saved.
  private func shrinkVideo(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard let original = asset(a) else { return done(result, ["error": "That video is no longer there."]) }
    let size = a["size"] as? String ?? "1080"
    let before = (a["bytes"] as? NSNumber)?.intValue ?? 0
    let start = (a["start"] as? NSNumber)?.doubleValue
    let end = (a["end"] as? NSNumber)?.doubleValue
    let trimmed = start != nil && end != nil && end! > start!
    let options = PHVideoRequestOptions()
    options.isNetworkAccessAllowed = true
    options.deliveryMode = .highQualityFormat
    options.version = .current
    PHImageManager.default().requestAVAsset(forVideo: original, options: options) { av, _, _ in
      guard let av = av else { return self.done(result, ["error": "Could not open the video. It may still be in iCloud."]) }
      let preset: String
      switch size {
      case "same": preset = AVAssetExportPresetPassthrough
      case "720": preset = AVAssetExportPreset1280x720
      default: preset = AVAssetExportPresetHEVC1920x1080
      }
      guard let session = AVAssetExportSession(asset: av, presetName: preset) else {
        return self.done(result, ["error": "This video cannot be shrunk on this device."])
      }
      let out = FileManager.default.temporaryDirectory.appendingPathComponent("tally-\(UUID().uuidString).mov")
      session.outputURL = out
      session.outputFileType = .mov
      session.shouldOptimizeForNetworkUse = true
      if trimmed {
        session.timeRange = CMTimeRange(
          start: CMTime(seconds: start!, preferredTimescale: 600),
          end: CMTime(seconds: end!, preferredTimescale: 600))
      }
      DispatchQueue.main.async { self.export = session }
      session.exportAsynchronously {
        DispatchQueue.main.async { self.export = nil }
        guard session.status == .completed else {
          try? FileManager.default.removeItem(at: out)
          return self.done(result, ["error": session.error?.localizedDescription ?? "The video could not be shrunk."])
        }
        let bytes = (try? out.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if !trimmed && before > 0 && Double(bytes) > Double(before) * 0.85 {
          try? FileManager.default.removeItem(at: out)
          return self.done(result, ["skipped": true, "bytes": bytes])
        }
        self.save(out, as: .video, like: original, bytes: bytes, result)
      }
    }
  }

  /// A lighter copy of a photo, saved as HEIC. maxSide caps the longer edge in pixels (0 = keep the size).
  private func shrinkPhoto(_ a: [String: Any], _ result: @escaping FlutterResult) {
    guard let original = asset(a) else { return done(result, ["error": "That photo is no longer there."]) }
    if original.mediaSubtypes.contains(.photoLive) {
      return done(result, ["error": "Live Photo: left as it is, so the moving part is not lost."])
    }
    let maxSide = (a["maxSide"] as? NSNumber)?.intValue ?? 0
    let quality = (a["quality"] as? NSNumber)?.doubleValue ?? 0.6
    let before = (a["bytes"] as? NSNumber)?.intValue ?? 0
    let options = PHImageRequestOptions()
    options.isNetworkAccessAllowed = true
    options.deliveryMode = .highQualityFormat
    options.version = .current
    PHImageManager.default().requestImageDataAndOrientation(for: original, options: options) { data, _, _, _ in
      guard let data = data else { return self.done(result, ["error": "Could not open the photo. It may still be in iCloud."]) }
      self.work.async {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
          return self.done(result, ["error": "This photo cannot be read."])
        }
        let full = max(original.pixelWidth, original.pixelHeight)
        let side = maxSide > 0 ? min(maxSide, full) : full
        let make: [CFString: Any] = [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: max(side, 16),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, make as CFDictionary) else {
          return self.done(result, ["error": "This photo cannot be read."])
        }
        var props = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]) ?? [:]
        props[kCGImagePropertyOrientation] = 1  // already turned the right way up above
        props.removeValue(forKey: kCGImagePropertyPixelWidth)
        props.removeValue(forKey: kCGImagePropertyPixelHeight)
        props[kCGImageDestinationLossyCompressionQuality] = quality
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("tally-\(UUID().uuidString).heic")
        guard let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.heic.identifier as CFString, 1, nil) else {
          return self.done(result, ["error": "This device cannot save lighter photos."])
        }
        CGImageDestinationAddImage(dest, image, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else {
          try? FileManager.default.removeItem(at: out)
          return self.done(result, ["error": "The lighter photo could not be made."])
        }
        let bytes = (try? out.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if before > 0 && Double(bytes) > Double(before) * 0.85 {
          try? FileManager.default.removeItem(at: out)
          return self.done(result, ["skipped": true, "bytes": bytes])
        }
        self.save(out, as: .photo, like: original, bytes: bytes, result)
      }
    }
  }
}
