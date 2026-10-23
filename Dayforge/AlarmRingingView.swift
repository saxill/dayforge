import AVFoundation
import AudioToolbox
import SwiftUI

/// Full-screen alarm shown while the system alarm is ringing and Dayforge is open. iOS keeps
/// third-party alarms in the Dynamic Island with a short buzz while the phone is unlocked, so
/// this keeps ringing (and buzzing) until Stop is pressed.
struct AlarmRingingView: View {
    @EnvironmentObject private var app: AppState
    @StateObject private var tone = AlarmTonePlayer()

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.deep, Theme.moss], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Spacer()
                Image(systemName: "alarm.fill")
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(Theme.yellow)
                    .symbolEffect(.bounce, options: .repeating)
                    .accessibilityHidden(true)
                TimelineView(.everyMinute) { context in
                    Text(context.date.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 76, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                }
                Text(app.alarm.label.isEmpty ? "Wake up" : app.alarm.label)
                    .font(Theme.title(24))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Button {
                    app.stopRingingAlarm()
                } label: {
                    Text("Stop")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.deep)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 20)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Stops the alarm")
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
            }
        }
        .onAppear { tone.start() }
        .onDisappear { tone.stop() }
    }
}

/// A looping bedside-alarm beep plus vibration, generated in code so there's no sound file to ship.
/// Uses the playback audio category so it sounds even with the ring/silent switch on silent.
final class AlarmTonePlayer: ObservableObject {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var vibration: Timer?
    private var running = false

    func start() {
        guard !running else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1),
              let buffer = Self.beepCycle(format: format) else { return }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        do { try engine.start() } catch { return }
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.play()
        running = true
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        vibration = Timer.scheduledTimer(withTimeInterval: 1.6, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
    }

    func stop() {
        guard running else { return }
        running = false
        vibration?.invalidate()
        vibration = nil
        player.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Four quick beeps then a pause, 1.6 seconds in all; looped by the player.
    private static func beepCycle(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let rate = format.sampleRate
        let frames = AVAudioFrameCount(rate * 1.6)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        for index in 0..<Int(frames) { samples[index] = 0 }

        let beep = 0.11
        let gap = 0.07
        let fade = 0.008
        for n in 0..<4 {
            let start = Int(Double(n) * (beep + gap) * rate)
            for index in 0..<Int(beep * rate) {
                let time = Double(index) / rate
                // Short fades at each end stop the beeps from clicking.
                let envelope = min(1, time / fade, (beep - time) / fade)
                samples[start + index] = Float(sin(2 * .pi * 988 * time) * 0.7 * envelope)
            }
        }
        return buffer
    }
}
