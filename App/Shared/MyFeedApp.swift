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
    static let windowID = "dashboard"
    /// Launch with `-OpenDashboardWindow YES` to show the window immediately (handy for development).
    static var openWindowAtLaunch: Bool { UserDefaults.standard.bool(forKey: "OpenDashboardWindow") }
    private let model = AppModel.shared

    var body: some Scene {
        #if os(macOS)
        // On the Mac, My Feed lives in the menu bar (no Dock icon; see LSUIElement).
        MenuBarExtra {
            DashboardView()
                .environment(model)
                .frame(width: 400, height: 640)
        } label: {
            Image(systemName: model.alerts.hasSeriousNearby ? "exclamationmark.triangle.fill" : "newspaper")
        }
        .menuBarExtraStyle(.window)

        // A resizable window with the same dashboard, for reading at length.
        Window("My Feed", id: Self.windowID) {
            DashboardView()
                .environment(model)
                .environment(\.dashboardInWindow, true)
                .frame(minWidth: 420, idealWidth: 520, minHeight: 500, idealHeight: 800)
        }
        .defaultLaunchBehavior(Self.openWindowAtLaunch ? .presented : .suppressed)
        .windowResizability(.contentMinSize)

        Settings {
            SettingsView()
                .environment(model)
                .frame(width: 480)
                .fixedSize(horizontal: false, vertical: true)
        }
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
        #if DEBUG
        KeychainStore.runSelfTestIfRequested()
        #endif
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
