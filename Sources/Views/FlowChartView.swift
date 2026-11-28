import SwiftUI

/// 泣き対応の流れを、一枚のフローチャートとして見せる。
/// ノードは上から下へ、分岐は「はい」「いいえ」の二本。いまのノードだけが灯る。
struct FlowChartView: View {
    @EnvironmentObject private var store: RescueStore
    let now: Date

    private var progress: FlowProgress { store.flowProgress }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                chart
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .task {
                // 最初の描画が終わってから、いまのノードへ寄せる。
                try? await Task.sleep(nanoseconds: 60_000_000)
                scrollToCurrent(proxy, animated: false)
            }
            .onChange(of: store.currentStep?.id) { _, _ in
                scrollToCurrent(proxy, animated: true)
            }
            .onChange(of: store.steps.map(\.id)) { _, _ in
                scrollToCurrent(proxy, animated: false)
            }
        }
    }

    // MARK: - 図

    private var chart: some View {
        VStack(spacing: 0) {
            FlowTerminator(text: "はじまり", lit: store.current != nil)

            ForEach(Array(store.steps.enumerated()), id: \.element.id) { index, step in
                VStack(spacing: 0) {
                    connector(before: index)
                    node(step, at: index)
                }
                .id(step.id)
            }

            endConnector()
            FlowTerminator(text: "おわり", lit: progress.isFinished)
                .id("end")
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .animation(.easeInOut(duration: 0.3), value: progress)
    }

    private func node(_ step: CheckStep, at index: Int) -> some View {
        FlowNodeView(
            step: step,
            state: stateAt(index),
            currentAt: store.checkedAt(step),
            previousAt: store.previousAt(step),
            now: now
        ) {
            Haptics.tap()
            withAnimation(.easeInOut(duration: 0.28)) {
                store.toggle(step)
            }
        }
    }

    @ViewBuilder
    private func connector(before index: Int) -> some View {
        if index == 0 {
            FlowConnector(kind: .plain)
        } else if index - 1 == progress.currentIndex {
            FlowConnector(kind: .fork)
        } else {
            FlowConnector(kind: connectorKind(for: stateAt(index - 1)))
        }
    }

    @ViewBuilder
    private func endConnector() -> some View {
        if store.steps.isEmpty {
            FlowConnector(kind: .plain)
        } else if progress.currentIndex == store.steps.count - 1 {
            FlowConnector(kind: .fork)
        } else {
            FlowConnector(kind: connectorKind(for: stateAt(store.steps.count - 1)))
        }
    }

    private func stateAt(_ index: Int) -> FlowNodeState {
        guard progress.states.indices.contains(index) else { return .pending }
        return progress.states[index]
    }

    private func connectorKind(for state: FlowNodeState) -> FlowConnector.Kind {
        switch state {
        case .done: return .done
        case .skipped: return .skipped
        default: return .plain
        }
    }

    // MARK: - 現在地を追う

    private func scrollToCurrent(_ proxy: ScrollViewProxy, animated: Bool) {
        let move = {
            if let step = store.currentStep {
                proxy.scrollTo(step.id, anchor: .center)
            } else {
                proxy.scrollTo("end", anchor: .bottom)
            }
        }
        if animated {
            withAnimation(.easeInOut(duration: 0.35)) { move() }
        } else {
            move()
        }
    }
}

// MARK: - ノード

private struct FlowNodeView: View {
    let step: CheckStep
    let state: FlowNodeState
    let currentAt: Date?
    let previousAt: Date?
    let now: Date
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                marker
                Text(step.title)
                    .font(Theme.text(16, weight: state == .current ? .semibold : .medium))
                    .foregroundStyle(titleColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
                Spacer(minLength: 6)
                trailing
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(state == .current ? Theme.surfaceRaised : Theme.surface)
            )
            .overlay(border)
            .shadow(color: state == .current ? Theme.amber.opacity(0.10) : Color.clear, radius: 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(step.title)
        .accessibilityValue(accessibilityValue)
    }

    private var titleColor: Color {
        switch state {
        case .current: return Theme.textPrimary
        case .pending: return Theme.textPrimary.opacity(0.86)
        case .done: return Theme.textSecondary
        case .skipped: return Theme.textTertiary
        }
    }

    @ViewBuilder
    private var marker: some View {
        switch state {
        case .done:
            ZStack {
                Circle()
                    .fill(Theme.amber.opacity(0.16))
                    .frame(width: 22, height: 22)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.amber)
            }
        case .current:
            ZStack {
                Circle()
                    .fill(Theme.amber.opacity(0.14))
                    .frame(width: 24, height: 24)
                Circle()
                    .strokeBorder(Theme.amber, lineWidth: 1.2)
                    .frame(width: 15, height: 15)
                Circle()
                    .fill(Theme.amber)
                    .frame(width: 5, height: 5)
            }
        case .skipped:
            ZStack {
                Circle()
                    .strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [2.5, 2.5]))
                    .frame(width: 18, height: 18)
                Rectangle()
                    .fill(Theme.textTertiary)
                    .frame(width: 7, height: 1.2)
            }
        case .pending:
            Circle()
                .strokeBorder(Theme.hairline, lineWidth: 1)
                .frame(width: 13, height: 13)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch state {
        case .done:
            if let currentAt {
                Text(RelativeTime.clock(currentAt))
                    .font(Theme.number(13))
                    .foregroundStyle(Theme.amber)
            }
        case .current:
            Text("いま")
                .font(Theme.text(11, weight: .medium))
                .foregroundStyle(Theme.amber)
                .padding(.horizontal, 8)
                .frame(height: 18)
                .background(Capsule(style: .continuous).fill(Theme.amber.opacity(0.12)))
        case .skipped:
            Text("あとで")
                .font(Theme.text(11))
                .foregroundStyle(Theme.textTertiary)
        case .pending:
            if let previousAt {
                Text("前回 \(RelativeTime.elapsed(from: previousAt, to: now))")
                    .font(Theme.text(10))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
    }

    private var accessibilityValue: String {
        switch state {
        case .done:
            guard let currentAt else { return "すんだ" }
            return "すんだ \(RelativeTime.clock(currentAt))"
        case .current:
            return "いま"
        case .skipped:
            return "あとで"
        case .pending:
            guard let previousAt else { return "これから" }
            return "これから 前回 \(RelativeTime.elapsed(from: previousAt, to: now))"
        }
    }

    @ViewBuilder
    private var border: some View {
        switch state {
        case .current:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.amber.opacity(0.9), lineWidth: 1.2)
        case .done:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.amberDim.opacity(0.75), lineWidth: 0.8)
        case .skipped:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
        case .pending:
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.hairline.opacity(0.7), lineWidth: 0.6)
        }
    }
}

// MARK: - つなぎ線

private struct FlowConnector: View {
    enum Kind {
        case plain
        case done
        case skipped
        case fork
    }

    let kind: Kind

    var body: some View {
        switch kind {
        case .fork:
            FlowFork()
        case .plain:
            FlowArrowLine(color: Theme.hairline, dashed: false)
        case .done:
            FlowArrowLine(color: Theme.amberDim, dashed: false)
        case .skipped:
            FlowArrowLine(color: Theme.textTertiary.opacity(0.55), dashed: true)
        }
    }
}

private struct FlowArrowLine: View {
    let color: Color
    let dashed: Bool

    var body: some View {
        VStack(spacing: 0) {
            VerticalLine()
                .stroke(color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: dashed ? [3, 4] : []))
                .frame(height: 13)
            ChevronDown()
                .stroke(color, style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                .frame(width: 8, height: 4)
        }
        .frame(height: 18)
    }
}

/// いまのノードの下で二本に分かれ、次のノードの頭でまた一つに戻る。
private struct FlowFork: View {
    private let forkHeight: CGFloat = 56

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let centerX = width / 2
            let spread = min(width * 0.26, 88)
            let top: CGFloat = 4
            let bottom = height - 6

            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: centerX, y: 0))
                    path.addLine(to: CGPoint(x: centerX, y: top))
                    path.addCurve(
                        to: CGPoint(x: centerX, y: bottom),
                        control1: CGPoint(x: centerX - spread, y: height * 0.32),
                        control2: CGPoint(x: centerX - spread, y: height * 0.70)
                    )
                }
                .stroke(Theme.amber.opacity(0.95), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

                Path { path in
                    path.move(to: CGPoint(x: centerX, y: top))
                    path.addCurve(
                        to: CGPoint(x: centerX, y: bottom),
                        control1: CGPoint(x: centerX + spread, y: height * 0.32),
                        control2: CGPoint(x: centerX + spread, y: height * 0.70)
                    )
                }
                .stroke(Theme.textTertiary.opacity(0.8), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, dash: [3, 4]))

                Path { path in
                    path.move(to: CGPoint(x: centerX - 4, y: bottom - 6))
                    path.addLine(to: CGPoint(x: centerX, y: bottom))
                    path.addLine(to: CGPoint(x: centerX + 4, y: bottom - 6))
                }
                .stroke(Theme.amber, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))

                Text("はい")
                    .font(Theme.text(10, weight: .medium))
                    .foregroundStyle(Theme.amber)
                    .position(x: centerX - spread * 0.5, y: height * 0.46)

                Text("いいえ")
                    .font(Theme.text(10))
                    .foregroundStyle(Theme.textTertiary)
                    .position(x: centerX + spread * 0.5, y: height * 0.46)
            }
            .frame(width: width, height: height)
        }
        .frame(height: forkHeight)
        .accessibilityHidden(true)
    }
}

// MARK: - はじまり・おわり

private struct FlowTerminator: View {
    let text: String
    let lit: Bool

    var body: some View {
        Text(text)
            .font(Theme.text(10, weight: .medium))
            .foregroundStyle(lit ? Theme.amber : Theme.textTertiary)
            .padding(.horizontal, 14)
            .frame(height: 24)
            .background(
                Capsule(style: .continuous)
                    .fill(lit ? Theme.amber.opacity(0.10) : Theme.surface)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(lit ? Theme.amberDim.opacity(0.8) : Theme.hairline, lineWidth: 0.6)
            )
    }
}

// MARK: - かたち

private struct VerticalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

private struct ChevronDown: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}
