import AppKit
import SwiftUI

// Resolve the property-wrapper form on both older and newer SwiftUI SDKs.
typealias ViewState<Value> = SwiftUI.State<Value>

let boardColors: [Color] = [.red,.orange,.yellow,.green,.teal,.blue,.purple,.pink]
private final class SourceStyle {
    let icon: NSImage?
    let tint: NSColor
    init(_ bundleID: String) {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        icon = url.map { NSWorkspace.shared.icon(forFile: $0.path) }
        var best = NSColor(calibratedRed: 0.24,green: 0.39,blue: 0.64,alpha: 1)
        if let image = icon, let data = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: data) {
            var weights = [Int:CGFloat](); var colors = [Int:NSColor]()
            for y in stride(from: bitmap.pixelsHigh/8,to: bitmap.pixelsHigh*7/8,by: max(1,bitmap.pixelsHigh/14)) {
                for x in stride(from: bitmap.pixelsWide/8,to: bitmap.pixelsWide*7/8,by: max(1,bitmap.pixelsWide/14)) {
                    guard let c = bitmap.colorAt(x:x,y:y)?.usingColorSpace(.deviceRGB), c.alphaComponent > 0.7,
                          c.saturationComponent > 0.30, c.brightnessComponent > 0.25 else { continue }
                    let bin = Int(c.hueComponent*18)
                    weights[bin,default:0] += c.saturationComponent
                    colors[bin] = NSColor(calibratedHue: c.hueComponent,saturation: max(0.56,c.saturationComponent*0.88),
                                          brightness: min(0.82,max(0.56,c.brightnessComponent)),alpha:1)
                }
            }
            if let bin = weights.max(by: { $0.value < $1.value })?.key, let color = colors[bin] { best = color }
        }
        tint = best
    }
}
private let sourceCache = NSCache<NSString,SourceStyle>()
private func sourceStyle(_ bundle: String) -> SourceStyle {
    if let style = sourceCache.object(forKey: bundle as NSString) { return style }
    let style = SourceStyle(bundle); sourceCache.setObject(style,forKey:bundle as NSString); return style
}
func appTint(_ bundle: String) -> Color { Color(nsColor: sourceStyle(bundle).tint) }
func appIcon(_ bundle: String) -> NSImage? { sourceStyle(bundle).icon }
func swatch(_ value: String) -> Color {
    var digits = String(value.dropFirst())
    if digits.count == 3 { digits = digits.map { "\($0)\($0)" }.joined() }
    if digits.count == 8 { digits = String(digits.prefix(6)) }
    guard let hex = UInt32(digits,radix:16) else { return .accentColor }
    return Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}
struct Glass: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView(); view.material = material; view.blendingMode = .behindWindow; view.state = .active; return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) { view.material = material }
}

func copyTime(_ date: Date, now: Date, language: ResolvedLanguage = L10n.current()) -> String {
    if now.timeIntervalSince(date) < 60 { return L10n.justNow(language) }
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = language.locale; formatter.unitsStyle = .full
    return formatter.localizedString(for:date,relativeTo:now)
}
