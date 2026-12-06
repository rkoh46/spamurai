import SwiftUI

/// Liquid glass for the controls, after github.com/bilalgursen/liquid-glass (MIT; a web kit, so only its
/// grammar is followed here, in SwiftUI, and none of its code): glass is for the controls, panels and lists
/// stay plain, and each control has one motion on a spring. Buttons swell under the pointer and dip when
/// pressed, notices rise out of the page, sections part, a filing keeps its state through "Filing… → Filed".
/// On macOS 26 the glass is the system's own Liquid Glass; before that it is a material with a rim.
enum LiquidGlass {
    /// A section parting, a row arriving or leaving.
    static let travel = Animation.spring(response: 0.36, dampingFraction: 0.74)
    /// A control answering the pointer or a press.
    static let press = Animation.spring(response: 0.24, dampingFraction: 0.58)
    /// A notice rising out of the page.
    static let rise = Animation.spring(response: 0.42, dampingFraction: 0.78)
}

extension View {
    /// Puts the view on glass of this shape. `tint` colours the glass: clear glass over a flat panel reads
    /// as a grey pill, so a control there takes at least a faint tint.
    @ViewBuilder
    func glass<S: InsettableShape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(Glass.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(tint ?? Color.primary.opacity(0.04))
                    shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.32), Color.primary.opacity(0.08)],
                                                     startPoint: .top, endPoint: .bottom), lineWidth: 1)
                }
            }
        }
    }
}

/// Press: the label swells a little under the pointer and dips when pressed, on a spring.
struct GlassPressStyle: ButtonStyle {
    var swell: CGFloat = 1.04
    func makeBody(configuration: Configuration) -> some View { PressBody(label: configuration.label, pressed: configuration.isPressed, swell: swell) }
}

private struct PressBody<Label: View>: View {
    let label: Label
    let pressed: Bool
    let swell: CGFloat
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false

    var body: some View {
        label
            .scaleEffect(pressed ? 0.95 : (hovering && enabled ? swell : 1))
            .brightness(pressed ? 0.05 : 0)
            .opacity(enabled ? 1 : 0.45)
            .animation(LiquidGlass.press, value: pressed)
            .animation(LiquidGlass.press, value: hovering)
            .onHover { hovering = $0 }
    }
}

/// A glass capsule button, 28 pt tall (one height for every row of buttons in the app).
/// `prominent` fills it with `tint` and white type: the action a row or notice exists for. Otherwise the glass
/// takes a faint tint and the label keeps the text colour; a destructive role turns both red.
struct GlassButtonStyle: ButtonStyle {
    var tint: Color = brand
    var prominent = false
    static let height: CGFloat = 28

    func makeBody(configuration: Configuration) -> some View {
        GlassButtonBody(configuration: configuration, tint: tint, prominent: prominent)
    }
}

private struct GlassButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let tint: Color
    let prominent: Bool
    @Environment(\.controlActiveState) private var active

    var body: some View {
        let destructive = configuration.role == .destructive
        let colour = destructive ? Color.red : tint
        // In a window in the background the system's glass drops its colour, as prominent buttons always have
        // on the Mac; white type would vanish on the grey, so it takes the text colour there.
        let filled = prominent && active != .inactive
        PressBody(label: configuration.label
            .font(.body.weight(prominent ? .semibold : .medium))
            .foregroundStyle(filled ? AnyShapeStyle(.white) : destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.primary))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: GlassButtonStyle.height)
            .glass(Capsule(), tint: prominent ? colour.opacity(0.9) : colour.opacity(0.14), interactive: true)
            .contentShape(Capsule()),
            pressed: configuration.isPressed, swell: 1.04)
    }
}

extension ButtonStyle where Self == GlassButtonStyle {
    static var glassCapsule: GlassButtonStyle { GlassButtonStyle() }
    static func glassCapsule(_ tint: Color, prominent: Bool = false) -> GlassButtonStyle { GlassButtonStyle(tint: tint, prominent: prominent) }
}

/// The three states of an action that takes a moment: idle, doing ("Filing…"), done ("Filed" with a tick).
enum ActionState { case idle, doing, done }

/// The label of such an action. It keeps its place while it changes, so the row does not jump.
struct ActionLabel: View {
    let state: ActionState
    let idle: String
    let doing: String
    let done: String
    var body: some View {
        HStack(spacing: 6) {
            switch state {
            case .idle: Text(idle)
            case .doing: ProgressView().controlSize(.mini); Text(doing)
            case .done: Image(systemName: "checkmark").fontWeight(.bold); Text(done)
            }
        }
        .contentTransition(.opacity)
        .animation(LiquidGlass.press, value: state)
    }
}

extension AnyTransition {
    /// Arrive: a notice comes up out of the page under it, from a little under its size, and leaves by fading.
    static var glassRise: AnyTransition {
        .asymmetric(insertion: .scale(scale: 0.8, anchor: .bottom).combined(with: .opacity).combined(with: .offset(y: 14)),
                    removal: .scale(scale: 0.94, anchor: .top).combined(with: .opacity))
    }
    /// Part: the rows of a section clear from a blur as it opens, and blur away as it closes.
    static var glassPart: AnyTransition {
        .modifier(active: PartEffect(amount: 1), identity: PartEffect(amount: 0))
    }
}

private struct PartEffect: ViewModifier {
    let amount: CGFloat
    func body(content: Content) -> some View {
        content.blur(radius: amount * 6).opacity(1 - amount).scaleEffect(1 - amount * 0.04, anchor: .top)
    }
}
