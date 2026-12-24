#!/bin/bash
# On a Mac: the app's own AacWriter (cut out of AppDelegate.swift) is given two seconds of a tone at the recitation's
# 16 kHz, and the file it makes is opened and read again.
set -euo pipefail
cd "$(dirname "$0")/.."
d=$(mktemp -d)
{
  echo 'import AVFoundation'
  sed -n '/^class AacWriter {/,/^}/p' ios/Runner/AppDelegate.swift
  cat <<'S'
let path = CommandLine.arguments[1]
do {
  _ = try AVAudioFile(forWriting: URL(fileURLWithPath: path + ".old.m4a"), settings: [
    AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16000.0, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96000,
  ], commonFormat: .pcmFormatInt16, interleaved: true)
  print("96 kbit/s at 16 kHz: taken")
} catch { print("96 kbit/s at 16 kHz: refused, \(error)") }
let w = try AacWriter(path: path, rate: 16000, bitRate: 96000)
for b in 0..<20 {
  let part = (0..<1600).map { Int16(8000 * sin(Double(b * 1600 + $0) * 2 * .pi * 440 / 16000)) }
  try w.write(part.withUnsafeBufferPointer { Data(buffer: $0) })
}
guard w.close() else { fatalError("nothing written") }
let f = try AVAudioFile(forReading: URL(fileURLWithPath: path))
let seconds = Double(f.length) / f.fileFormat.sampleRate
print("file: \(f.fileFormat.settings), \(seconds) s")
guard abs(seconds - 2) < 0.3 else { fatalError("length") }
S
} > "$d/main.swift"
swiftc -o "$d/check" "$d/main.swift"
"$d/check" "$d/session.m4a"
ls -l "$d"/*.m4a
