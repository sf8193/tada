import SwiftUI

// MARK: - Shared Types

struct TriageEmail: Identifiable {
    let id: String
    let threadId: String
    let subject: String
    let sender: String
    let senderName: String
    let snippet: String
    let date: Date
    let aiSuggestion: String?
    let aiPriority: Int
}

struct DraftedReply: Identifiable {
    let id = UUID()
    let email: TriageEmail
    let originalText: String
    var replyText: String
    let reason: String
    var status: DraftStatus = .pending
    var wasEdited: Bool { replyText != originalText }
}

enum DraftStatus {
    case pending, sending, sent, failed
}

// MARK: - Email View (coordinator)

struct EmailView: View {
    enum Phase {
        case connect, ready, scanning, triaging, finishingEmails, summary
    }

    @State private var phase: Phase = .connect
    @State private var isSigningIn = false
    @State private var scanStatusText = "Fetching emails..."
    @State private var triageEmails: [TriageEmail] = []
    @State private var currentIndex = 0
    @State private var totalScanned = 0
    @State private var skippedCount = 0
    @State private var createdTasks: [TaskItem] = []
    @State private var errorMessage: String?
    @State private var showSettings = false
    @State private var needsAPIKey = false
    @State private var draftedReplies: [DraftedReply] = []
    @State private var isDraftingReplies = false

    private var currentEmail: TriageEmail? {
        guard currentIndex < triageEmails.count else { return nil }
        return triageEmails[currentIndex]
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 20)

                switch phase {
                case .connect: connectView
                case .ready: readyView
                case .scanning: scanningView
                case .triaging:
                    if let email = currentEmail {
                        EmailTriageView(
                            email: email,
                            currentIndex: currentIndex,
                            totalCount: triageEmails.count,
                            onAddTask: { addTaskFromCurrent() },
                            onSkip: { skipCurrent() },
                            onTrash: { trashCurrent() },
                            onReply: { draftReplyForCurrent() }
                        )
                    }
                case .finishingEmails:
                    EmailDraftsView(
                        draftedReplies: $draftedReplies,
                        isDraftingReplies: isDraftingReplies,
                        onSendDraft: { sendDraft(at: $0) },
                        onNext: { dismissDraftAndAdvance() }
                    )
                case .summary:
                    EmailSummaryView(
                        createdTasks: createdTasks,
                        totalScanned: totalScanned,
                        skippedCount: skippedCount,
                        onScanNew: { resetAndScanAgain() },
                        onRescanAll: { rescanAll() }
                    )
                }
            }
        }
        .onAppear {
            phase = GmailService.shared.isSignedIn ? .ready : .connect
        }
        .alert("Error", isPresented: .init(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            if needsAPIKey {
                Button("Open Settings") { showSettings = true; errorMessage = nil }
                Button("Cancel", role: .cancel) { errorMessage = nil }
            } else {
                Button("OK") { errorMessage = nil }
            }
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("Email")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(.white)
            Spacer()
            if phase != .connect {
                Button(action: { disconnect() }) {
                    Text("Disconnect")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
        }
    }

    // MARK: - Connect

    private var connectView: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "envelope.badge")
                .font(.system(size: 48))
                .foregroundColor(.white.opacity(0.3))
            Text("Connect your Gmail to\ntriage emails and create tasks")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
            AsyncButton("Connect Gmail", isLoading: isSigningIn) { connectGmail() }
                .padding(.horizontal, 40)
            Spacer()
        }
    }

    // MARK: - Ready

    private var readyView: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("Scan your inbox.\nYou'll review each email\nthat needs action.")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
            AsyncButton("Scan Inbox", isLoading: false) { startScan() }
                .padding(.horizontal, 20)
            Spacer()
        }
    }

    // MARK: - Scanning

    private var scanningView: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .tint(.white)
                .scaleEffect(1.2)
            Text(scanStatusText)
                .font(.subheadline)
                .foregroundColor(.gray)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    private func connectGmail() {
        isSigningIn = true
        Task {
            do {
                try await GmailService.shared.signIn()
                phase = .ready
            } catch {
                errorMessage = error.localizedDescription
            }
            isSigningIn = false
        }
    }

    private func disconnect() {
        GmailService.shared.signOut()
        phase = .connect
        triageEmails = []
        createdTasks = []
    }

    private func startScan() {
        phase = .scanning
        scanStatusText = "Fetching emails..."
        triageEmails = []
        currentIndex = 0
        createdTasks = []
        skippedCount = 0
        GmailService.shared.resetScanHistory()

        Task {
            do {
                let allEmails = try await GmailService.shared.fetchRecentEmails { fetched, total in
                    scanStatusText = "Fetching emails... \(fetched)/\(total)"
                }

                // Filter out already-scanned emails
                let scannedIds = GmailService.shared.alreadyScannedIds()
                let emails = allEmails.filter { !scannedIds.contains($0.gmailId) }

                totalScanned = emails.count

                if emails.isEmpty {
                    skippedCount = allEmails.count
                    phase = .summary
                    return
                }

                scanStatusText = "Analyzing \(emails.count) emails..."

                let emailData = emails.map { (subject: $0.subject, sender: $0.sender, snippet: $0.snippet) }
                let analysis = try await AIService.shared.analyzeEmails(emailData)

                var triage: [TriageEmail] = []
                var skipped = 0

                for (i, email) in emails.enumerated() {
                    let match = analysis.first { $0.index == i }
                    let needsAction = match?.needsAction ?? false

                    if needsAction {
                        triage.append(TriageEmail(
                            id: email.gmailId,
                            threadId: email.threadId,
                            subject: email.subject,
                            sender: email.sender,
                            senderName: email.senderName,
                            snippet: email.snippet,
                            date: email.date,
                            aiSuggestion: match?.suggestedAction,
                            aiPriority: match?.priority ?? 3
                        ))
                    } else {
                        skipped += 1
                        // Save as scanned (no task)
                        GmailService.shared.saveScannedEmail(
                            gmailId: email.gmailId,
                            subject: email.subject,
                            sender: email.sender,
                            snippet: email.snippet,
                            priority: match?.priority ?? 4,
                            suggestedAction: nil,
                            needsResponse: false,
                            taskId: nil
                        )
                    }
                }

                skippedCount = skipped
                triageEmails = triage
                GmailService.shared.markScanComplete()

                if triage.isEmpty {
                    phase = .summary
                } else {
                    phase = .triaging
                }
            } catch {
                if case AIError.noAPIKey = error {
                    needsAPIKey = true
                } else {
                    needsAPIKey = false
                }
                errorMessage = error.localizedDescription
                phase = .ready
            }
        }
    }

    private func addTaskFromCurrent() {
        guard let email = currentEmail else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        let taskTitle = email.aiSuggestion ?? "Follow up: \(email.subject)"
        let task = TaskStore.shared.createTask(
            title: taskTitle,
            notes: "From: \(email.senderName)\nRe: \(email.subject)",
            priority: email.aiPriority,
            source: "gmail"
        )
        createdTasks.append(task)

        GmailService.shared.saveScannedEmail(
            gmailId: email.id,
            subject: email.subject,
            sender: email.sender,
            snippet: email.snippet,
            priority: email.aiPriority,
            suggestedAction: email.aiSuggestion,
            needsResponse: true,
            taskId: task.id
        )

        advance()
    }

    private func skipCurrent() {
        guard let email = currentEmail else { return }
        GmailService.shared.saveScannedEmail(
            gmailId: email.id,
            subject: email.subject,
            sender: email.sender,
            snippet: email.snippet,
            priority: email.aiPriority,
            suggestedAction: email.aiSuggestion,
            needsResponse: false,
            taskId: nil
        )
        advance()
    }

    private func trashCurrent() {
        guard let email = currentEmail else { return }
        Task {
            try? await GmailService.shared.trashEmail(gmailId: email.id)
        }
        advance()
    }

    private func draftReplyForCurrent() {
        guard let email = currentEmail else { return }
        phase = .finishingEmails
        isDraftingReplies = true
        draftedReplies = []

        Task {
            do {
                let emailData = [(subject: email.subject, sender: email.sender, senderName: email.senderName, snippet: email.snippet)]
                let memories = TaskStore.shared.allMemories(limit: 20)
                let drafts = try await AIService.shared.generateEmailReplies(
                    emails: emailData,
                    existingMemories: memories
                )

                var results: [DraftedReply] = []
                if let draft = drafts.first, draft.needsReply, let text = draft.replyText {
                    results.append(DraftedReply(
                        email: email,
                        originalText: text,
                        replyText: text,
                        reason: draft.reason
                    ))
                }

                withAnimation {
                    draftedReplies = results
                    isDraftingReplies = false
                }
            } catch {
                if case AIError.noAPIKey = error {
                    needsAPIKey = true
                } else {
                    needsAPIKey = false
                }
                errorMessage = error.localizedDescription
                phase = .triaging
                isDraftingReplies = false
            }
        }
    }

    private func sendDraft(at index: Int) {
        guard index < draftedReplies.count else { return }
        draftedReplies[index].status = .sending

        let draft = draftedReplies[index]
        Task {
            do {
                try await GmailService.shared.sendReply(
                    to: draft.email.sender,
                    subject: draft.email.subject,
                    body: draft.replyText,
                    threadId: draft.email.threadId,
                    inReplyToMessageId: draft.email.id
                )
                await MainActor.run {
                    draftedReplies[index].status = .sent
                }

                // Learn from edits
                if draft.wasEdited {
                    learnFromEdit(draft)
                }
            } catch {
                await MainActor.run {
                    draftedReplies[index].status = .failed
                }
            }
        }
    }

    private func learnFromEdit(_ draft: DraftedReply) {
        Task {
            do {
                let memories = try await AIService.shared.learnFromEmailEdit(
                    originalDraft: draft.originalText,
                    userVersion: draft.replyText,
                    emailSubject: draft.email.subject,
                    emailSender: draft.email.senderName
                )
                for mem in memories {
                    TaskStore.shared.createMemory(category: mem.category, content: mem.content)
                }
                TaskStore.shared.pruneMemories()
            } catch {
                // Learning is best-effort, don't show errors
            }
        }
    }

    private func dismissDraftAndAdvance() {
        // Mark current email as scanned
        if let email = currentEmail {
            GmailService.shared.saveScannedEmail(
                gmailId: email.id,
                subject: email.subject,
                sender: email.sender,
                snippet: email.snippet,
                priority: email.aiPriority,
                suggestedAction: email.aiSuggestion,
                needsResponse: draftedReplies.contains { $0.status == .sent },
                taskId: nil
            )
        }
        draftedReplies = []
        advance()
    }

    private func advance() {
        if currentIndex + 1 < triageEmails.count {
            withAnimation { currentIndex += 1; phase = .triaging }
        } else {
            withAnimation { phase = .summary }
        }
    }

    private func resetAndScanAgain() {
        startScan()
    }

    private func rescanAll() {
        GmailService.shared.clearScannedEmails()
        startScan()
    }
}
