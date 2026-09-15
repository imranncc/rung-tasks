import Foundation
import Speech
import AVFoundation
import SwiftUI

/// Speaking a task instead of typing it.
///
/// ## Why this exists
///
/// Typing "ASTROLAB 5Z09 - Submit Justification of Disciplinary Focus friday
/// 11:59pm" on a phone keyboard is the reason deadlines do not get entered.
/// Saying it takes three seconds.
///
/// The transcript goes into the same field a thumb would have filled, so
/// `DateRecognition` still pulls the date out of the words and strips them
/// from the title. Nothing downstream knows or cares that the text arrived by
/// microphone, which is what keeps this small: no second parser, no second
/// code path, no second set of bugs.
///
/// On-device where the recognizer supports it, so a spoken deadline does not
/// leave the phone.
@MainActor
public final class Dictation: ObservableObject {

    public enum Trouble: Equatable {
        case denied            // said no, or Screen Time forbids it
        case unavailable       // no recognizer for this locale, or offline
        case failed(String)
    }

    @Published public private(set) var isListening = false
    @Published public private(set) var transcript = ""
    @Published public private(set) var trouble: Trouble?

    /// Drives the level meter, so it is visibly listening rather than
    /// apparently frozen.
    @Published public private(set) var level: Double = 0

    private let recognizer = SFSpeechRecognizer(locale: Locale.current)
        ?? SFSpeechRecognizer(locale: Locale(identifier: "en_US"))
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let engine = AVAudioEngine()

    public init() {}

    public func toggle() { isListening ? stop() : start() }

    // MARK: Starting

    public func start() {
        guard !isListening else { return }
        transcript = ""
        trouble = nil

        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            Task { @MainActor in
                guard let self else { return }
                guard status == .authorized else { self.trouble = .denied; return }
                self.askForMicrophone()
            }
        }
    }

    private func askForMicrophone() {
        #if os(iOS)
        AVAudioApplication.requestRecordPermission { [weak self] granted in
            Task { @MainActor in
                guard let self else { return }
                granted ? self.listen() : (self.trouble = .denied)
            }
        }
        #else
        listen()
        #endif
    }

    private func listen() {
        guard let recognizer, recognizer.isAvailable else {
            trouble = .unavailable
            return
        }

        do {
            #if os(iOS)
            // .duckOthers rather than .interrupt: dictating a task should not
            // kill whatever is playing.
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            #endif

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            // Keeps the audio on the phone when the locale allows it. Falls
            // back to Apple's servers rather than failing outright.
            request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                request.append(buffer)
                let peak = Self.peak(of: buffer)
                Task { @MainActor in self?.level = peak }
            }

            engine.prepare()
            try engine.start()
            isListening = true

            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                    }
                    // A cancel on the way down reports an error too; only
                    // surface one that arrived while we still thought we were
                    // listening.
                    if let error, self.isListening, self.transcript.isEmpty {
                        self.trouble = .failed(error.localizedDescription)
                    }
                    if error != nil || result?.isFinal == true { self.stop() }
                }
            }
        } catch {
            trouble = .failed(error.localizedDescription)
            stop()
        }
    }

    // MARK: Stopping

    public func stop() {
        engine.inputNode.removeTap(onBus: 0)
        if engine.isRunning { engine.stop() }
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        level = 0
        isListening = false

        #if os(iOS)
        try? AVAudioSession.sharedInstance()
            .setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    /// Rough loudness of one buffer, 0...1.
    nonisolated private static func peak(of buffer: AVAudioPCMBuffer) -> Double {
        guard let channel = buffer.floatChannelData?[0] else { return 0 }
        let n = Int(buffer.frameLength)
        guard n > 0 else { return 0 }
        var sum: Float = 0
        for i in 0..<n { sum += channel[i] * channel[i] }
        let rms = (sum / Float(n)).squareRoot()
        // Speech sits low in a linear scale; this is only for a meter.
        return Double(min(1, rms * 12))
    }
}

// MARK: - The button

/// A microphone that fills a text field.
public struct MicButton: View {
    @Binding var text: String

    /// Called once dictation ends with something to show for it. Quick-add
    /// uses it to file the task, so a whole task really can be added without
    /// touching the keyboard.
    var onFinish: ((String) -> Void)?

    var size: Font = .title3

    @StateObject private var dictation = Dictation()
    @State private var before = ""

    public init(text: Binding<String>, size: Font = .title3,
                onFinish: ((String) -> Void)? = nil) {
        self._text = text
        self.size = size
        self.onFinish = onFinish
    }

    public var body: some View {
        Button {
            if dictation.isListening {
                dictation.stop()
            } else {
                before = text.isEmpty ? "" : text + " "
                dictation.start()
            }
        } label: {
            ZStack {
                if dictation.isListening {
                    Circle()
                        .fill(Color.accentColor.opacity(0.25))
                        .scaleEffect(1 + dictation.level * 0.8)
                        .animation(.easeOut(duration: 0.12), value: dictation.level)
                }
                Image(systemName: dictation.isListening ? "waveform" : "mic")
                    .font(size)
                    .foregroundStyle(dictation.isListening ? Color.accentColor : .secondary)
            }
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dictation.isListening ? "Stop dictating" : "Dictate")
        .onChange(of: dictation.transcript) { _, spoken in
            guard dictation.isListening else { return }
            text = before + spoken
        }
        .onChange(of: dictation.isListening) { was, now in
            guard was, !now else { return }
            let final = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !final.isEmpty, !dictation.transcript.isEmpty { onFinish?(final) }
        }
        .alert("Dictation", isPresented: .constant(dictation.trouble != nil)) {
            Button("OK") { }
        } message: {
            switch dictation.trouble {
            case .denied:
                Text("Rung needs the microphone and speech recognition. "
                     + "Settings - Rung.")
            case .unavailable:
                Text("Speech recognition isn't available right now.")
            case .failed(let why):
                Text(why)
            case nil:
                EmptyView()
            }
        }
    }
}
