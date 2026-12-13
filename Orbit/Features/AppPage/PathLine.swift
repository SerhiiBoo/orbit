import OrbitCore
import SwiftUI

/// Done stops filled, the Now step glowing, later steps dotted; labels alternate above and below.
struct PathLine: View {
    @Environment(AppModel.self) private var model
    let card: Card
    let accent: Color
    /// The done part of the line draws in when the page opens.
    @State private var drawn: CGFloat = 0

    private struct Stop {
        let title: String
        let done: Bool
        let current: Bool
        var group = false
        /// The end of a finished roadmap: a glowing check.
        var finish = false
    }

    /// Two or more done steps fold into one "N done" stop, then the open steps up to the cap.
    /// With nothing open, the path shows what was finished and ends on "All done".
    private var stops: [Stop] {
        if card.openSteps.isEmpty { return finishedStops }
        let done = card.doneSteps
        let doneStops: [Stop] = done.count >= 2
            ? [Stop(title: "\(done.count) done", done: true, current: false, group: true)]
            : done.map { Stop(title: $0.title, done: true, current: false) }
        return doneStops
            + card.openSteps.prefix(Card.maxOpenSteps).enumerated().map { Stop(title: $1.title, done: false, current: $0 == 0) }
    }

    private var finishedStops: [Stop] {
        let finish = Stop(title: "All done", done: false, current: true, finish: true)
        let recent = card.doneSteps.prefix(5).reversed().map { Stop(title: $0.title, done: true, current: false) }
        return recent + [finish]
    }

    var body: some View {
        let stops = stops
        GeometryReader { geometry in
            let width = geometry.size.width
            let middle = geometry.size.height / 2
            let finished = card.openSteps.isEmpty
            let points = stops.indices.map { index in
                let t = CGFloat(index) / CGFloat(max(stops.count - 1, 1))
                // A finished roadmap climbs gently to "All done"; an open one rolls in one slow wave.
                let rise = sin(t * .pi / 2)
                return CGPoint(
                    x: width * 0.02 + t * width * 0.96,
                    y: finished ? middle + 24 - rise * 48 : middle + sin(t * .pi * 1.6) * 18
                )
            }
            let current = stops.firstIndex { $0.current } ?? max(stops.count - 1, 0)
            ZStack(alignment: .topLeading) {
                curve(points, from: 0, to: current)
                    .trim(from: 0, to: drawn)
                    .stroke(accent, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                curve(points, from: current, to: points.count - 1)
                    .stroke(Theme.ink.opacity(0.22), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 7]))
                ForEach(stops.indices, id: \.self) { index in
                    let stop = stops[index]
                    dot(stop)
                        .hoverPop(scale: 1.25)
                        .staggerIn(index, step: 0.035, rise: 0, grow: 0.2)
                        .position(points[index])
                    Text(stop.title)
                        .font(Theme.plain(stop.current ? 12 : 10, stop.current ? .semibold : .regular))
                        .foregroundStyle(stop.done ? Theme.faint : (stop.current ? Theme.ink : Theme.sub))
                        .lineLimit(1)
                        .frame(width: 140)
                        .position(x: points[index].x, y: points[index].y + (index % 2 == 0 ? -30 : 30))
                }
            }
        }
        .onAppear { withAnimation(Motion.draw.delay(0.05)) { drawn = 1 } }
    }

    /// One smooth line through the dots (Catmull-Rom). Each dot's slope comes from its neighbours
    /// in the whole line, so the done and the dashed parts meet without a kink and no dot sits on
    /// a flat step.
    private func curve(_ points: [CGPoint], from start: Int, to end: Int) -> Path {
        Path { path in
            guard start < points.count, end < points.count, start <= end else { return }
            path.move(to: points[start])
            guard start < end else { return }
            func slope(_ index: Int) -> CGPoint {
                let before = points[max(index - 1, 0)]
                let after = points[min(index + 1, points.count - 1)]
                return CGPoint(x: (after.x - before.x) / 6, y: (after.y - before.y) / 6)
            }
            for index in (start + 1)...end {
                let from = points[index - 1]
                let to = points[index]
                let out = slope(index - 1)
                let into = slope(index)
                path.addCurve(
                    to: to,
                    control1: CGPoint(x: from.x + out.x, y: from.y + out.y),
                    control2: CGPoint(x: to.x - into.x, y: to.y - into.y)
                )
            }
        }
    }

    @ViewBuilder
    private func dot(_ stop: Stop) -> some View {
        if stop.finish {
            ZStack {
                PulseGlow(color: accent, radius: 40)
                Circle().fill(accent).frame(width: 24, height: 24)
                Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(.black)
            }
            .frame(width: 28, height: 28)
        } else if stop.current {
            ZStack {
                PulseGlow(color: accent, radius: 34)
                Circle().fill(accent).frame(width: 20, height: 20)
                Circle().stroke(Color.white, lineWidth: 2.5).frame(width: 20, height: 20)
            }
            .frame(width: 24, height: 24)
            .modifier(TickTap(card: card, title: stop.title))
        } else if stop.group {
            // The menu lists every done step; picking one opens it, where it can be reopened.
            Menu {
                ForEach(Array(card.doneSteps.enumerated()), id: \.offset) { _, step in
                    Button(step.title) { model.panel = .pathStep(step.title) }
                }
            } label: {
                ZStack {
                    Circle().fill(accent).frame(width: 13, height: 13)
                    Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy)).foregroundStyle(.black)
                }
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .pointerStyle(.link)
            .fixedSize()
            .background {
                ForEach(Array(card.doneSteps.enumerated()), id: \.offset) { _, step in
                    Color.clear.panelPopover(.pathStep(step.title)) { StepPopover(card: card, step: step) }
                }
            }
        } else if stop.done {
            ZStack {
                Circle().fill(accent).frame(width: 13, height: 13)
                Image(systemName: "checkmark").font(.system(size: 7, weight: .heavy)).foregroundStyle(.black)
            }
            .modifier(TickTap(card: card, title: stop.title))
        } else {
            Circle().fill(Theme.background).frame(width: 12, height: 12)
                .overlay(Circle().stroke(Theme.ink.opacity(0.35), lineWidth: 2))
                .modifier(TickTap(card: card, title: stop.title))
        }
    }
}

/// A click on a path dot opens the step: its note and link, Mark done or Reopen.
/// Nothing changes on a click alone, so a stray click can't tick or untick a step.
struct TickTap: ViewModifier {
    @Environment(AppModel.self) private var model
    let card: Card
    let title: String

    func body(content: Content) -> some View {
        content
            .contentShape(Circle())
            .onTapGesture { model.panel = .pathStep(title) }
            .pointerStyle(.link)
            .help(title)
            .panelPopover(.pathStep(title)) {
                if let step = card.steps.first(where: { $0.title == title }) {
                    StepPopover(card: card, step: step)
                }
            }
    }
}
