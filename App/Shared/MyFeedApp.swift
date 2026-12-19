import SwiftUI

@main
struct MyFeedApp: App {
    var body: some Scene {
        #if os(macOS)
        // On the Mac, My Feed lives in the menu bar (no Dock icon; see LSUIElement).
        MenuBarExtra("My Feed", systemImage: "newspaper") {
            DashboardView()
                .frame(width: 380, height: 560)
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            NavigationStack {
                DashboardView()
                    .navigationTitle("My Feed")
            }
        }
        #endif
    }
}
