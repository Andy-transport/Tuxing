import SwiftUI

// MARK: - 自画动车组车头图标（原创矢量，不描摹任何现成图、不含任何 logo）
// 按车型家族以鼻型 / 风挡 / 色带区分；配不上用通用兜底。

enum EmuFamily: String, CaseIterable {
    case crh1 = "CRH1"
    case crh2 = "CRH2"
    case crh3 = "CRH3"
    case crh5 = "CRH5"
    case crh6 = "CRH6"
    case crh380 = "CRH380"
    case cr400af = "CR400AF"
    case cr400bf = "CR400BF"
    case cr300af = "CR300AF"
    case cr300bf = "CR300BF"
    case cj = "CJ"
    case generic = "通用"

    static func of(model: String) -> EmuFamily {
        let m = model.uppercased().replacingOccurrences(of: "-", with: "")
        if m.hasPrefix("CR400AF") { return .cr400af }
        if m.hasPrefix("CR400BF") { return .cr400bf }
        if m.hasPrefix("CR300AF") { return .cr300af }
        if m.hasPrefix("CR300BF") { return .cr300bf }
        if m.hasPrefix("CRH380") { return .crh380 }
        if m.hasPrefix("CRH1") { return .crh1 }
        if m.hasPrefix("CRH2") { return .crh2 }
        if m.hasPrefix("CRH3") { return .crh3 }
        if m.hasPrefix("CRH5") { return .crh5 }
        if m.hasPrefix("CRH6") { return .crh6 }
        if m.hasPrefix("CJ") { return .cj }
        return .generic
    }

    /// 色带颜色（原创配色区分，不复制涂装细节）
    var stripe: Color {
        switch self {
        case .crh1: return Color(red: 0.15, green: 0.45, blue: 0.85)
        case .crh2: return Color(red: 0.10, green: 0.35, blue: 0.75)
        case .crh3: return Color(red: 0.55, green: 0.60, blue: 0.65)
        case .crh5: return Color(red: 0.20, green: 0.55, blue: 0.80)
        case .crh6: return Color(red: 0.15, green: 0.65, blue: 0.55)
        case .crh380: return Color(red: 0.10, green: 0.30, blue: 0.70)
        case .cr400af: return Color(red: 0.85, green: 0.20, blue: 0.20)
        case .cr400bf: return Color(red: 0.85, green: 0.65, blue: 0.20)
        case .cr300af: return Color(red: 0.80, green: 0.35, blue: 0.30)
        case .cr300bf: return Color(red: 0.75, green: 0.55, blue: 0.25)
        case .cj: return Color(red: 0.30, green: 0.60, blue: 0.90)
        case .generic: return Color(red: 0.35, green: 0.45, blue: 0.60)
        }
    }

    /// 鼻尖尖锐度 0（钝）~1（尖）
    var noseSharpness: CGFloat {
        switch self {
        case .crh1, .crh6, .cj: return 0.25
        case .crh2, .crh5: return 0.45
        case .crh3, .generic: return 0.55
        case .cr300af, .cr300bf: return 0.70
        case .crh380: return 0.80
        case .cr400af, .cr400bf: return 0.95
        }
    }

    /// 风挡是否贯通式（整块）/ 分体式（两块）
    var splitWindshield: Bool {
        switch self {
        case .crh1, .crh6, .cj, .crh5: return true
        default: return false
        }
    }
}

struct EmuIconView: View {
    var model: String
    var width: CGFloat = 56

    private var family: EmuFamily { EmuFamily.of(model: model) }

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let cx = w / 2
            let sharp = family.noseSharpness
            // 车体：上宽下收的原创车头轮廓，鼻尖越尖下部收得越窄
            let topHalf = w * 0.40
            let bottomHalf = w * (0.40 - 0.20 * sharp)
            let topY = h * 0.08
            let shoulderY = h * (0.45 + 0.15 * sharp)
            let bottomY = h * 0.94
            var body = Path()
            body.move(to: CGPoint(x: cx - topHalf, y: shoulderY))
            body.addQuadCurve(to: CGPoint(x: cx, y: topY),
                              control: CGPoint(x: cx - topHalf, y: topY))
            body.addQuadCurve(to: CGPoint(x: cx + topHalf, y: shoulderY),
                              control: CGPoint(x: cx + topHalf, y: topY))
            body.addQuadCurve(to: CGPoint(x: cx + bottomHalf, y: bottomY),
                              control: CGPoint(x: cx + topHalf, y: h * 0.80))
            body.addLine(to: CGPoint(x: cx - bottomHalf, y: bottomY))
            body.addQuadCurve(to: CGPoint(x: cx - topHalf, y: shoulderY),
                              control: CGPoint(x: cx - topHalf, y: h * 0.80))
            body.closeSubpath()
            ctx.fill(body, with: .color(Color(white: 0.96)))
            ctx.stroke(body, with: .color(Color(white: 0.55)), lineWidth: 1.2)

            // 风挡
            let glassY = h * 0.20
            let glassH = h * 0.20
            let glassHalf = w * 0.30
            let glassColor = Color(red: 0.12, green: 0.18, blue: 0.28)
            if family.splitWindshield {
                for side in [-1.0, 1.0] {
                    let rect = CGRect(x: cx + side * w * 0.03 + (side < 0 ? -glassHalf : 0),
                                      y: glassY, width: glassHalf, height: glassH)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(glassColor))
                }
            } else {
                // 贯通式风挡，下沿随鼻型收尖
                var glass = Path()
                glass.move(to: CGPoint(x: cx - glassHalf, y: glassY))
                glass.addLine(to: CGPoint(x: cx + glassHalf, y: glassY))
                glass.addQuadCurve(to: CGPoint(x: cx, y: glassY + glassH + h * 0.10 * sharp),
                                   control: CGPoint(x: cx + glassHalf, y: glassY + glassH))
                glass.addQuadCurve(to: CGPoint(x: cx - glassHalf, y: glassY),
                                   control: CGPoint(x: cx - glassHalf, y: glassY + glassH))
                glass.closeSubpath()
                ctx.fill(glass, with: .color(glassColor))
            }

            // 色带
            let stripeY = h * 0.62
            var stripe = Path()
            stripe.move(to: CGPoint(x: cx - topHalf + 2, y: stripeY))
            stripe.addQuadCurve(to: CGPoint(x: cx + topHalf - 2, y: stripeY),
                                control: CGPoint(x: cx, y: stripeY + h * 0.10 * sharp))
            stripe.addLine(to: CGPoint(x: cx + topHalf - 2, y: stripeY + h * 0.09))
            stripe.addQuadCurve(to: CGPoint(x: cx - topHalf + 2, y: stripeY + h * 0.09),
                                control: CGPoint(x: cx, y: stripeY + h * (0.09 + 0.10 * sharp)))
            stripe.closeSubpath()
            ctx.clip(to: body)
            ctx.fill(stripe, with: .color(family.stripe))

            // 头灯
            for side in [-1.0, 1.0] {
                let lamp = CGRect(x: cx + side * w * 0.26 - w * 0.045,
                                  y: h * 0.80, width: w * 0.09, height: h * 0.07)
                ctx.fill(Path(ellipseIn: lamp),
                         with: .color(Color(red: 1.0, green: 0.90, blue: 0.55)))
            }
        }
        .frame(width: width, height: width * 0.78)
        .accessibilityLabel("\(family.rawValue) 车型图标")
    }
}
