//
//  Timeline+Preview.swift
//  DesignComponents
//

#if DEBUG && !os(watchOS)
import SwiftUI
import DesignFoundation

// MARK: - 1. Delivery tracker (vertical, icon nodes)

private struct DeliveryTimeline: View {
    private struct Step: Identifiable {
        let id = UUID()
        let title: String
        let time: String
        let icon: String
        let colors: [Color]
        let done: Bool
    }

    private let steps = [
        Step(title: "Order placed", time: "Mon 09:02", icon: "creditcard.fill", colors: [.mint, .green], done: true),
        Step(title: "Packed", time: "Mon 10:15", icon: "shippingbox.fill", colors: [.teal, .cyan], done: true),
        Step(title: "Shipped", time: "Mon 11:30", icon: "box.truck.fill", colors: [.blue, .indigo], done: true),
        Step(title: "Out for delivery", time: "Today", icon: "figure.walk", colors: [.orange, .pink], done: false),
        Step(title: "Delivered", time: "Expected 18:00", icon: "house.fill", colors: [.gray, .gray], done: false),
    ]

    var body: some View {
        Timeline {
            for step in steps {
                TimelineItem {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(step.title).font(.subheadline.weight(.semibold))
                            Text(step.time).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !step.done { Text("Pending").font(.caption2.weight(.medium)).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(.quaternary.opacity(step.done ? 0.5 : 0.18), in: .rect(cornerRadius: 14))
                    .opacity(step.done ? 1 : 0.6)
                } marker: {
                    IconNode(system: step.icon, colors: step.colors, muted: !step.done)
                }
            }
        }
        .padding()
    }
}

// MARK: - 2. Activity feed (vertical, avatar nodes)

private struct ActivityTimeline: View {
    private struct Event: Identifiable {
        let id = UUID()
        let name: String
        let action: String
        let time: String
        let colors: [Color]
    }

    private let events = [
        Event(name: "Maya", action: "opened the pull request", time: "2h", colors: [.purple, .indigo]),
        Event(name: "Léo", action: "left 3 comments", time: "1h", colors: [.orange, .red]),
        Event(name: "Sam", action: "requested changes", time: "48m", colors: [.pink, .purple]),
        Event(name: "Ava", action: "approved & merged", time: "12m", colors: [.green, .mint]),
    ]

    var body: some View {
        Timeline(spacing: 20) {
            for event in events {
                TimelineItem {
                    VStack(alignment: .leading, spacing: 2) {
                        (Text(event.name).font(.subheadline.weight(.bold))
                         + Text("  \(event.action)").font(.subheadline).foregroundColor(.secondary))
                        Text("\(event.time) ago").font(.caption2).foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 2)
                } marker: {
//                    AvatarNode(initial: String(event.name.prefix(1)), colors: event.colors)
                    Capsule()
                        .frame(width: 30, height: 49)
                }
            }
        }
        .padding()
    }
}

// MARK: - 3. Roadmap (horizontal, numbered nodes)

private struct RoadmapTimeline: View {
    private struct Phase: Identifiable {
        let id = UUID()
        let quarter: String
        let title: String
        let colors: [Color]
    }

    private let phases = [
        Phase(quarter: "Q1", title: "Discovery & research", colors: [.blue, .cyan]),
        Phase(quarter: "Q2", title: "Private beta", colors: [.indigo, .purple]),
        Phase(quarter: "Q3", title: "Public launch", colors: [.pink, .orange]),
        Phase(quarter: "Q4", title: "Scale & polish", colors: [.orange, .yellow]),
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Timeline(spacing: 0) {
                for (index, phase) in phases.enumerated() {
                    TimelineItem {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(phase.quarter)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(phase.colors.last ?? .primary)
                            Text(phase.title)
                                .font(.subheadline.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(width: 130, alignment: .leading)
                        .padding(12)
                        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 14))
                        .background(.red)
                    } marker: {
                        NumberNode(number: index + 1, colors: phase.colors)
                    }
                    
                }
            }
            .timelineHorizontalArrangement(.top)
            .padding()
        }
    }
}

// MARK: - 4. Changelog (vertical, content on the leading side)

private struct ChangelogTimeline: View {
    private struct Release: Identifiable {
        let id = UUID()
        let version: String
        let notes: String
        let colors: [Color]
    }

    private let releases = [
        Release(version: "2.1", notes: "Liquid Glass drawers & timelines", colors: [.purple, .indigo]),
        Release(version: "2.0", notes: "New morphing now-playing player", colors: [.blue, .teal]),
        Release(version: "1.4", notes: "Infinite marquee, mosaic layout", colors: [.teal, .green]),
        Release(version: "1.3", notes: "Theming tokens overhaul", colors: [.gray, .gray]),
    ]

    var body: some View {
        Timeline(spacing: 22) {
            for release in releases {
                TimelineItem {
                    Text(release.notes)
                        .font(.subheadline)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.top, 4)
                } marker: {
                    Text("v\(release.version)")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            LinearGradient(colors: release.colors, startPoint: .top, endPoint: .bottom),
                            in: .capsule
                        )
                }
            }
        }
        .timelineVerticalArrangement(.trailing)
        .padding()
    }
}

// MARK: - Nodes

private struct IconNode: View {
    let system: String
    let colors: [Color]
    var muted: Bool = false

    var body: some View {
        Image(systemName: system)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(
                LinearGradient(colors: muted ? [.gray.opacity(0.5), .gray.opacity(0.35)] : colors,
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .circle
            )
            .overlay(Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1))
            .shadow(color: (colors.last ?? .black).opacity(muted ? 0 : 0.35), radius: 5, y: 3)
    }
}

private struct AvatarNode: View {
    let initial: String
    let colors: [Color]

    var body: some View {
        Text(initial)
            .font(.footnote.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background(
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .circle
            )
            .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1.5))
    }
}

private struct NumberNode: View {
    let number: Int
    let colors: [Color]

    var body: some View {
        Text("\(number)")
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background(
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .circle
            )
            .shadow(color: (colors.last ?? .black).opacity(0.4), radius: 5, y: 3)
    }
}

// MARK: - Previews

#Preview("Delivery") {
    ScrollView { DeliveryTimeline() }
}

#Preview("Activity feed") {
    ScrollView { ActivityTimeline() }
}

#Preview("Roadmap") {
    RoadmapTimeline()
}

#Preview("Changelog") {
    ScrollView { ChangelogTimeline() }
}

// MARK: - 5. Rail styling

private struct RailStylesTimeline: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 36) {
            group("Thick gradient rail") {
                Timeline {
                    for step in ["Design", "Build", "Ship"] {
                        TimelineItem { Text(step).font(.body.weight(.medium)).padding(.vertical, 2) }
                    }
                }
                .timelineLineWidth(5)
                .timelineLineStyle(
                    .linearGradient(colors: [.purple, .pink, .orange], startPoint: .top, endPoint: .bottom)
                )
            }

            group("Dotted rail") {
                Timeline {
                    for step in ["To do", "In progress", "Done"] {
                        TimelineItem { Text(step).font(.body.weight(.medium)).padding(.vertical, 2) }
                    }
                }
                .timelineLineDash([2, 7])
                .timelineLineStyle(.tertiary)
            }

            group("Dashed, centered markers") {
                Timeline {
                    for step in ["Draft", "In review", "Published — ready to ship to everyone"] {
                        TimelineItem {
                            Text(step).font(.body.weight(.medium))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .timelineLineWidth(3)
                .timelineLineDash([8, 5], cap: .round)
                .timelineLineStyle(.teal)
                .timelineMarkerAlignment(.center)   // node centered on each entry
            }
        }
        .padding()
    }

    private func group(_ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
    }
}

#Preview("Rail styles") {
    ScrollView { RailStylesTimeline() }
}

// MARK: - 6. Progress (per-connector completed vs. upcoming)

private struct ProgressTimeline: View {
    private struct Task: Identifiable {
        let id = UUID()
        let title: String
        let state: State
        enum State { case done, current, upcoming }
    }

    private let tasks = [
        Task(title: "Requirements gathered", state: .done),
        Task(title: "Design approved", state: .done),
        Task(title: "In development", state: .current),
        Task(title: "QA & review", state: .upcoming),
        Task(title: "Release", state: .upcoming),
    ]

    var body: some View {
        Timeline {
            for (index, task) in tasks.enumerated() {
                let item = TimelineItem {
                    Text(task.title)
                        .font(.body.weight(task.state == .current ? .semibold : .regular))
                        .foregroundStyle(task.state == .upcoming ? .secondary : .primary)
                        .padding(.vertical, 2)
                } marker: {
                    node(for: task.state)
                }
                // Connector AFTER this item reflects whether the *next* step is
                // reached: solid tint while completed, dashed grey once upcoming.
                if index + 1 < tasks.count, tasks[index + 1].state != .upcoming {
                    item.connector(.green)
                } else {
                    item.connector(.secondary, dash: [2, 2])
                }
            }
        }
        .timelineLineWidth(2.5)
        .padding()
    }

    @ViewBuilder
    private func node(for state: Task.State) -> some View {
        switch state {
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18)).foregroundStyle(.green)
                .background(Circle().fill(.white).padding(2))
        case .current:
            Circle().fill(.green)
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(.green.opacity(0.3), lineWidth: 5))
        case .upcoming:
            Circle().strokeBorder(.secondary, lineWidth: 2).frame(width: 14, height: 14)
        }
    }
}

// MARK: - 7. Default node styling + lazy (scalable)

private struct StyledNodesTimeline: View {
    var body: some View {
        Timeline(lazy: true) {
            for index in 0..<40 {
                TimelineItem { Text("Event #\(index + 1)").font(.body).padding(.vertical, 6) }
            }
        }
        .timelineNodeShape(.rect(cornerRadius: 3))
        .timelineNodeFill(.orange.gradient)
        .timelineNodeSize(14)
        .timelineLineStyle(.orange.opacity(0.4))
        .padding()
    }
}

// MARK: - 8. Zig-zag (alignment .center)

private struct ZigZagTimeline: View {
    private let items = [
        ("2019", "Founded", [Color.blue, .cyan]),
        ("2020", "Seed round", [.indigo, .purple]),
        ("2022", "1M users", [.pink, .orange]),
        ("2024", "Series B", [.orange, .yellow]),
        ("2026", "IPO", [.green, .mint]),
    ]

    var body: some View {
        Timeline(spacing: 8) {
            for (year, label, colors) in items {
                TimelineItem {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(year).font(.caption.weight(.bold)).foregroundStyle(colors.last ?? .primary)
                        Text(label).font(.subheadline.weight(.semibold))
                    }
                    .padding(10)
                    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
                } marker: {
                    Circle()
                        .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                        .frame(width: 16, height: 16)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                }
                .connector(colors.first ?? .gray)
            }
        }
//        .timelineHorizontalArrangement(.alternate)
       
        .timelineLineWidth(3)
        .timelineMarkerAlignment(.start)
        .timelineUniformItems()   // equal-width cards → evenly spaced nodes
        .padding()
    }
}

#Preview("Zig-zag") {
    ScrollView(.horizontal) { ZigZagTimeline() }
}

#Preview("Progress") {
    ScrollView { ProgressTimeline() }
}

#Preview("Styled nodes + lazy") {
    ScrollView { StyledNodesTimeline() }
}
#endif
