import AVFoundation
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
      print("range", kind.rawValue, CMTimeGetSeconds(t.timeRange.start), CMTimeGetSeconds(t.timeRange.duration), CMTimeGetSeconds(asset.duration), t.segments.map { ($0.isEmpty, CMTimeGetSeconds($0.timeMapping.source.start), CMTimeGetSeconds($0.timeMapping.target.start)) })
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
// Runs the iPhone app's own Mp4Job (cut from AppDelegate.swift, untouched) on a real stretch of a recitation:
// an-Nisa 27, reciter 41. Says where it stops.
let args = CommandLine.arguments, out = args[2], w = 1080, h = 64, fps = 15
let t0 = Date()
func say(_ s: String) { print(String(format: "%.2fs ", Date().timeIntervalSince(t0)) + s); fflush(stdout) }
do {
  let job = try Mp4Job(path: out, w: w, h: h, fps: fps, bitRate: 6_000_000, audio: args[1], from: 269, to: 60609)
  say("made"); try job.open(); say("open")
  var pic = Data(repeating: 240, count: w * h * 4)
  let n = Int((Double(60609 - 269) / 1000 * Double(fps)).rounded(.up))
  for k in 0..<n {
    if k % 12 == 0 { for i in stride(from: (k * 4000) % 60000, to: (k * 4000) % 60000 + 200_000, by: 4) { pic[i] = UInt8(k % 200) } }
    do { try job.frame(k % 12 == 0 ? pic : nil) } catch { say("frame \(k) of \(n) FAILED: \(error)"); throw error }
    if k % 90 == 0 { say("frame \(k)") }
  }
  say("closed: \(try job.close(keep: true))")
  let a = AVURLAsset(url: URL(fileURLWithPath: out))
  let rd = try AVAssetReader(asset: a)
  let po = AVAssetReaderTrackOutput(track: a.tracks(withMediaType: .audio).first!, outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 8000, AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsNonInterleaved: false])
  rd.add(po); rd.startReading()
  var all = Data()
  while let sb = po.copyNextSampleBuffer() {
    if all.isEmpty { say("first pts \(CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sb)))") }
    if let b = CMSampleBufferGetDataBuffer(sb) { var d = Data(count: CMBlockBufferGetDataLength(b)); let n = d.count; d.withUnsafeMutableBytes { _ = CMBlockBufferCopyDataBytes(b, atOffset: 0, dataLength: n, destination: $0.baseAddress!) }; all.append(d) }
  }
  try all.write(to: URL(fileURLWithPath: "/tmp/o.raw"))
  for t in a.tracks { say("\(t.mediaType.rawValue) \(CMTimeGetSeconds(t.timeRange.start)) + \(CMTimeGetSeconds(t.timeRange.duration))") }
} catch { say("FAILED \(error)"); exit(1) }
