import UIKit
import AVFoundation

final class KeepAlive {
    static let shared = KeepAlive()
    private var player: AVAudioPlayer?

    func startIfEnabled() {
        let ud = UserDefaults.standard
        if ud.object(forKey: "keepalive") == nil {
            ud.set(true, forKey: "keepalive")
        }
        if ud.bool(forKey: "keepalive") {
            start()
        }
    }

    func set(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "keepalive")
        if enabled { start() } else { stop() }
    }

    func start() {
        if player != nil { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: [.mixWithOthers])
            try session.setActive(true)
            let p = try AVAudioPlayer(data: KeepAlive.silentWav())
            p.numberOfLoops = -1
            p.volume = 0
            p.play()
            player = p
        } catch {
        }
    }

    func stop() {
        player?.stop()
        player = nil
    }

    private static func silentWav() -> Data {
        let sampleRate: UInt32 = 8000
        let samples = Int(sampleRate)
        var data = Data()
        func addStr(_ s: String) { data.append(s.data(using: .ascii)!) }
        func add32(_ v: UInt32) {
            var x = v.littleEndian
            withUnsafeBytes(of: &x) { data.append(contentsOf: $0) }
        }
        func add16(_ v: UInt16) {
            var x = v.littleEndian
            withUnsafeBytes(of: &x) { data.append(contentsOf: $0) }
        }
        addStr("RIFF")
        add32(UInt32(36 + samples))
        addStr("WAVE")
        addStr("fmt ")
        add32(16)
        add16(1)
        add16(1)
        add32(sampleRate)
        add32(sampleRate)
        add16(1)
        add16(8)
        addStr("data")
        add32(UInt32(samples))
        data.append(Data(repeating: 128, count: samples))
        return data
    }
}
