import SwiftUI
import SwiftData

@main
struct FocusDoApp: App {
    let container: ModelContainer

    init() {
        let schema = Schema([TaskItem.self, EmailScanItem.self, UserMemory.self])
        container = try! ModelContainer(for: schema)
        TaskStore.shared.setup(container.mainContext)
        NotificationService.requestPermission()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .modelContainer(container)
        }
    }
}

struct ContentView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var selectedTab = 0

    var body: some View {
        if !hasCompletedOnboarding {
            OnboardingView()
        } else {
            mainTabs
        }
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            FocusView()
                .tabItem {
                    Label("Focus", systemImage: "target")
                }
                .tag(0)

            TaskListView()
                .tabItem {
                    Label("All", systemImage: "list.bullet")
                }
                .tag(1)

            BrainDumpView()
                .tabItem {
                    Label("Dump", systemImage: "brain")
                }
                .tag(2)

            EmailView()
                .tabItem {
                    Label("Email", systemImage: "envelope")
                }
                .tag(3)

            CallView()
                .tabItem {
                    Label("Call", systemImage: "phone")
                }
                .tag(4)
        }
        .tint(.white)
    }
}
