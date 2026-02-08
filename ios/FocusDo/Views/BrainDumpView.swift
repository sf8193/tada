import SwiftUI
import Speech
import AVFoundation

struct BrainDumpView: View {
    @State private var text = ""
    @State private var isProcessing = false
    @State private var createdTasks: [FDTask] = []
    @State private var showResults = false
    @State private var isRecording = false
    @State private var speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    @State private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @State private var recognitionTask: SFSpeechRecognitionTask?
    @State private var audioEngine = AVAudioEngine()
    @State private var textBeforeRecording = ""

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                if showResults {
                    resultsView
                } else {
                    dumpView
                }
            }
            .navigationTitle("Brain Dump")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Dump View

    private var dumpView: some View {
        VStack(spacing: 0) {
            Text("Type or talk. Claude will sort it out.")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
                .padding(.bottom, 20)

            // Text editor
            TextEditor(text: $text)
                .font(.body)
                .foregroundColor(.white)
                .scrollContentBackground(.hidden)
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(16)
                .padding(.horizontal, 16)

            Spacer().frame(height: 16)

            // Mic + Organize buttons
            HStack(spacing: 12) {
                // Mic button
                Button(action: { toggleRecording() }) {
                    Image(systemName: isRecording ? "mic.fill" : "mic")
                        .font(.title2)
                        .foregroundColor(isRecording ? .black : .white)
                        .frame(width: 56, height: 56)
                        .background(isRecording ? Color.red : Color.white.opacity(0.1))
                        .cornerRadius(16)
                }

                // Organize button
                Button(action: { organize() }) {
                    if isProcessing {
                        ProgressView()
                            .tint(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.white)
                            .cornerRadius(16)
                    } else {
                        Text("Organize")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(text.isEmpty ? Color.gray : Color.white)
                            .cornerRadius(16)
                    }
                }
                .disabled(text.isEmpty || isProcessing)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Results View

    private var resultsView: some View {
        VStack(spacing: 0) {
            Text("\(createdTasks.count) tasks created")
                .font(.title2)
                .fontWeight(.semibold)
                .foregroundColor(.white)
                .padding(.top, 20)
                .padding(.bottom, 20)

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(createdTasks) { task in
                        HStack {
                            Circle()
                                .fill(priorityColor(task.priority))
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.title)
                                    .font(.body)
                                    .foregroundColor(.white)
                                if let notes = task.notes, !notes.isEmpty {
                                    Text(notes)
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                if !task.timeEstimate.isEmpty {
                                    Text(task.timeEstimate)
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                                if let dl = task.deadlineLabel {
                                    Text(dl)
                                        .font(.caption2)
                                        .foregroundColor(task.isOverdue ? .red : .gray)
                                }
                            }
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(Color.white.opacity(0.05))
                        .cornerRadius(10)
                    }
                }
                .padding(.horizontal, 16)
            }

            Button(action: { reset() }) {
                Text("Dump more")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(14)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Speech

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        SFSpeechRecognizer.requestAuthorization { status in
            guard status == .authorized else { return }

            DispatchQueue.main.async {
                do {
                    let session = AVAudioSession.sharedInstance()
                    try session.setCategory(.record, mode: .measurement, options: .duckOthers)
                    try session.setActive(true, options: .notifyOthersOnDeactivation)

                    let request = SFSpeechAudioBufferRecognitionRequest()
                    request.shouldReportPartialResults = true
                    self.recognitionRequest = request

                    let inputNode = audioEngine.inputNode
                    let format = inputNode.outputFormat(forBus: 0)

                    self.textBeforeRecording = self.text
                    self.recognitionTask = speechRecognizer?.recognitionTask(with: request) { result, error in
                        if let result {
                            let spoken = result.bestTranscription.formattedString
                            let base = self.textBeforeRecording
                            if base.isEmpty {
                                self.text = spoken
                            } else {
                                self.text = base + (base.hasSuffix(" ") ? "" : " ") + spoken
                            }
                        }
                        if error != nil || (result?.isFinal ?? false) {
                            self.stopRecording()
                        }
                    }

                    inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                        request.append(buffer)
                    }

                    audioEngine.prepare()
                    try audioEngine.start()
                    isRecording = true
                } catch {
                    print("Speech recording failed: \(error)")
                }
            }
        }
    }

    private func stopRecording() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.finish()
        recognitionTask = nil
        isRecording = false
    }

    // MARK: - Actions

    private func organize() {
        if isRecording { stopRecording() }
        isProcessing = true
        Task {
            do {
                let result = try await APIClient.shared.brainDump(text: text)
                createdTasks = result.tasks
                withAnimation { showResults = true }
            } catch {
                print("Brain dump failed: \(error)")
            }
            isProcessing = false
        }
    }

    private func reset() {
        text = ""
        createdTasks = []
        withAnimation { showResults = false }
    }

    private func priorityColor(_ priority: Int) -> Color {
        switch priority {
        case 1: return .red
        case 2: return .orange
        case 3: return .white
        default: return .gray
        }
    }
}
