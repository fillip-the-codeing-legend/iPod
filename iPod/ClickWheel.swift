import SwiftUI

struct ClickWheel: View {
    @Binding var selection: String
    let items: [String]
    var onSelect: () -> Void
    var onMenu: () -> Void
    var onPrevious: () -> Void
    var onPlayPause: () -> Void
    var onNext: () -> Void
    var onRotate: (Int) -> Void

    @State private var previousAngle: Double?

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)

            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Color.white, Color(red: 0.80, green: 0.81, blue: 0.81)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(Circle().stroke(.black.opacity(0.12), lineWidth: 1))
                    .shadow(color: .black.opacity(0.22), radius: 9, y: 6)

                wheelButton("MENU", angle: -90, radius: size * 0.38, label: "Meny", action: onMenu)
                wheelButton("⏮", angle: 180, radius: size * 0.38, label: "Forrige spor", action: onPrevious)
                wheelButton("▶︎❚❚", angle: 90, radius: size * 0.38, label: "Spill av eller pause", action: onPlayPause)
                wheelButton("⏭", angle: 0, radius: size * 0.38, label: "Neste spor", action: onNext)

                Button(action: onSelect) {
                    Circle()
                        .fill(Color(red: 0.88, green: 0.89, blue: 0.89))
                        .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1))
                        .overlay(Text("OK").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.black.opacity(0.65)))
                        .frame(width: size * 0.39, height: size * 0.39)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Velg \(selection)")
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .contentShape(Circle())
            .simultaneousGesture(DragGesture(minimumDistance: 12)
                .onChanged { value in
                    let angle = atan2(value.location.y - center.y, value.location.x - center.x) * 180 / .pi
                    if let previousAngle {
                        var delta = angle - previousAngle
                        if delta > 180 { delta -= 360 }
                        if delta < -180 { delta += 360 }
                        if abs(delta) >= 18 { onRotate(delta > 0 ? 1 : -1) }
                    }
                    previousAngle = angle
                }
                .onEnded { _ in previousAngle = nil })
            .accessibilityElement(children: .contain)
            .accessibilityHint("Sveip rundt hjulet for å bytte menypunkt")
        }
    }

    private func wheelButton(_ title: String, angle: Double, radius: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        let radians = angle * .pi / 180
        return Button(action: action) {
            Text(title)
                .font(.system(size: title == "MENU" ? 13 : 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color.black.opacity(0.68))
                .frame(minWidth: 58, minHeight: 58)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .offset(x: cos(radians) * radius, y: sin(radians) * radius)
        .accessibilityLabel(label)
    }
}
