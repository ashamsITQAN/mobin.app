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
    // (the plans' reminders show while the app is in front, too: flutter_local_notifications)
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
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
// microphone the recitation listens to (16-bit PCM in, an m4a file with AAC out, as the web app's recorder writes).
class MediaMaker {
  private var writers: [Int: AacWriter] = [:]
  private var next = 1

  func handle(_ call: FlutterMethodCall, _ result: FlutterResult) {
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
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: Double(rate), AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: min(bitRate, rate * 6),
    ]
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
