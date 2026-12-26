import AVFoundation
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    leaveOutOfBackup()
    // (the plans' reminders show while the app is in front, too: flutter_local_notifications)
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// What the app has downloaded and can download again (the recitations and the content kept for «دون اتصال») stays out
  /// of the iPhone's backup, as Apple asks of every app. The reader's own marks, notes and recordings are not in these
  /// two folders and are backed up as before. A folder's mark covers all that is put in it later.
  private func leaveOutOfBackup() {
    guard let own = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) else { return }
    for name in ["recitations", "site"] {
      var folder = own.appendingPathComponent(name, isDirectory: true)
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try? folder.setResourceValues(values)
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // «إبقاء الشاشة مضاءة»: the app asks that the screen stay lit while it is in front of the reader, or lets it
    // go dark as the device is set to.
    let screen = FlutterMethodChannel(name: "mobin.app/screen", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    screen.setMethodCallHandler { call, result in
      if call.method == "awake" {
        UIApplication.shared.isIdleTimerDisabled = (call.arguments as? Bool) ?? false
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    let media = FlutterMethodChannel(name: "mobin.app/media", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    let maker = MediaMaker()
    media.setMethodCallHandler { call, result in maker.handle(call, result) }
  }
}

// The app's own sound files (channel "mobin.app/media"): a recitation session written as it is heard, from the same
// microphone the recitation listens to (16-bit PCM in, an m4a file with AAC out, as the web app's recorder writes);
// and the videos shared (the card as the picture, a recitation or the reader's voice as the sound: an MP4 with H.264
// and AAC, as the web app's mp4Video makes). A video is made away from the app's own thread.
class MediaMaker {
  private var writers: [Int: AacWriter] = [:]
  private var videos: [Int: Mp4Job] = [:]
  private var next = 1

  private func later(_ job: Mp4Job, _ result: @escaping FlutterResult, _ work: @escaping () throws -> Any?) {
    job.queue.async {
      do {
        let r = try work()
        DispatchQueue.main.async { result(r) }
      } catch {
        // (Apple's own number of the failure, and of the one beneath it: its words alone say only «could not be completed»)
        let e = error as NSError
        var said = "\(e.domain) \(e.code) \(e.localizedDescription)"
        if let u = e.userInfo[NSUnderlyingErrorKey] as? NSError { said += " / \(u.domain) \(u.code)" }
        DispatchQueue.main.async { result(FlutterError(code: "media", message: said, details: nil)) }
      }
    }
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let a = call.arguments as? [String: Any] ?? [:]
    do {
      switch call.method {
      case "aacOpen":
        let w = try AacWriter(path: a["path"] as! String, rate: a["rate"] as! Int, bitRate: a["bitRate"] as? Int ?? 96000)
        let id = next
        next += 1
        writers[id] = w
        result(id)
      case "aacWrite":
        if let w = writers[a["id"] as! Int], let d = a["pcm"] as? FlutterStandardTypedData { try w.write(d.data) }
        result(nil)
      case "aacClose":
        let w = writers.removeValue(forKey: a["id"] as! Int)
        result(w?.close() ?? false)
      case "mp4Open":
        let job = try Mp4Job(
          path: a["path"] as! String, w: a["w"] as! Int, h: a["h"] as! Int, fps: a["fps"] as! Int, bitRate: a["bitRate"] as! Int,
          audio: a["audio"] as! String, from: (a["from"] as! NSNumber).int64Value, to: (a["to"] as! NSNumber).int64Value)
        let id = next
        next += 1
        videos[id] = job
        later(job, result) {
          try job.open()
          return id
        }
      case "mp4Frame":
        guard let job = videos[a["id"] as! Int] else { return result(FlutterError(code: "media", message: "no video", details: nil)) }
        let rgba = (a["rgba"] as? FlutterStandardTypedData)?.data
        later(job, result) {
          try job.frame(rgba)
          return nil
        }
      case "mp4Close":
        guard let job = videos.removeValue(forKey: a["id"] as! Int) else { return result(false) }
        let keep = a["keep"] as? Bool ?? true
        later(job, result) { try job.close(keep: keep) }
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "media", message: error.localizedDescription, details: nil))
    }
  }
}

/// PCM (16-bit, one channel) encoded to AAC and kept in an m4a file.
class AacWriter {
  private var file: AVAudioFile?
  private let format: AVAudioFormat
  private var wrote = false

  init(path: String, rate: Int, bitRate: Int) throws {
    format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: Double(rate), channels: 1, interleaved: true)!
    var settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: Double(rate), AVNumberOfChannelsKey: 1]
    // (Apple's encoder refuses a bit rate above what it knows for the sound's own rate, and then no file is made at all:
    // 96 kbit/s was refused for the recitation's 16 kHz, Ahmad's iPhone, 24 Dec 2026. The highest it allows is asked for)
    if let aac = AVAudioFormat(settings: settings), let rates = AVAudioConverter(from: format, to: aac)?.applicableEncodeBitRates,
      let best = rates.map({ $0.intValue }).filter({ $0 > 0 && $0 <= bitRate }).max()
    {
      settings[AVEncoderBitRateKey] = best
    }
    file = try AVAudioFile(forWriting: URL(fileURLWithPath: path), settings: settings, commonFormat: .pcmFormatInt16, interleaved: true)
  }

  func write(_ data: Data) throws {
    let n = data.count / 2
    guard n > 0, let file = file, let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)) else { return }
    buf.frameLength = AVAudioFrameCount(n)
    data.withUnsafeBytes { raw in
      if let src = raw.baseAddress { memcpy(buf.int16ChannelData![0], src, n * 2) }
    }
    try file.write(from: buf)
    wrote = true
  }

  func close() -> Bool {
    file = nil  // (the file is finished as it is let go)
    return wrote
  }
}

struct MediaFailure: LocalizedError {
  let errorDescription: String?
  init(_ s: String) { errorDescription = s }
}

/// A video: pictures in (RGBA, w by h, fps a second; none: the same picture again), the sound of a file or an address
/// from one moment to another (thousandths of a second); out an MP4. The sound and the pictures are each written to a file
/// of their own, then put together as they are. In one writer each waits for the other to come level with it, and on
/// Ahmad's iPhone the pictures were kept waiting for good (24 Dec 2026: stopped at 1%; no Mac or simulator showed it).
class Mp4Job {
  let queue = DispatchQueue(label: "mobin.app.mp4")
  private let writer: AVAssetWriter
  private let vIn: AVAssetWriterInput
  private let adaptor: AVAssetWriterInputPixelBufferAdaptor
  private let w: Int, h: Int, fps: Int32
  private let audio: String, from: Int64, to: Int64
  private let out: URL, pictures: URL, sound: URL
  private var frames: Int64 = 0
  private var last: CVPixelBuffer?

  init(path: String, w: Int, h: Int, fps: Int, bitRate: Int, audio: String, from: Int64, to: Int64) throws {
    self.w = w
    self.h = h
    self.fps = Int32(fps)
    self.audio = audio
    self.from = from
    self.to = to
    out = URL(fileURLWithPath: path)
    pictures = URL(fileURLWithPath: path + ".pictures.mp4")
    sound = URL(fileURLWithPath: path + ".sound.m4a")
    for f in [out, pictures, sound] { try? FileManager.default.removeItem(at: f) }
    try FileManager.default.createDirectory(at: out.deletingLastPathComponent(), withIntermediateDirectories: true)
    writer = try AVAssetWriter(outputURL: pictures, fileType: .mp4)
    vIn = AVAssetWriterInput(mediaType: .video, outputSettings: [
      AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h,
      AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: bitRate, AVVideoMaxKeyFrameIntervalKey: fps * 2],
    ])
    vIn.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: vIn, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h,
    ])
    writer.add(vIn)
  }

  // a file on the device: an address is fetched first (the writer reads only files)
  private func local() throws -> (URL, Bool) {
    guard audio.hasPrefix("http"), let src = URL(string: audio) else { return (URL(fileURLWithPath: audio), false) }
    let dest = FileManager.default.temporaryDirectory.appendingPathComponent("rv-\(UUID().uuidString).\(src.pathExtension.isEmpty ? "mp3" : src.pathExtension)")
    let done = DispatchSemaphore(value: 0)
    var failed: Error?
    URLSession.shared.downloadTask(with: src) { tmp, _, e in
      if let tmp = tmp {
        do { try FileManager.default.moveItem(at: tmp, to: dest) } catch { failed = error }
      } else {
        failed = e ?? MediaFailure("no sound")
      }
      done.signal()
    }.resume()
    done.wait()
    if let e = failed { throw e }
    return (dest, true)
  }

  func open() throws {
    do { try writeSound() } catch {
      try? FileManager.default.removeItem(at: sound)
      throw error
    }
    guard writer.startWriting() else { throw writer.error ?? MediaFailure("writer") }
    writer.startSession(atSourceTime: .zero)
  }

  // the sound from [from] to [to], as AAC in a file of its own
  private func writeSound() throws {
    let (url, fetched) = try local()
    defer { if fetched { try? FileManager.default.removeItem(at: url) } }
    let asset = AVURLAsset(url: url)
    guard let track = asset.tracks(withMediaType: .audio).first else { throw MediaFailure("no sound") }
    let reader = try AVAssetReader(asset: asset)
    reader.timeRange = CMTimeRange(start: CMTime(value: from, timescale: 1000), end: CMTime(value: to, timescale: 1000))
    let pcm = AVAssetReaderTrackOutput(track: track, outputSettings: [
      AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
    ])
    reader.add(pcm)
    guard reader.startReading() else { throw reader.error ?? MediaFailure("no sound") }
    guard let first = pcm.copyNextSampleBuffer() else { throw reader.error ?? MediaFailure("no sound") }
    var rate = 44100.0, chans = 2
    if let fd = CMSampleBufferGetFormatDescription(first), let d = CMAudioFormatDescriptionGetStreamBasicDescription(fd)?.pointee {
      rate = d.mSampleRate
      chans = Int(d.mChannelsPerFrame)
    }
    let w = try AVAssetWriter(outputURL: sound, fileType: .m4a)
    let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
      AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate, AVNumberOfChannelsKey: chans, AVEncoderBitRateKey: 128000,
    ])
    a.expectsMediaDataInRealTime = false
    w.add(a)
    guard w.startWriting() else { throw w.error ?? MediaFailure("sound writer") }
    w.startSession(atSourceTime: CMTime(value: from, timescale: 1000))
    var piece: CMSampleBuffer? = first
    while let sb = piece {
      try ready(a, w, "sound")
      guard a.append(sb) else { throw w.error ?? MediaFailure("sound") }
      piece = pcm.copyNextSampleBuffer()
    }
    if reader.status == .failed { throw reader.error ?? MediaFailure("no sound") }
    a.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    w.finishWriting { done.signal() }
    done.wait()
    guard w.status == .completed else { throw w.error ?? MediaFailure("sound file") }
  }

  // until the writer takes more (at most 20 seconds)
  private func ready(_ input: AVAssetWriterInput, _ w: AVAssetWriter, _ what: String) throws {
    var waited = 0
    while !input.isReadyForMoreMediaData {
      if w.status != .writing || waited > 4000 { throw w.error ?? MediaFailure("\(what) waits") }
      Thread.sleep(forTimeInterval: 0.005)
      waited += 1
    }
  }

  private func picture(_ d: Data) throws -> CVPixelBuffer {
    guard d.count >= w * h * 4 else { throw MediaFailure("frame size") }
    var pb: CVPixelBuffer?
    if let pool = adaptor.pixelBufferPool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb) }
    if pb == nil { CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_32BGRA, nil, &pb) }
    guard let out = pb else { throw MediaFailure("picture") }
    CVPixelBufferLockBaseAddress(out, [])
    defer { CVPixelBufferUnlockBaseAddress(out, []) }
    let row = CVPixelBufferGetBytesPerRow(out)
    let dst = CVPixelBufferGetBaseAddress(out)!.assumingMemoryBound(to: UInt8.self)
    d.withUnsafeBytes { raw in
      let src = raw.bindMemory(to: UInt8.self).baseAddress!
      for y in 0..<h {
        let s = src + y * w * 4
        let o = dst + y * row
        for x in 0..<w {
          o[x * 4] = s[x * 4 + 2]
          o[x * 4 + 1] = s[x * 4 + 1]
          o[x * 4 + 2] = s[x * 4]
          o[x * 4 + 3] = 255
        }
      }
    }
    return out
  }

  func frame(_ rgba: Data?) throws {
    if let d = rgba { last = try picture(d) }
    guard let pb = last else { throw MediaFailure("no picture") }
    let t = CMTime(value: frames, timescale: fps)
    try ready(vIn, writer, "picture \(frames)")
    guard adaptor.append(pb, withPresentationTime: t) else { throw writer.error ?? MediaFailure("writer") }
    frames += 1
  }

  func close(keep: Bool) throws -> Bool {
    defer { for f in [pictures, sound] { try? FileManager.default.removeItem(at: f) } }
    if !keep || writer.status != .writing {
      writer.cancelWriting()
      return false
    }
    vIn.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed else { throw writer.error ?? MediaFailure("pictures file") }

    // the two put together as they are, nothing encoded again
    let both = AVMutableComposition()
    for (url, kind) in [(pictures, AVMediaType.video), (sound, AVMediaType.audio)] {
      let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
      guard let t = asset.tracks(withMediaType: kind).first,
        let into = both.addMutableTrack(withMediaType: kind, preferredTrackID: kCMPersistentTrackID_Invalid)
      else { throw MediaFailure("joining \(kind.rawValue)") }
      try into.insertTimeRange(t.timeRange, of: t, at: .zero)
    }
    guard let join = AVAssetExportSession(asset: both, presetName: AVAssetExportPresetPassthrough) else { throw MediaFailure("joining") }
    join.outputURL = out
    join.outputFileType = .mp4
    join.shouldOptimizeForNetworkUse = true  // (its index at the front)
    join.exportAsynchronously { done.signal() }
    done.wait()
    guard join.status == .completed else { throw join.error ?? MediaFailure("joining") }
    return true
  }
}
