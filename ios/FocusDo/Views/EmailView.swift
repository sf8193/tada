import SwiftUI

struct EmailView: View {
    enum Phase {
        case connect, ready, scanning, triaging, finishingEmails, summary
    }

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

    @State private var phase: Phase = .connect
    @State private var isSigningIn = false
    @State private var scanStatusText = "Fetching emails..."
    @State private var triageEmails: [TriageEmail] = []
    @State private var currentIndex = 0
    @State private var totalScanned = 0
    @State private var skippedCount = 0
    @State private var createdTasks: [TaskItem] = []
    @State private var dragOffset: CGFloat = 0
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
                case .triaging: triageView
                case .finishingEmails: finishingEmailsView
                case .summary: summaryView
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

    // MARK: - Triage Card

    private var triageView: some View {
        VStack(spacing: 0) {
            if let email = currentEmail {
                // Sender + date
                HStack {
                    Text(email.senderName)
                        .font(.caption)
                        .foregroundColor(.gray)
                    Spacer()
                    Text(relativeDate(email.date))
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                .padding(.horizontal, 32)
                .padding(.top, 20)

                Spacer()

                // Swipeable content
                VStack(spacing: 0) {
                    // Subject
                    Text(email.subject)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    // Snippet
                    Text(email.snippet)
                        .font(.subheadline)
                        .foregroundColor(.gray)
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                        .padding(.top, 12)

                    Spacer().frame(height: 24)

                    // AI suggestion chip
                    if let suggestion = email.aiSuggestion {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(priorityColor(email.aiPriority))
                                .frame(width: 8, height: 8)
                            Text(suggestion)
                                .font(.subheadline)
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.08))
                        .cornerRadius(12)
                        .padding(.horizontal, 32)
                    }
                }
                .offset(x: dragOffset)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 20)
                        .onChanged { value in dragOffset = value.translation.width }
                        .onEnded { value in
                            if value.translation.width > 100 {
                                withAnimation(.spring()) { addTaskFromCurrent() }
                            } else if value.translation.width < -100 {
                                withAnimation(.spring()) { skipCurrent() }
                            }
                            withAnimation(.spring()) { dragOffset = 0 }
                        }
                )

                Spacer()

                // Action buttons
                HStack(spacing: 10) {
                    Button { trashCurrent() } label: {
                        Image(systemName: "trash")
                            .font(.title3)
                            .foregroundColor(.red.opacity(0.8))
                            .frame(width: 50, height: 56)
                            .background(Color.white.opacity(0.08))
                            .cornerRadius(16)
                    }

                    Button { skipCurrent() } label: {
                        Text("Skip")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(16)
                    }

                    Button { draftReplyForCurrent() } label: {
                        Text("Reply")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(16)
                    }

                    Button { addTaskFromCurrent() } label: {
                        Text("Add Task")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(Color.white)
                            .cornerRadius(16)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

                // Swipe hint + counter
                Text("swipe to skip or add")
                    .font(.caption2)
                    .foregroundColor(.gray.opacity(0.5))
                    .padding(.bottom, 8)

                Text("\(currentIndex + 1) of \(triageEmails.count)")
                    .font(.caption2)
                    .foregroundColor(.gray.opacity(0.3))
                    .padding(.bottom, 16)
            }
        }
    }

    // MARK: - Finishing Emails (AI Drafted Replies)

    private var finishingEmailsView: some View {
        VStack(spacing: 0) {
            if isDraftingReplies {
                Spacer()
                VStack(spacing: 16) {
                    ProgressView()
                        .tint(.white)
                        .scaleEffect(1.5)
                    Text("Drafting replies...")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else if draftedReplies.isEmpty {
                Spacer()
                Text("No reply needed")
                    .font(.title3)
                    .foregroundColor(.white)
                Text("AI doesn't think this one needs a response")
                    .font(.subheadline)
                    .foregroundColor(.gray)
                Spacer()
                Button(action: { dismissDraftAndAdvance() }) {
                    Text("Next")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white)
                        .cornerRadius(14)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(draftedReplies.enumerated()), id: \.element.id) { index, draft in
                            draftCard(draft, at: index)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }

                Button(action: { dismissDraftAndAdvance() }) {
                    Text("Next")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.white)
                        .cornerRadius(14)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }

    private func draftCard(_ draft: DraftedReply, at index: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(draft.email.senderName)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                Spacer()
                Text(draft.reason)
                    .font(.caption2)
                    .foregroundColor(.gray)
            }

            Text(draft.email.subject)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.white.opacity(0.8))

            TextEditor(text: $draftedReplies[index].replyText)
                .font(.subheadline)
                .foregroundColor(.white)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 100)
                .background(Color.white.opacity(0.06))
                .cornerRadius(10)
                .disabled(draft.status == .sent)

            HStack(spacing: 8) {
                Button(action: { sendDraft(at: index) }) {
                    HStack(spacing: 4) {
                        if draft.status == .sending {
                            ProgressView().tint(.black).scaleEffect(0.7)
                        }
                        Text(draft.status == .sent ? "Sent" : "Send")
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(draft.status == .sent ? Color.green : Color.white)
                    .cornerRadius(10)
                }
                .disabled(draft.status == .sending || draft.status == .sent)

                Button(action: {
                    UIPasteboard.general.string = draft.replyText
                }) {
                    Text("Copy")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(10)
                }
            }

            if draft.wasEdited && draft.status != .sent {
                Text("Edited — we'll learn from your changes")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.4))
            }

            if draft.status == .failed {
                Text("Failed to send")
                    .font(.caption2)
                    .foregroundColor(.red)
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.05))
        .cornerRadius(14)
    }

    // MARK: - Summary

    private var summaryView: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                if !createdTasks.isEmpty {
                    Text("\(createdTasks.count) task\(createdTasks.count == 1 ? "" : "s") created")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                } else if totalScanned == 0 {
                    Text("All caught up")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                } else {
                    Text("Inbox clear")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                }

                if totalScanned == 0 {
                    Text("No new emails since last scan")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                } else {
                    Text("\(totalScanned) emails scanned\(skippedCount > 0 ? " · \(skippedCount) auto-skipped" : "")")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 20)

            if !createdTasks.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(createdTasks, id: \.id) { task in
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(task.priorityColor)
                                    .frame(width: 8, height: 8)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(task.title)
                                        .font(.subheadline)
                                        .foregroundColor(.white)
                                    if let notes = task.notes, !notes.isEmpty {
                                        Text(notes)
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                            }
                            .padding(.vertical, 10)
                            .padding(.horizontal, 14)
                            .background(Color.white.opacity(0.05))
                            .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            } else {
                Spacer()
            }

            Button(action: { resetAndScanAgain() }) {
                Text("Scan new")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color.white.opacity(0.1))
                    .cornerRadius(14)
            }
            .padding(.horizontal, 20)

            Button(action: { rescanAll() }) {
                Text("Rescan all emails")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .padding(.bottom, 24)
        }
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

    // MARK: - Helpers

    private func priorityColor(_ priority: Int) -> Color {
        switch priority {
        case 1: return .red
        case 2: return .orange
        case 3: return .white.opacity(0.6)
        default: return .gray
        }
    }

    private func relativeDate(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        if interval < 172800 { return "Yesterday" }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }
}
