#if DEBUG
import SwiftUI
import WidgetKit
import FeedKit

/// Launch with `-RenderWidgets YES` to draw every widget size from the current snapshot into
/// PNGs in the app's Documents folder (development check; not in release builds).
@MainActor
enum WidgetRenderCheck {
    static func runIfRequested(_ model: AppModel) {
        guard UserDefaults.standard.bool(forKey: "RenderWidgets") else { return }
        Task {
            // Give the first refresh time to finish so the images show live data.
            try? await Task.sleep(for: .seconds(15))
            model.saveSnapshot()
            render(model.currentSnapshot)
        }
    }

    private static func render(_ snapshot: FeedSnapshot) {
        var sizes: [(String, WidgetFamily, CGSize)] = [
            ("small", .systemSmall, CGSize(width: 170, height: 170)),
            ("medium", .systemMedium, CGSize(width: 364, height: 170)),
            ("large", .systemLarge, CGSize(width: 364, height: 382)),
        ]
        #if os(iOS)
        sizes += [
            ("lock-rect", .accessoryRectangular, CGSize(width: 172, height: 76)),
            ("lock-inline", .accessoryInline, CGSize(width: 250, height: 26)),
            ("lock-circular", .accessoryCircular, CGSize(width: 76, height: 76)),
        ]
        #endif
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        for scheme in [ColorScheme.light, .dark] {
            for (name, family, size) in sizes {
                let view = FeedWidgetView(snapshot: snapshot, family: family, now: .now)
                    .padding(name.hasPrefix("lock") ? 0 : 16)
                    .frame(width: size.width, height: size.height)
                    .background(Color(white: scheme == .dark ? 0.11 : 1), in: .rect(cornerRadius: 22))
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                #if os(iOS)
                let data = renderer.uiImage?.pngData()
                #else
                let data: Data? = nil
                #endif
                try? data?.write(to: dir.appending(path: "widget-\(name)-\(scheme == .dark ? "dark" : "light").png"))
            }
        }
        print("WIDGETRENDER done \(dir.path)")
    }
}
#endif
