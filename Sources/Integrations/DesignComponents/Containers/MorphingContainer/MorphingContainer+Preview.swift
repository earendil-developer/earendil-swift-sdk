//
//  MorphingContainer+Preview.swift
//  DesignComponents
//

#if canImport(UIKit) && !os(watchOS) && DEBUG
import SwiftUI
import DesignFoundation

// MARK: - Advanced showcase: tab bar + leading drawer + permanent player
//
// A small music app ("Aurora") assembled from the three containers, wired the
// senior way: one @Observable player model is the single source of truth, so
// the now-playing bar is genuinely *permanent* — the same state drives the bar
// in every tab, and picking a song anywhere updates it and expands it.
//
// Layering follows the placement contract: the player is attached inside each
// tab (so its mini bar floats above the tab bar), and the leading menu drawer is
// attached *after* the player (so it slides in above the bar).

@Observable
private final class Player {
    var track: Song
    var isPlaying = true
    var isExpanded = false

    init(track: Song) { self.track = track }

    func play(_ song: Song) {
        track = song
        isPlaying = true
        isExpanded = true
    }
}

private struct Song: Identifiable, Equatable {
    let id: Int
    let title: String
    let artist: String
    let tint: Color
}

private enum Section: Int, CaseIterable, Identifiable {
    case listenNow, browse, library
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .listenNow: "Listen Now"
        case .browse: "Browse"
        case .library: "Library"
        }
    }
    var icon: String {
        switch self {
        case .listenNow: "play.circle.fill"
        case .browse: "square.grid.2x2.fill"
        case .library: "square.stack.fill"
        }
    }
}

private struct AuroraApp: View {
    @State private var player = Player(track: .catalog[0])
    @State private var isMenuOpen = false
    @State private var section: Section = .listenNow

    @Environment(\.designTheme) private var theme

    var body: some View {
        TabView(selection: $section) {
            ForEach(Section.allCases) { section in
                Tab(section.title, systemImage: section.icon, value: section) {
                    host(for: section)
                }
            }
        }
        .tint(player.track.tint)
        // Applied AROUND the whole TabView so the menu carries the *entire* app
        // — tab bar included — as it slides, instead of only pushing one tab's
        // content. (A drawer applied inside a tab leaves the tab bar behind.)
        .drawer(.leading, isPresented: $isMenuOpen) {
            SideMenu(section: $section, isMenuOpen: $isMenuOpen, player: player)
        }
        // Opt-in native Liquid Glass backdrop (off by default). `.over` frosts
        // the content as it reveals; `.under` keeps it crisp on a glass base.
        .drawerGlass(.regular, placement: .over)
        // Opt-in depth: the content reads as a raised sheet over the menu.
        .drawerElevation(theme.elevation.lg)
    }

    // NavigationStack + toolbar menu button, wrapped by the permanent player.
    @ViewBuilder
    private func host(for section: Section) -> some View {
        NavigationStack {
            SongList(section: section, player: player)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Menu", systemImage: "line.3.horizontal") {
                            isMenuOpen = true
                        }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    // Reserve room so content can scroll clear of the mini bar.
                    Color.clear.frame(height: 76)
                }
        }
        // Hide the tab bar while expanded so the full-bleed sheet truly covers
        // everything (the way Apple Music does), and bring it back on collapse.
        .toolbar(player.isExpanded ? .hidden : .automatic, for: .tabBar)
        .animation(.snappy(duration: 0.42), value: player.isExpanded)
        .morphingContainer(isExpanded: $player.isExpanded) {
            MiniPlayer(player: player)
        } expanded: {
            NowPlayingSheet(player: player)
        }
        .morphingContainerCornerRadius(mini: 22, expanded: 48)
        // Surface fill tracks the current song's colour.
        .morphingContainerBackground(player.track.tint.gradient)
        .morphingContainerElevation(theme.elevation.lg)
        .morphingContainerAnimation(.snappy(duration: 0.42))
    }
}

// MARK: Screens

private struct SongList: View {
    let section: Section
    @Bindable var player: Player

    var body: some View {
        List(Song.catalog) { song in
            Button {
                withAnimation(.snappy(duration: 0.42)) { player.play(song) }
            } label: {
                HStack(spacing: 12) {
                    Artwork(tint: song.tint, radius: 10).frame(width: 52, height: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(song.title).font(.body)
                        Text(song.artist).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if player.track == song {
                        Image(systemName: "waveform").foregroundStyle(.tint)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .navigationTitle(section.title)
    }
}

private struct SideMenu: View {
    @Binding var section: Section
    @Binding var isMenuOpen: Bool
    @Bindable var player: Player

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                Circle().fill(player.track.tint.gradient).frame(width: 52, height: 52)
                    .overlay { Text("K").font(.title2.bold()).foregroundStyle(.white) }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kiefer").font(.headline)
                    Text("Aurora+ member").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 20)

            ForEach(Section.allCases) { item in
                Button {
                    section = item
                    isMenuOpen = false
                } label: {
                    Label(item.title, systemImage: item.icon)
                        .fontWeight(section == item ? .semibold : .regular)
                        .foregroundStyle(section == item ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
            }

            Divider().padding(.vertical, 12)

            ForEach(["Settings": "gearshape", "Sign Out": "rectangle.portrait.and.arrow.right"].sorted(by: { $0.key < $1.key }), id: \.key) { title, icon in
                Label(title, systemImage: icon)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 10)
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: Player surfaces

private struct MiniPlayer: View {
    @Bindable var player: Player

    var body: some View {
        HStack(spacing: 12) {
            Artwork(tint: player.track.tint, radius: 10).frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 1) {
                Text(player.track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(player.track.artist).font(.caption).lineLimit(1).opacity(0.8)
            }
            Spacer(minLength: 8)
            Button { player.isPlaying.toggle() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
            }
            Button {} label: { Image(systemName: "forward.fill") }
        }
        .font(.title3)
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity)
    }
}

private struct NowPlayingSheet: View {
    @Bindable var player: Player
    @Environment(\.morphProgress) private var progress

    var body: some View {
        VStack(spacing: 24) {
            Capsule().fill(.white.opacity(0.5)).frame(width: 40, height: 5).padding(.top, 10)

            Artwork(tint: player.track.tint, radius: 24)
                .aspectRatio(1, contentMode: .fit)
                .shadow(color: .black.opacity(0.35), radius: 30, y: 16)
                .padding(.horizontal, 36)
                .scaleEffect(0.7 + 0.3 * progress)

            VStack(spacing: 6) {
                Text(player.track.title).font(.title.bold())
                Text(player.track.artist).font(.title3).opacity(0.8)
            }

            VStack(spacing: 6) {
                Capsule().fill(.white.opacity(0.25)).frame(height: 6)
                    .overlay(alignment: .leading) {
                        Capsule().fill(.white).frame(width: 130, height: 6)
                    }
                HStack {
                    Text("1:24")
                    Spacer()
                    Text("-2:11")
                }
                .font(.caption).opacity(0.7)
            }
            .padding(.horizontal, 36)

            HStack(spacing: 40) {
                Image(systemName: "backward.fill")
                Button { player.isPlaying.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 64))
                }
                Image(systemName: "forward.fill")
            }
            .font(.system(size: 30))

            Spacer()
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(progress)
    }
}

private struct Artwork: View {
    let tint: Color
    var radius: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(tint.gradient)
            .overlay {
                Image(systemName: "music.note")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
            }
    }
}

private extension Song {
    static let catalog: [Song] = [
        Song(id: 0, title: "Midnight City", artist: "M83", tint: Color(red: 0.36, green: 0.20, blue: 0.62)),
        Song(id: 1, title: "Redbone", artist: "Childish Gambino", tint: Color(red: 0.72, green: 0.32, blue: 0.16)),
        Song(id: 2, title: "Instant Crush", artist: "Daft Punk", tint: Color(red: 0.15, green: 0.42, blue: 0.55)),
        Song(id: 3, title: "The Less I Know", artist: "Tame Impala", tint: Color(red: 0.55, green: 0.16, blue: 0.36)),
        Song(id: 4, title: "Nightcall", artist: "Kavinsky", tint: Color(red: 0.18, green: 0.20, blue: 0.42)),
        Song(id: 5, title: "Solar Sailer", artist: "Daft Punk", tint: Color(red: 0.12, green: 0.48, blue: 0.44)),
        Song(id: 6, title: "Genesis", artist: "Grimes", tint: Color(red: 0.50, green: 0.24, blue: 0.56)),
    ]
}

#Preview("Advanced") {
    AuroraApp()
}
#endif
