import DoraemonDomain
import DoraemonSpeech
import SwiftUI

struct VoiceAssistantSheet: View {
    @Bindable var viewModel: AssistantViewModel

    private var hasTranscript: Bool {
        !viewModel.liveVoiceTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Picker("Mode", selection: $viewModel.voiceCaptureMode) {
                    ForEach(VoiceCaptureMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)

                AudioPulseView(
                    isListening: viewModel.speechInputState.isActive,
                    level: viewModel.liveAudioLevel
                )

                Text(statusTitle)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                ScrollView {
                    Text(
                        viewModel.liveVoiceTranscript.isEmpty
                            ? emptyPromptHint
                            : viewModel.liveVoiceTranscript
                    )
                    .font(.body)
                    .foregroundStyle(viewModel.liveVoiceTranscript.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                }
                .frame(maxHeight: 150)
                .background(.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .padding(.horizontal)

                if viewModel.voiceCaptureMode == .promptAndAct {
                    Toggle("Speak assistant reply aloud", isOn: $viewModel.autoSpeakVoiceReplies)
                        .padding(.horizontal, 24)
                }

                actionButtons
                    .padding(.horizontal, 20)

                Spacer(minLength: 8)
            }
            .padding(.top, 8)
            .navigationTitle(viewModel.voiceCaptureMode == .dictate ? "Dictate" : "Voice Assistant")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        viewModel.cancelVoiceSession()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    viewModel.toggleVoiceRecording()
                } label: {
                    Label(
                        viewModel.speechInputState.isActive ? "Stop Mic" : "Start Mic",
                        systemImage: viewModel.speechInputState.isActive ? "stop.fill" : "mic.fill"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                if viewModel.voiceCaptureMode == .dictate {
                    Button {
                        viewModel.insertDictationIntoDraft()
                    } label: {
                        Label("Insert Text", systemImage: "text.insert")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!hasTranscript)
                } else {
                    Button {
                        viewModel.submitVoiceTranscript(actionMode: .ask)
                    } label: {
                        Label("Act on Prompt", systemImage: "arrow.up.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!hasTranscript)
                }
            }

            HStack(spacing: 12) {
                Button {
                    viewModel.submitVoiceTranscript(actionMode: .explain)
                } label: {
                    Label("Explain", systemImage: "lightbulb")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!hasTranscript)

                Button {
                    viewModel.submitVoiceTranscript(actionMode: .summarize)
                } label: {
                    Label("Summarize", systemImage: "text.alignleft")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!hasTranscript)
            }
        }
    }

    private var emptyPromptHint: String {
        switch viewModel.voiceCaptureMode {
        case .promptAndAct:
            return "Speak a question or command (e.g. 'Explain event sourcing' or 'Summarize this')..."
        case .dictate:
            return "Dictate text to insert into your prompt, or tap Explain / Summarize directly..."
        }
    }

    private var statusTitle: String {
        switch viewModel.speechInputState {
        case .idle:
            return "Ready to listen"
        case .requestingPermission:
            return "Requesting Microphone & Speech access..."
        case .listening:
            return viewModel.voiceCaptureMode == .dictate ? "Dictating..." : "Listening for prompt..."
        case .stopping:
            return "Finishing transcription..."
        case .failed(let message):
            return message
        }
    }
}

private struct AudioPulseView: View {
    let isListening: Bool
    let level: Double

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.accentColor.opacity(isListening ? 0.16 : 0.08))
                .frame(
                    width: 88 + CGFloat(level * 44),
                    height: 88 + CGFloat(level * 44)
                )
                .animation(.easeOut(duration: 0.12), value: level)

            Circle()
                .fill(isListening ? Color.accentColor : Color.secondary.opacity(0.3))
                .frame(width: 68, height: 68)

            Image(systemName: isListening ? "waveform" : "mic.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(height: 132)
    }
}
