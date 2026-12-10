@preconcurrency import AVFoundation
import Foundation
@preconcurrency import Speech

/// Native Speech framework + AVAudioEngine live dictation service.
@MainActor
public final class AppleSpeechInputService: SpeechInputService {
    public private(set) var state: SpeechInputState = .idle {
        didSet { onUpdate?() }
    }
    public private(set) var transcript: String = "" {
        didSet { onUpdate?() }
    }
    public private(set) var audioLevel: Double = 0 {
        didSet { onUpdate?() }
    }

    public var onUpdate: (@MainActor () -> Void)?

    private let speechRecognizer: SFSpeechRecognizer?
    private var audioEngine: AVAudioEngine?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    public init(locale: Locale = .current) {
        self.speechRecognizer = SFSpeechRecognizer(locale: locale)
    }

    public func startListening() async throws {
        stopListening()
        transcript = ""
        audioLevel = 0
        state = .requestingPermission

        let speechStatus = await Self.requestSpeechAuthorization()
        guard speechStatus == .authorized else {
            state = .failed(SpeechServiceError.speechPermissionDenied.localizedDescription)
            throw SpeechServiceError.speechPermissionDenied
        }

        let micGranted = await Self.requestMicrophoneAuthorization()
        guard micGranted else {
            state = .failed(SpeechServiceError.microphonePermissionDenied.localizedDescription)
            throw SpeechServiceError.microphonePermissionDenied
        }

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            state = .failed(SpeechServiceError.recognizerUnavailable.localizedDescription)
            throw SpeechServiceError.recognizerUnavailable
        }

        do {
            try configureAudioSessionIfNeeded()
            try startAudioPipeline(with: recognizer)
            state = .listening
        } catch {
            cleanupAudioPipeline()
            let message = error.localizedDescription
            state = .failed(message)
            throw SpeechServiceError.audioEngineFailure(message)
        }
    }

    public func stopListening() {
        guard state.isActive || audioEngine != nil else { return }
        state = .stopping
        cleanupAudioPipeline()
        state = .idle
        audioLevel = 0
    }

    private func startAudioPipeline(with recognizer: SFSpeechRecognizer) throws {
        let engine = AVAudioEngine()
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        let inputNode = engine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)
        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1_024, format: recordingFormat) { [weak self] buffer, _ in
            request.append(buffer)
            let normalizedLevel = Self.computeNormalizedRMS(from: buffer)
            Task { @MainActor [weak self] in
                self?.audioLevel = normalizedLevel
            }
        }

        engine.prepare()
        try engine.start()

        self.audioEngine = engine
        self.recognitionRequest = request

        self.recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.stopListening()
                    }
                }
                if let error, self.state.isActive {
                    self.cleanupAudioPipeline()
                    self.state = .failed(error.localizedDescription)
                }
            }
        }
    }

    private func cleanupAudioPipeline() {
        if let engine = audioEngine {
            engine.inputNode.removeTap(onBus: 0)
            if engine.isRunning {
                engine.stop()
            }
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        audioEngine = nil
        recognitionRequest = nil
        recognitionTask = nil

        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func configureAudioSessionIfNeeded() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        #endif
    }

    private static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    private static func requestMicrophoneAuthorization() async -> Bool {
        #if os(iOS)
        await AVAudioApplication.requestRecordPermission()
        #else
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        default:
            return false
        }
        #endif
    }

    private nonisolated static func computeNormalizedRMS(from buffer: AVAudioPCMBuffer) -> Double {
        guard let channelData = buffer.floatChannelData?[0] else { return 0 }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return 0 }

        var sumSquares: Float = 0
        for index in 0..<frameCount {
            let sample = channelData[index]
            sumSquares += sample * sample
        }
        let rms = sqrt(sumSquares / Float(frameCount))
        return min(max(Double(rms) * 8.0, 0), 1.0)
    }
}
