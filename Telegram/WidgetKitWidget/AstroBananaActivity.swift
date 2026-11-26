import ActivityKit
import AstroLiveActivity
import SwiftUI
import WidgetKit

@available(iOSApplicationExtension 16.1, iOS 16.1, *)
private struct Banana: View {
    private let pixels = [
        "00000000110", "00000001210", "00000012210", "00000122210",
        "00001222210", "00012222100", "00122221000", "01222210000",
        "01222100000", "00111000000"
    ]
    var body: some View {
        Canvas { context, size in
            let unit = min(size.width / 11, size.height / 10)
            for (y, row) in pixels.enumerated() {
                for (x, pixel) in row.enumerated() where pixel != "0" {
                    let color: Color = pixel == "1" ? .brown : .yellow
                    context.fill(Path(CGRect(x: CGFloat(x) * unit, y: CGFloat(y) * unit, width: unit, height: unit)), with: .color(color))
                }
            }
        }
        .aspectRatio(11.0 / 10.0, contentMode: .fit)
        .accessibilityLabel("Banana")
    }
}

@available(iOSApplicationExtension 16.1, iOS 16.1, *)
struct AstroBananaActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AstroLiveActivity.self) { _ in
            HStack(spacing: 16) {
                Banana().frame(width: 54, height: 50)
                VStack(alignment: .leading) {
                    Text("AstroGram").font(.headline)
                    Text("Background notifications").font(.caption)
                }
                Spacer()
            }
            .padding()
        } dynamicIsland: { _ in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Banana().frame(width: 38, height: 36) }
                DynamicIslandExpandedRegion(.trailing) { Text("AstroGram").font(.caption) }
            } compactLeading: {
                Banana().frame(width: 20, height: 18)
            } compactTrailing: {
                Text("✦")
            } minimal: {
                Banana().frame(width: 20, height: 18)
            }
        }
    }
}
