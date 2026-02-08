import SwiftUI

@main
struct FocusDoApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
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
