import SwiftUI
import FeedKit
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
            MenuBarIcon(serious: model.alerts.hasSeriousNearby)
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
            .task {
                model.start()
                #if DEBUG
                WidgetRenderCheck.runIfRequested(model)
                #endif
            }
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
extension Notification.Name {
    static let openDashboardWindow = Notification.Name("MyFeed.openDashboardWindow")
}

/// The menu bar icon. It's always on screen, so it also opens the dashboard window on request
/// (from a widget tap), which needs SwiftUI's openWindow.
private struct MenuBarIcon: View {
    let serious: Bool
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(systemName: serious ? "exclamationmark.triangle.fill" : "newspaper")
            .onReceive(NotificationCenter.default.publisher(for: .openDashboardWindow)) { _ in
                openWindow(id: MyFeedApp.windowID)
                NSApp.activate()
            }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Widget taps: web links open in the browser directly; myfeed:// links land here.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            switch DeepLink(url) {
            case .article(let target): NSWorkspace.shared.open(target)
            case .dashboard: NotificationCenter.default.post(name: .openDashboardWindow, object: nil)
            case nil: break
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        setvbuf(stdout, nil, _IONBF, 0)   // so debug prints show up immediately when run from a terminal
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
