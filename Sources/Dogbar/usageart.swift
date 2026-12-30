import SwiftUI

/// Claude's usage on the island's Home, in one of three drawings: the dog's walk to the torii, its rice bowl, or an ink circle.

extension UsageLook {
    var name: String {
        switch self {
        case .walk: "The walk"
        case .bowl: "The rice bowl"
        case .ink: "The ink circle"
        case .surprise: "Surprise me"
        }
    }
}

struct UsageCard: View {
    @ObservedObject var s: Store
    static let height: CGFloat = 126
    @State private var used = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let now = Date()
        // An old session's number says nothing about the new one.
        let report = s.usage.flatMap { $0.isOver(now: now) ? nil : $0 }
        // One view for the page it sits in, also while two drawings cross-fade.
        ZStack {
            if let report {
                UsageArt(look: s.usageDrawing, report: report, now: now, used: used)
                    .frame(width: 168, height: Self.height)
                    .onChange(of: report.session.used, initial: true) { _, new in
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.9)) { used = Double(new) }
                    }
                    .id(s.usageDrawing)
                    .transition(.opacity)
            } else {
                VStack(spacing: 6) {
                    Dog(height: 26, collar: nil).opacity(0.5)
                    Text(s.usageNote ?? "Asking Claude…").font(.system(size: 11)).foregroundStyle(.tertiary).multilineTextAlignment(.center)
                }
                .padding(10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture(perform: turn)
        .help(report.map(summary) ?? s.usageNote ?? "Claude usage")
        .accessibilityElement().accessibilityLabel("Claude usage")
        .accessibilityValue(report.map(summary) ?? s.usageNote ?? "")
        .accessibilityAddTraits(report == nil ? [] : .isButton).accessibilityHint(report == nil ? "" : "Shows the next drawing")
        .accessibilityAction(.default, turn)
    }

    private func turn() {
        guard let usage = s.usage, !usage.isOver(now: Date()) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { s.turnUsageDrawing() }
    }

    /// Every limit by name, with its reset.
    private func summary(_ report: UsageReport) -> String {
        let limits = [report.session] + [report.week].compactMap { $0 } + report.others
        return (limits.map { limit in
            "\(limit.name): \(limit.used)% used" + (limit.resets.map { ", resets \($0.formatted(.dateTime.weekday(.abbreviated).hour().minute()))" } ?? "")
        } + [s.usageNote].compactMap { $0 }).joined(separator: "\n")
    }
}

/// `used` runs up to the session's number as the island opens; the text shows the number itself.
private struct UsageArt: View, Animatable {
    let look: UsageLook
    let report: UsageReport
    let now: Date
    var used: Double
    nonisolated var animatableData: Double {
        get { used }
        set { used = newValue }
    }

    private static let sun = Color(red: 0.89, green: 0.4, blue: 0.31)
    private static let rice = Color(red: 0.96, green: 0.95, blue: 0.92)
    private static let glaze = Color(red: 0.15, green: 0.2, blue: 0.29)
    private static let wave = Color(red: 0.56, green: 0.65, blue: 0.85)
    private static let amber = Color(nsColor: collarMine)
    /// At menu bar size its drawing would be blown up here.
    private static let dog: CGImage? = {
        guard let image = dogImage(body: .white, collar: .white) else { return nil }
        var large = CGRect(x: 0, y: 0, width: image.size.width * 6, height: image.size.height * 6)
        return image.cgImage(forProposedRect: &large, context: nil, hints: nil)
    }()

    private var isNear: Bool { report.session.isNear }
    private var tint: Color { isNear ? Self.amber : .white }
    private var elapsed: Double? { report.session.elapsed(of: UsageReport.sessionLength, now: now) }

    var body: some View {
        Canvas { context, _ in
            switch look {
            case .bowl:
                bowl(context)
                bowlTexts(context)
            case .ink: ink(context)
            case .walk, .surprise: walk(context)
            }
        }
    }

    // MARK: Shared pieces

    /// Returns the width drawn; text wider than `fit` is drawn smaller.
    @discardableResult
    private func text(_ context: GraphicsContext, _ text: Text, at x: CGFloat, _ y: CGFloat, size: CGFloat, weight: Font.Weight = .regular,
                      rounded: Bool = false, color: Color = .white.opacity(0.6), anchor: UnitPoint = .leading, fit: CGFloat = .infinity) -> CGFloat {
        let resolved = context.resolve(text.font(.system(size: size, weight: weight, design: rounded ? .rounded : .default)).foregroundStyle(color))
        let width = resolved.measure(in: CGSize(width: 400, height: 100)).width, scale = min(fit / width, 1)
        var context = context
        context.translateBy(x: x, y: y)
        context.scaleBy(x: scale, y: scale)
        context.draw(resolved, at: .zero, anchor: anchor)
        return width * scale
    }

    /// "until 15.40", after a mark once the limit is near.
    private func reset(_ word: String) -> Text {
        let when = Text(verbatim: report.session.resets.map { "\(word) \($0.formatted(date: .omitted, time: .shortened))" } ?? "session")
        return isNear ? Text("\(Text(Image(systemName: "exclamationmark.circle.fill")).foregroundStyle(Self.amber)) \(when)") : when
    }

    /// The week's number and, set low beside it, a model's own week: smaller and grey, with no marks of its own.
    private func weeks(_ week: UsageLimit, left: Bool = false, model size: CGFloat, rounded: Bool = false) -> Text {
        func share(_ limit: UsageLimit) -> String { "\(left ? 100 - min(limit.used, 100) : limit.used)%" }
        guard let model = report.model else { return Text(verbatim: share(week)) }
        let small = Text(verbatim: share(model)).font(.system(size: size, weight: model.isNear ? .semibold : .regular, design: rounded ? .rounded : .default))
            .foregroundStyle(model.isNear ? Self.amber : .white.opacity(0.42)).baselineOffset(-size * 0.3)
        return Text("\(Text(verbatim: share(week))) \(small)")
    }

    /// A low number stretches the text's box down, which would lift the week's: half of that back.
    private func settle(_ size: CGFloat) -> CGFloat { report.model == nil ? 0 : size * 0.15 }

    /// Returns the week's seven marks, `width` each at full size: from where the numbers end to the right edge, smaller the less room is left.
    private func week(_ context: GraphicsContext, _ week: UsageLimit, left: Bool, marks width: CGFloat) -> (first: CGFloat, pitch: CGFloat, scale: CGFloat) {
        text(context, Text(verbatim: "Week"), at: 12, 110, size: 8)
        let end = 36 + text(context, weeks(week, left: left, model: 9), at: 36, 109 + settle(9), size: 11, weight: week.isNear ? .semibold : .regular,
                            color: week.isNear ? Self.amber : .white.opacity(0.85))
        let first = max(end + 4, 78), pitch = (156 - first) / (6 + width / 11.5)
        return (first, pitch, pitch / 11.5)
    }

    /// Standing on `y`; the drawing itself looks left.
    private func dog(_ context: GraphicsContext, x: CGFloat, y: CGFloat, height: CGFloat, facingRight: Bool) {
        guard let dog = Self.dog else { return }
        let width = height * CGFloat(dog.width) / CGFloat(dog.height)
        var context = context
        context.translateBy(x: x, y: y - height)
        if facingRight { context.scaleBy(x: -1, y: 1) }
        context.draw(Image(decorative: dog, scale: 1).interpolation(.high), in: CGRect(x: -width / 2, y: 0, width: width, height: height))
    }

    private func line(_ points: [CGPoint]) -> Path { Path { $0.addLines(points) } }

    // MARK: The walk

    /// The dog is the session used, the sun the time gone by: ahead of the sun is too fast.
    private func walk(_ context: GraphicsContext) {
        let ground: CGFloat = 58
        func along(_ share: Double) -> CGFloat { 17 + 120 * min(max(share, 0), 1) }
        if let elapsed {
            let center = CGPoint(x: along(elapsed), y: 38 - 24 * sin(.pi * elapsed))
            context.fill(Path(ellipseIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)), with: .color(Self.sun))
        }
        let round = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
        context.stroke(line([CGPoint(x: 11, y: ground), CGPoint(x: 157, y: ground)]), with: .color(.white.opacity(0.22)), style: round)
        context.stroke(line([CGPoint(x: 11, y: ground), CGPoint(x: along(used / 100), y: ground)]), with: .color(tint.opacity(0.9)), style: round)

        var gate = context
        gate.translateBy(x: 132, y: ground - 23.5)
        gate.scaleBy(x: 1.12, y: 1.12)
        var torii = Path()
        torii.move(to: CGPoint(x: 3, y: 4.5))
        torii.addQuadCurve(to: CGPoint(x: 21, y: 4.5), control: CGPoint(x: 12, y: 7))
        for (from, to) in [((4.5, 9.5), (19.5, 9.5)), ((7, 6), (6, 20.5)), ((17, 6), (18, 20.5)), ((12, 6), (12, 9.5))] {
            torii.move(to: CGPoint(x: from.0, y: from.1))
            torii.addLine(to: CGPoint(x: to.0, y: to.1))
        }
        gate.stroke(torii, with: .color(.white.opacity(isNear ? 0.95 : 0.55)), style: round)
        // Stops before the gate, or the two lines tangle.
        dog(context, x: min(along(used / 100), 118), y: ground + 0.5, height: 25, facingRight: true)

        text(context, Text(verbatim: "\(report.session.used)%"), at: 12, 80, size: 21, weight: .semibold, rounded: true, color: tint)
        text(context, reset("until"), at: 156, 82, size: 11, anchor: .trailing)
        guard let week = report.week else { return }
        // Stepping stones, one a day's worth.
        let (first, pitch, scale) = self.week(context, week, left: false, marks: 8.8)
        let size = CGSize(width: 8.8 * scale, height: 5.8 * scale)
        for stone in 0..<7 {
            let x = first + pitch * CGFloat(stone)
            let shape = Path(ellipseIn: CGRect(x: x, y: 109 - size.height / 2, width: size.width, height: size.height))
            context.fill(shape, with: .color(.white.opacity(0.16)))
            let share = min(max(Double(week.used) / 100 * 7 - Double(stone), 0), 1)
            guard share > 0 else { continue }
            var part = context
            part.clip(to: Path(CGRect(x: x, y: 104, width: size.width * share, height: 10)))
            part.fill(shape, with: .color(week.isNear ? Self.amber : .white.opacity(0.75)))
        }
    }

    // MARK: The rice bowl

    /// What is left, where the other two show what is used.
    private func bowl(_ context: GraphicsContext) {
        let left = 1 - min(used, 100) / 100, rim: CGFloat = 51, table: CGFloat = 84
        dog(context, x: 95, y: table + 0.5, height: 34, facingRight: false)
        // Drawn 68 wide, shown smaller than the dog, on the same table.
        var context = context
        let scale = 0.68
        context.translateBy(x: 13, y: table - 83.7 * scale)
        context.scaleBy(x: scale, y: scale)
        var above = context
        above.clip(to: Path(CGRect(x: 0, y: 0, width: 168, height: rim)))
        let heap = CGSize(width: 52 + 10 * left, height: 54 * left)
        above.fill(Path(ellipseIn: CGRect(x: 51 - heap.width / 2, y: rim - heap.height / 2, width: heap.width, height: heap.height)), with: .color(Self.rice.opacity(0.85)))
        let thin = StrokeStyle(lineWidth: 1.5 / scale, lineCap: .round, lineJoin: .round)
        if left > 0.3 {
            for (x, height, tilt) in [(40.0, 0.55, -1.0), (53, 0.72, 1), (61, 0.4, -1)] {
                let y = rim - heap.height / 2 * height
                context.stroke(line([CGPoint(x: x, y: y), CGPoint(x: x + 3, y: y + tilt)]), with: .color(Color(white: 0.75)), lineWidth: 1 / scale)
            }
        }
        var body = Path()
        body.move(to: CGPoint(x: 17, y: rim))
        body.addLine(to: CGPoint(x: 85, y: rim))
        body.addCurve(to: CGPoint(x: 63, y: 78), control1: CGPoint(x: 84, y: 67), control2: CGPoint(x: 73, y: 77))
        body.addLine(to: CGPoint(x: 39, y: 78))
        body.addCurve(to: CGPoint(x: 17, y: rim), control1: CGPoint(x: 29, y: 77), control2: CGPoint(x: 18, y: 67))
        body.closeSubpath()
        context.fill(body, with: .color(Self.glaze))
        context.stroke(body, with: .color(.white.opacity(0.88)), style: thin)
        context.stroke(line([CGPoint(x: 41, y: 78), CGPoint(x: 39.5, y: 83), CGPoint(x: 62.5, y: 83), CGPoint(x: 61, y: 78)]), with: .color(.white.opacity(0.88)), style: thin)
        var waves = Path()
        waves.move(to: CGPoint(x: 27, y: 63))
        for crest in 0..<6 {
            let x = 27 + 8 * CGFloat(crest)
            waves.addQuadCurve(to: CGPoint(x: x + 8, y: 63), control: CGPoint(x: x + 4, y: 58))
        }
        context.stroke(waves, with: .color(Self.wave), style: StrokeStyle(lineWidth: 1 / scale, lineCap: .round, lineJoin: .round))
    }

    private func bowlTexts(_ context: GraphicsContext) {
        text(context, Text(verbatim: "\(100 - min(report.session.used, 100))%"), at: 156, 21, size: 19, weight: .semibold, rounded: true, color: tint, anchor: .trailing)
        text(context, report.session.resets == nil ? Text(verbatim: "remaining") : Text("remaining · \(reset("refill at"))"), at: 156, 37, size: 10, anchor: .trailing, fit: 94)
        guard let week = report.week else { return }
        // Onigiri, one a day's worth, never half eaten.
        let whole = Int((Double(100 - min(week.used, 100)) / 100 * 7).rounded())
        let (first, pitch, scale) = self.week(context, week, left: true, marks: 9)
        for index in 0..<7 {
            let x = first + 4.5 * scale + pitch * CGFloat(index), isLeft = index < whole
            func point(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: x + dx * scale, y: 109 + (dy - 5.5) * scale) }
            var onigiri = Path()
            onigiri.move(to: point(0, 0))
            onigiri.addQuadCurve(to: point(4.5, 6), control: point(1.8, 0))
            onigiri.addQuadCurve(to: point(3, 10), control: point(5.8, 10))
            onigiri.addLine(to: point(-3, 10))
            onigiri.addQuadCurve(to: point(-4.5, 6), control: point(-5.8, 10))
            onigiri.addQuadCurve(to: point(0, 0), control: point(-1.8, 0))
            context.fill(onigiri, with: .color(isLeft ? week.isNear ? Self.amber : .white.opacity(0.85) : .white.opacity(0.14)))
            if isLeft { context.fill(Path(CGRect(origin: point(-1.5, 6.5), size: CGSize(width: 3 * scale, height: 3.5 * scale))), with: .color(.black.opacity(0.85))) }
        }
    }

    // MARK: The ink circle

    private static let inkCenter = CGPoint(x: 51, y: 63), inkRadius: CGFloat = 35

    /// Open at the top left, where a brush would start.
    private static func inkAngle(_ share: Double) -> Double { -0.62 * .pi + 2 * .pi * 0.965 * share }

    private static func inkPoint(_ share: Double, _ radius: CGFloat) -> CGPoint {
        CGPoint(x: inkCenter.x + cos(inkAngle(share)) * radius, y: inkCenter.y + sin(inkAngle(share)) * radius)
    }

    /// Pressed at the start and lifted towards the end, wherever that is.
    private static func brush(_ share: Double) -> Path {
        let steps = max(8, Int(90 * share))
        var outer: [CGPoint] = [], inner: [CGPoint] = []
        for step in 0...steps {
            let t = Double(step) / Double(steps)
            let press = step < 4 ? 0.4 + 0.15 * Double(step) : 1
            let half = (3.9 - 2.4 * t + 0.4 * sin(t * 17)) * press
            let middle = inkRadius + 0.9 * sin(inkAngle(share * t) * 2 + 1)
            outer.append(inkPoint(share * t, middle + half))
            inner.append(inkPoint(share * t, middle - half))
        }
        return Path { $0.addLines(outer + inner.reversed()); $0.closeSubpath() }
    }

    private func ink(_ context: GraphicsContext) {
        context.fill(Self.brush(1), with: .color(.white.opacity(0.1)))
        if used > 0 { context.fill(Self.brush(min(used, 100) / 100), with: .color(isNear ? Self.amber : Self.rice)) }
        dog(context, x: Self.inkCenter.x, y: Self.inkCenter.y + 17, height: 34, facingRight: true)
        if let elapsed {
            let center = Self.inkPoint(elapsed, Self.inkRadius)
            let seal = Path(ellipseIn: CGRect(x: center.x - 3.6, y: center.y - 3.6, width: 7.2, height: 7.2))
            context.stroke(seal, with: .color(Color(white: 0.1)), lineWidth: 3)
            context.fill(seal, with: .color(Self.sun))
        }
        text(context, Text(verbatim: "\(report.session.used)%"), at: 101, 37, size: 21, weight: .semibold, rounded: true, color: tint)
        text(context, reset("to"), at: 101, 55, size: 10)
        guard let week = report.week else { return }
        text(context, weeks(week, model: 10, rounded: true), at: 101, 87 + settle(10), size: 14, weight: .semibold, rounded: true, color: week.isNear ? Self.amber : .white.opacity(0.85), fit: 55)
        text(context, Text(verbatim: "week"), at: 101, 101, size: 10)
    }
}
