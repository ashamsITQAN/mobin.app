// Runs the iPhone app's own Mp4Job (cut from AppDelegate.swift, untouched) on a real stretch of a recitation:
// an-Nisa 27, reciter 41. Says where it stops.
let args = CommandLine.arguments, out = args[2], w = 1080, h = 606, fps = 15
let t0 = Date()
func say(_ s: String) { print(String(format: "%.2fs ", Date().timeIntervalSince(t0)) + s); fflush(stdout) }
do {
  let job = try Mp4Job(path: out, w: w, h: h, fps: fps, bitRate: 6_000_000, audio: args[1], from: 261, to: 15501)
  say("made"); try job.open(); say("open")
  var pic = Data(repeating: 240, count: w * h * 4)
  let n = Int((Double(15501 - 261) / 1000 * Double(fps)).rounded(.up))
  for k in 0..<n {
    if k % 12 == 0 { for i in stride(from: k * 4000, to: k * 4000 + 200_000, by: 4) { pic[i] = UInt8(k % 200) } }
    do { try job.frame(k % 12 == 0 ? pic : nil) } catch { say("frame \(k) of \(n) FAILED: \(error)"); throw error }
    if k % 30 == 0 { say("frame \(k)") }
  }
  say("closed: \(job.close(keep: true))")
  let a = AVURLAsset(url: URL(fileURLWithPath: out))
  for t in a.tracks { say("\(t.mediaType.rawValue) \(CMTimeGetSeconds(t.timeRange.start)) + \(CMTimeGetSeconds(t.timeRange.duration))") }
} catch { say("FAILED \(error)"); exit(1) }
