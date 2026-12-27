import AVFoundation

/// Optional: while the key is latched, watch the microphone's *level* (never the
/// audio itself) and release once you've been quiet for a few seconds.
final class SilenceWatcher {
    static let shared = SilenceWatcher()

    /// Below this level counts as silence (dBFS of the input's RMS).
    private let quietDB: Float = -45
    private var engine: AVAudioEngine?
    private var lastSound = Date()
    private var timer: Timer?

    var onSilence: (() -> Void)?

    static var permission: AVAuthorizationStatus { AVCaptureDevice.authorizationStatus(for: .audio) }

    static func requestPermission(_ done: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio) { ok in DispatchQueue.main.async { done(ok) } }
    }

    func start(after seconds: Int) {
        stop()
        guard seconds > 0, SilenceWatcher.permission == .authorized else { return }
        let e = AVAudioEngine()
        let input = e.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.channelCount > 0 else { return }
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buf, _ in
            guard let self = self, let ch = buf.floatChannelData?[0] else { return }
            let n = Int(buf.frameLength)
            guard n > 0 else { return }
            var sum: Float = 0
            for i in 0..<n { sum += ch[i] * ch[i] }
            let db = 20 * log10(max(sqrt(sum / Float(n)), 1e-7))
            if db > self.quietDB { DispatchQueue.main.async { self.lastSound = Date() } }
        }
        do { try e.start() } catch { Log.info("silence watcher failed: \(error)"); return }
        engine = e
        lastSound = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if Date().timeIntervalSince(self.lastSound) >= Double(seconds) {
                self.stop()
                self.onSilence?()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if let e = engine {
            e.inputNode.removeTap(onBus: 0)
            e.stop()
        }
        engine = nil
    }
}
