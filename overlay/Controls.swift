// The control window: pick a filter and tune it with sliders.
//
// It wears the web app's look (web/src/index.css): white and pale sky-blue
// bands, deep navy ink, sky blue for labels, a pill-shaped filter picker, thin
// slider tracks with a white knob, one soft blue bloom, and Figtree everywhere.
// The wording of the sliders matches Settings > Filters on the website.

import AppKit
import SwiftUI

// MARK: - What the window shows

enum CaptureStatus { case off, starting, on, needsPermission }

final class ControlsModel: ObservableObject {
    @Published var settings = FilterSettings()
    @Published var capture: CaptureStatus = .off
    /// Distance from the eyes to the screen, used only to label the cutoff in
    /// cycles per degree. 57 cm is the website's default (1 cm is about 1 degree).
    @Published var distanceCm: Double = {
        let d = UserDefaults.standard.double(forKey: "distanceCm")
        return d > 0 ? d : 57
    }() {
        didSet { UserDefaults.standard.set(distanceCm, forKey: "distanceCm") }
    }
}

/// Approximate cutoff in cycles per degree for a blur scale of 2^lod physical
/// pixels, as lodToCpd does on the website. Unlike a browser, this app can read
/// the screen's real size, so no card calibration is needed.
func cyclesPerDegree(lod: Double, distanceCm: Double) -> Double {
    var pxPerCm = 96 / 2.54 * 2
    if let screen = NSScreen.main,
       let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID {
        let mm = CGDisplayScreenSize(id).width
        if mm > 0 { pxPerCm = screen.frame.width * screen.backingScaleFactor / (mm / 10) }
    }
    let pxPerDeg = pxPerCm * distanceCm * tan(.pi / 180)
    return pxPerDeg / pow(2, lod + 1)
}

// MARK: - Look

enum Look {
    static let ink = Color(red: 0x16 / 255, green: 0x1c / 255, blue: 0x32 / 255)
    static let inkHover = Color(red: 0x26 / 255, green: 0x30 / 255, blue: 0x4f / 255)
    static let accentDeep = Color(red: 0x00 / 255, green: 0x78 / 255, blue: 0xa8 / 255)
    static let body = Color(red: 0x3f / 255, green: 0x46 / 255, blue: 0x59 / 255)
    static let muted = Color(red: 0x6a / 255, green: 0x71 / 255, blue: 0x84 / 255)
    static let hairline = Color(red: 0xe3 / 255, green: 0xe8 / 255, blue: 0xef / 255)
    static let hairlineStrong = Color(red: 0xcf / 255, green: 0xd7 / 255, blue: 0xe1 / 255)
    static let band = Color(red: 0xe4 / 255, green: 0xf5 / 255, blue: 0xfc / 255)
    static let strong = Color(red: 0xee / 255, green: 0xf3 / 255, blue: 0xf7 / 255)
    static let orb1 = Color(red: 0x64 / 255, green: 0xd5 / 255, blue: 0xff / 255)
    static let orb2 = Color(red: 0xb4 / 255, green: 0xe2 / 255, blue: 0xf7 / 255)

    /// Figtree is a variable font; the weight goes in as its "wght" axis.
    static func font(_ size: CGFloat, _ weight: CGFloat = 400) -> Font {
        let wght = 0x7767_6874
        let d = NSFontDescriptor(fontAttributes: [.family: "Figtree", .variation: [wght: weight]])
        if let f = NSFont(descriptor: d, size: size), f.familyName == "Figtree" { return Font(f) }
        return .system(size: size, weight: weight >= 650 ? .bold : weight >= 550 ? .semibold : weight >= 450 ? .medium : .regular)
    }

    static func registerFont() {
        if let url = Bundle.main.url(forResource: "Figtree", withExtension: "ttf") {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static let logo: NSImage? = Bundle.main.url(forResource: "project-prakash-logo", withExtension: "svg").flatMap { NSImage(contentsOf: $0) }
}

/// Small uppercase sky-blue label, the website's `.label`.
struct SmallLabel: View {
    let text: String
    var body: some View {
        Text(text.uppercased()).font(Look.font(11, 700)).tracking(0.9).foregroundStyle(Look.accentDeep)
    }
}

// MARK: - Controls

/// No filter, high-pass or low-pass: a pill with a white chip on the current one.
struct ModePicker: View {
    let mode: Int
    let pick: (Int) -> Void
    private let names = ["No filter", "High-pass", "Low-pass"]
    private let tips = [
        "No filter",
        "Removes coarse shapes and keeps fine detail. This is the \"frequency patching\" filter.",
        "Blurs away fine detail and keeps coarse shapes",
    ]
    @Namespace private var chip

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { i in
                Button { pick(i) } label: {
                    Text(names[i])
                        .font(Look.font(14, 500))
                        .foregroundStyle(mode == i ? Look.ink : Look.muted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background {
                            if mode == i {
                                Capsule().fill(.white)
                                    .shadow(color: .black.opacity(0.10), radius: 1.5, y: 1)
                                    .matchedGeometryEffect(id: "chip", in: chip)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(tips[i])
                .accessibilityAddTraits(mode == i ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Look.strong))
        .animation(.easeInOut(duration: 0.2), value: mode)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Filter")
    }
}

/// A thin hairline track, ink fill, white knob with a hairline: the website's slider.
struct InkSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let label: String
    let valueText: String
    @FocusState private var focused: Bool
    private let knob: CGFloat = 22

    private func snap(_ v: Double) -> Double {
        min(range.upperBound, max(range.lowerBound, (v / step).rounded() * step))
    }

    var body: some View {
        GeometryReader { geo in
            let span = max(1, geo.size.width - knob)
            let t = (value - range.lowerBound) / (range.upperBound - range.lowerBound)
            let x = CGFloat(t) * span
            ZStack(alignment: .leading) {
                Capsule().fill(Look.hairlineStrong).frame(height: 4).padding(.horizontal, knob / 2)
                Capsule().fill(Look.ink).frame(width: x, height: 4).padding(.leading, knob / 2)
                Circle().fill(.white)
                    .overlay(Circle().stroke(focused ? Look.ink : Look.hairlineStrong, lineWidth: focused ? 2 : 1))
                    .shadow(color: .black.opacity(0.14), radius: 1.5, y: 1)
                    .frame(width: knob, height: knob)
                    .offset(x: x)
            }
            .frame(height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                focused = true
                let p = Double((g.location.x - knob / 2) / span)
                value = snap(range.lowerBound + min(1, max(0, p)) * (range.upperBound - range.lowerBound))
            })
        }
        .frame(height: 28)
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onMoveCommand { dir in
            if dir == .left || dir == .down { value = snap(value - step) }
            if dir == .right || dir == .up { value = snap(value + step) }
        }
        .accessibilityRepresentation {
            Slider(value: $value, in: range, step: step) { Text(label) }
                .accessibilityValue(valueText)
        }
    }
}

/// One labelled slider row: name on the left, value on the right, slider below.
struct ParamRow<Ends: View>: View {
    let label: String
    let valueText: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var help: String = ""
    @ViewBuilder var ends: () -> Ends

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(label).font(Look.font(15, 500)).foregroundStyle(Look.ink)
                Spacer()
                Text(valueText).font(Look.font(14, 500)).monospacedDigit().foregroundStyle(Look.muted)
            }
            InkSlider(value: $value, range: range, step: step, label: label, valueText: valueText)
            ends()
        }
        .help(help)
    }
}

extension ParamRow where Ends == EmptyView {
    init(label: String, valueText: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, help: String = "") {
        self.init(label: label, valueText: valueText, value: value, range: range, step: step, help: help) { EmptyView() }
    }
}

/// Navy pill button, the website's call to action.
struct PillButtonStyle: ButtonStyle {
    var filled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Look.font(14, 500))
            .foregroundStyle(filled ? .white : Look.ink)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(Capsule().fill(filled ? (configuration.isPressed ? Look.inkHover : Look.ink) : (configuration.isPressed ? Look.strong : .white)))
            .overlay(Capsule().strokeBorder(filled ? .clear : Look.hairlineStrong, lineWidth: 1))
            .contentShape(Capsule())
    }
}

/// Round minus and plus buttons around a value, as in the website's Settings.
struct Stepper2: View {
    let text: String
    let what: String
    let minus: () -> Void
    let plus: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            round("minus", "Less \(what)", minus)
            Text(text).font(Look.font(14, 500)).monospacedDigit().foregroundStyle(Look.ink).frame(minWidth: 50)
            round("plus", "More \(what)", plus)
        }
    }
    private func round(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .medium)).foregroundStyle(Look.ink)
                .frame(width: 28, height: 28)
                .background(Circle().fill(.white))
                .overlay(Circle().strokeBorder(Look.hairlineStrong, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - The window's content

struct ControlsView: View {
    @ObservedObject var model: ControlsModel
    unowned let app: AppDelegate

    private var s: FilterSettings { model.settings }

    private func bind(_ get: @escaping (FilterSettings) -> Double, _ set: @escaping (inout FilterSettings, Double) -> Void) -> Binding<Double> {
        Binding(get: { get(model.settings) }, set: { v in
            var n = settings.get()
            set(&n, v)
            app.apply(n)
        })
    }

    private var statusLine: String {
        switch (s.mode, model.capture) {
        case (0, _): return "Pick a filter to put it on your whole screen, other apps and videos included."
        case (_, .starting): return "Starting."
        case (_, .needsPermission): return "Waiting for permission to see the screen."
        case (1, _): return "High-pass is on. Coarse shapes are removed and fine detail stays."
        default: return "Low-pass is on. Fine detail is blurred away and coarse shapes stay."
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(alignment: .leading, spacing: 18) {
                ModePicker(mode: s.mode) { app.setMode($0) }
                Text(statusLine)
                    .font(Look.font(14))
                    .foregroundStyle(Look.body)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if model.capture == .needsPermission && s.mode != 0 {
                    permissionCard
                } else if s.mode != 0 {
                    sliders
                }
                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 20)
        }
        .frame(width: 400)
        .background(.white)
        .animation(.easeInOut(duration: 0.2), value: s.mode)
    }

    /// The pale sky-blue band with soft blooms, the logo and the name. It runs
    /// up under the title bar, so the window has no separate title strip.
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let logo = Look.logo {
                Image(nsImage: logo).resizable().aspectRatio(contentMode: .fit).frame(height: 24)
                    .accessibilityLabel("Project Prakash")
            }
            VStack(alignment: .leading, spacing: 2) {
                SmallLabel(text: "Whole-screen filter")
                Text("Eye Lab").font(Look.font(30, 700)).tracking(-0.6).foregroundStyle(Look.ink)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            Look.band
                .overlay { bloom(Look.orb1.opacity(0.7), 260).offset(x: 150, y: 50) }
                .overlay { bloom(Look.orb2, 220).offset(x: 20, y: -70) }
                .clipped()
                .ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .bottom) { Look.hairline.frame(height: 1) }
    }

    /// A soft blue bloom: decoration only, as on the website.
    private func bloom(_ color: Color, _ size: CGFloat) -> some View {
        RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: size / 2)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    private var sliders: some View {
        VStack(alignment: .leading, spacing: 16) {
            let cpd = cyclesPerDegree(lod: s.lod, distanceCm: model.distanceCm)
            // Left to right runs coarse to fine, so the slider holds 7.5 - lod.
            ParamRow(label: "Cutoff", valueText: String(format: "%.1f c/°", cpd),
                     value: bind({ 7.5 - $0.lod }, { $0.lod = 7.5 - $1 }), range: 0.5...7, step: 0.25,
                     help: "Which detail sizes the filter splits at, in cycles per degree") {
                HStack {
                    Text("Coarse")
                    Spacer()
                    Text("Fine")
                }
                .font(Look.font(12)).foregroundStyle(Look.muted)
            }
            if s.mode == 1 {
                ParamRow(label: "Contrast boost", valueText: String(format: "%.1f×", s.gain ?? 1.6),
                         value: bind({ $0.gain ?? 1.6 }, { $0.gain = $1 }), range: 0.5...4, step: 0.1,
                         help: "How strongly the remaining fine detail stands out")
                ParamRow(label: "Coarse shapes kept", valueText: "\(Int(((s.keep ?? 0) * 100).rounded()))%",
                         value: bind({ $0.keep ?? 0 }, { $0.keep = $1 }), range: 0...1, step: 0.05,
                         help: "How much of the coarse image stays. 0% is pure high-pass.")
            } else {
                ParamRow(label: "Strength", valueText: "\(Int(((s.mix ?? 1) * 100).rounded()))%",
                         value: bind({ $0.mix ?? 1 }, { $0.mix = $1 }), range: 0...1, step: 0.05,
                         help: "Blend from the original picture (0%) to fully blurred (100%)")
            }
            Look.hairline.frame(height: 1)
            HStack {
                Text("Distance to the screen").font(Look.font(14)).foregroundStyle(Look.body)
                Spacer()
                Stepper2(text: "\(Int(model.distanceCm)) cm", what: "distance",
                         minus: { model.distanceCm = max(20, model.distanceCm - 1) },
                         plus: { model.distanceCm = min(200, model.distanceCm + 1) })
            }
            .help("Distance from your eyes to the screen. Only used to show the cutoff in cycles per degree.")
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 16).fill(.white))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Look.hairline, lineWidth: 1))
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }

    private var permissionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Allow screen recording").font(Look.font(17, 700)).foregroundStyle(Look.ink)
            Text("To filter the screen, Eye Lab has to see it. Turn on Eye Lab Overlay in System Settings, Privacy & Security, Screen & System Audio Recording, then open Eye Lab again.\n\nIf it already looks switched on, the app was updated since you allowed it: select it there, remove it with the minus button, and try again.")
                .font(Look.font(14)).foregroundStyle(Look.body).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Open System Settings") { app.openPermissionSettings() }.buttonStyle(PillButtonStyle())
                Button("Try again") { app.syncCapture() }.buttonStyle(PillButtonStyle(filled: false))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Look.band.opacity(0.6)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Look.hairline, lineWidth: 1))
    }

    private var footer: some View {
        HStack {
            if s.mode != 0 && model.capture != .needsPermission {
                Button("Reset to defaults") { app.resetSliders() }
                    .buttonStyle(.plain)
                    .font(Look.font(14, 500))
                    .foregroundStyle(Look.muted)
            }
            Spacer()
            Text("Nothing leaves this Mac").font(Look.font(13)).foregroundStyle(Look.muted)
        }
    }
}

// MARK: - Window

func makeControlsWindow(model: ControlsModel, app: AppDelegate) -> NSWindow {
    Look.registerFont()
    let host = NSHostingController(rootView: ControlsView(model: model, app: app))
    let w = NSWindow(contentViewController: host)
    w.title = "Eye Lab"
    w.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
    w.titlebarAppearsTransparent = true
    w.titleVisibility = .hidden
    // Not movable by its background: on macOS 15 that made dragging a slider move
    // the whole window instead (reported from Project Prakash, 2026-12-29). The
    // strip at the top, where the title bar is, still drags it.
    w.isMovableByWindowBackground = false
    w.backgroundColor = .white
    w.appearance = NSAppearance(named: .aqua)   // one light theme, like the website
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    w.setFrameAutosaveName("EyeLabControls")
    return w
}
