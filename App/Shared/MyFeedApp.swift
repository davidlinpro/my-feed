import SwiftUI
#if os(iOS)
import BackgroundTasks
#endif

@main
struct MyFeedApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif
    @Environment(\.scenePhase) private var scenePhase
    private let model = AppModel.shared

    var body: some Scene {
        #if os(macOS)
        // On the Mac, My Feed lives in the menu bar (no Dock icon; see LSUIElement).
        MenuBarExtra {
            DashboardView()
                .environment(model)
                .frame(width: 380, height: 600)
        } label: {
            Image(systemName: model.alerts.hasSeriousNearby ? "exclamationmark.triangle.fill" : "newspaper")
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            NavigationStack {
                DashboardView()
                    .navigationTitle("My Feed")
            }
            .environment(model)
            .task { model.start() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { BackgroundRefresh.schedule() }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await BackgroundRefresh.schedule()
            await AppModel.shared.backgroundRefresh()
        }
        #endif
    }
}

#if os(macOS)
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated { AppModel.shared.start() }
    }
}
#else
enum BackgroundRefresh {
    static let identifier = "com.davidlinpro.MyFeed.refresh"

    /// Asks iOS to wake the app in ~15 minutes. iOS decides the actual timing.
    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = .now.addingTimeInterval(15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
#endif
