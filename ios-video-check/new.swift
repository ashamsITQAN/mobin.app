import AVFoundation
struct MediaFailure: LocalizedError {
  let errorDescription: String?
  init(_ s: String) { errorDescription = s }
}

/// A video: pictures in (RGBA, w by h, fps a second; none: the same picture again), the sound of a file or an address
/// from one moment to another (thousandths of a second); out an MP4. The sound is read and cut first, then handed to
/// the writer beside the pictures as they come.
class Mp4Job {
  let queue = DispatchQueue(label: "mobin.app.mp4")
  private let writer: AVAssetWriter
  private let vIn: AVAssetWriterInput
  private var aIn: AVAssetWriterInput?
  private let adaptor: AVAssetWriterInputPixelBufferAdaptor
  private let w: Int, h: Int, fps: Int32
  private let audio: String, from: Int64, to: Int64
  private var frames: Int64 = 0
  private var last: CVPixelBuffer?
  private var sound: [CMSampleBuffer] = []
  private var at = 0
  private var fed = false

  init(path: String, w: Int, h: Int, fps: Int, bitRate: Int, audio: String, from: Int64, to: Int64) throws {
    self.w = w
    self.h = h
    self.fps = Int32(fps)
    self.audio = audio
    self.from = from
    self.to = to
    try? FileManager.default.removeItem(atPath: path)
    try FileManager.default.createDirectory(at: URL(fileURLWithPath: path).deletingLastPathComponent(), withIntermediateDirectories: true)
    writer = try AVAssetWriter(outputURL: URL(fileURLWithPath: path), fileType: .mp4)
    writer.shouldOptimizeForNetworkUse = true  // (its index at the front)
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
    let (url, fetched) = try local()
    defer { if fetched { try? FileManager.default.removeItem(at: url) } }
    let asset = AVURLAsset(url: url)
    guard let track = asset.tracks(withMediaType: .audio).first else { throw MediaFailure("no sound") }
    let reader = try AVAssetReader(asset: asset)
    reader.timeRange = CMTimeRange(start: CMTime(value: from, timescale: 1000), end: CMTime(value: to, timescale: 1000))
    let out = AVAssetReaderTrackOutput(track: track, outputSettings: [
      AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false,
    ])
    reader.add(out)
    guard reader.startReading() else { throw reader.error ?? MediaFailure("no sound") }
    let shift = CMTime(value: from, timescale: 1000)
    var rate = 44100.0, chans = 2
    while let sb = out.copyNextSampleBuffer() {
      if sound.isEmpty, let fd = CMSampleBufferGetFormatDescription(sb), let d = CMAudioFormatDescriptionGetStreamBasicDescription(fd)?.pointee {
        rate = d.mSampleRate
        chans = Int(d.mChannelsPerFrame)
      }
      var timing = CMSampleTimingInfo()
      CMSampleBufferGetSampleTimingInfo(sb, at: 0, timingInfoOut: &timing)
      timing.presentationTimeStamp = CMTimeSubtract(timing.presentationTimeStamp, shift)
      timing.decodeTimeStamp = .invalid
      if timing.presentationTimeStamp < .zero { continue }
      var copy: CMSampleBuffer?
      CMSampleBufferCreateCopyWithNewTiming(allocator: nil, sampleBuffer: sb, sampleTimingEntryCount: 1, sampleTimingArray: &timing, sampleBufferOut: &copy)
      if let c = copy { sound.append(c) }
    }
    guard !sound.isEmpty else { throw MediaFailure("no sound") }
    let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
      AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate, AVNumberOfChannelsKey: chans, AVEncoderBitRateKey: 128000,
    ])
    a.expectsMediaDataInRealTime = false
    writer.add(a)
    aIn = a
    guard writer.startWriting() else { throw writer.error ?? MediaFailure("writer") }
    writer.startSession(atSourceTime: .zero)
  }

  // the sound, as much as the writer takes now. It says itself when it has enough beside the pictures: held back here to
  // half a second ahead of them, the writer on a phone waited for more sound and took no more pictures (Ahmad's iPhone,
  // 24 Dec 2026: stopped at 1%).
  private func feed() throws {
    guard let a = aIn else { return }
    while at < sound.count && a.isReadyForMoreMediaData {
      guard a.append(sound[at]) else { throw writer.error ?? MediaFailure("sound") }
      at += 1
    }
    if at == sound.count && !fed {
      a.markAsFinished()  // (no more sound will come: the pictures left are not kept waiting for it)
      fed = true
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
    try feed()
    var waited = 0
    while !vIn.isReadyForMoreMediaData {
      if writer.status == .failed || waited > 4000 {
        throw writer.error ?? MediaFailure("writer waits at picture \(frames), sound \(at) of \(sound.count)")
      }
      Thread.sleep(forTimeInterval: 0.005)
      waited += 1
      try feed()
    }
    guard adaptor.append(pb, withPresentationTime: t) else { throw writer.error ?? MediaFailure("writer") }
    frames += 1
  }

  func close(keep: Bool) -> Bool {
    if !keep || writer.status != .writing {
      writer.cancelWriting()
      return false
    }
    vIn.markAsFinished()  // (first: the sound left is not kept waiting for pictures)
    var waited = 0
    while !fed && waited < 4000 {
      do { try feed() } catch {
        writer.cancelWriting()
        return false
      }
      if !fed {
        Thread.sleep(forTimeInterval: 0.005)
        waited += 1
      }
    }
    if !fed { aIn?.markAsFinished() }
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    return writer.status == .completed
  }
}
// Runs the iPhone app's own Mp4Job (cut from AppDelegate.swift, untouched) on a real stretch of a recitation:
// an-Nisa 27, reciter 41. Says where it stops.
let args = CommandLine.arguments, out = args[2], w = 1080, h = 1126, fps = 15
let t0 = Date()
func say(_ s: String) { print(String(format: "%.2fs ", Date().timeIntervalSince(t0)) + s); fflush(stdout) }
do {
  let job = try Mp4Job(path: out, w: w, h: h, fps: fps, bitRate: 6_000_000, audio: args[1], from: 269, to: 60609)
  say("made"); try job.open(); say("open")
  var pic = Data(repeating: 240, count: w * h * 4)
  let n = Int((Double(60609 - 269) / 1000 * Double(fps)).rounded(.up))
  for k in 0..<n {
    if k % 12 == 0 { for i in stride(from: k * 4000, to: k * 4000 + 200_000, by: 4) { pic[i] = UInt8(k % 200) } }
    do { try job.frame(k % 12 == 0 ? pic : nil) } catch { say("frame \(k) of \(n) FAILED: \(error)"); throw error }
    if k % 90 == 0 { say("frame \(k)") }
  }
  say("closed: \(job.close(keep: true))")
  let a = AVURLAsset(url: URL(fileURLWithPath: out))
  for t in a.tracks { say("\(t.mediaType.rawValue) \(CMTimeGetSeconds(t.timeRange.start)) + \(CMTimeGetSeconds(t.timeRange.duration))") }
} catch { say("FAILED \(error)"); exit(1) }
