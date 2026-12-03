import SwiftUI
import MahjongCore

/// A hand from the closest-hands strip laid out with the player's own tiles: each part of it
/// with the tiles already in place, the ones still to come outlined, and the tiles the hand
/// cannot use. Opened by pressing a hand in the strip, in every rule set.
public struct SheetHandView: View {
    @Environment(\.look) private var look
    var name: String
    /// Nil once the sets on the table have ruled the hand out.
    var layout: HandLayout?
    var close: (() -> Void)?
    /// Whether this is the hand the player is aiming for. Nil where there is no choosing (the
    /// hand is only being shown).
    var aiming: Binding<Bool>?

    /// The width of a tile; everything else follows from it.
    var tile: CGFloat = 24
    @Environment(\.colorScheme) private var scheme
    /// Tiles still to come are marked in this colour, in the heading and round each one. It is
    /// darker on a light background, where plain orange is hard to read as text.
    private var toCome: Color { scheme == .dark ? .orange : Color(red: 0.76, green: 0.36, blue: 0) }

    public init(name: String, layout: HandLayout?, tile: CGFloat = 24, aiming: Binding<Bool>? = nil, close: (() -> Void)? = nil) {
        self.name = name
        self.layout = layout
        self.tile = tile
        self.aiming = aiming
        self.close = close
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(name).font(.headline)
                if let layout {
                    Text(Self.distance(layout.away))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(toCome)
                        .accessibilityIdentifier("sheet-hand-away")
                }
                Spacer(minLength: 4)
                if let close {
                    Button(action: close) {
                        Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                    .accessibilityIdentifier("sheet-hand-close")
                }
            }
            if let card = layout?.card {
                // American: the line as the card writes it.
                CardPatternText(hand: card, size: 15)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let layout {
                Text(layout.text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let layout {
                Flow(spacing: 10, lineSpacing: 8) {
                    ForEach(Array(layout.groups.enumerated()), id: \.offset) { _, group in part(group) }
                }
                if !layout.spare.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("No use to this hand").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Flow(spacing: 1.5, lineSpacing: 2) {
                            ForEach(Array(layout.spare.enumerated()), id: \.offset) { _, face in
                                TileView(face: face, width: tile * 0.85, style: look.tiles)
                            }
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("No use to this hand: " + names(layout.spare))
                    .accessibilityIdentifier("sheet-hand-spare")
                }
                Text(layout.away == 0
                     ? "Every tile is in place."
                     : "Tiles outlined in orange are still to come. This is the nearest way to make the hand with your tiles; there can be others just as near.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let aiming { aimBox(aiming) }
            } else {
                Text("The sets you have on the table rule this hand out.")
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        // Room for a dozen tiles in a row, which keeps most hands to two or three rows.
        .frame(width: (tile * 14.3).rounded(), alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sheet-hand")
    }

    /// The box that chooses this hand as the one to play for.
    private func aimBox(_ aiming: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Divider()
            Button { aiming.wrappedValue.toggle() } label: {
                HStack(spacing: 7) {
                    Image(systemName: aiming.wrappedValue ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        // Its own green: the app's tint is the table's pale accent, which
                        // does not show on the panel's plain background.
                        .foregroundStyle(aiming.wrappedValue ? Color(red: 0.13, green: 0.55, blue: 0.33) : .secondary)
                    Text("Aim for this hand").font(.subheadline.weight(.semibold))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(aiming.wrappedValue ? [.isSelected] : [])
            .accessibilityIdentifier("aim-box")
            Text("Keeps your tiles in this hand's order and fades the ones it has no use for, until you untick this, choose another hand or the hand ends. A faded tile is one this hand does not need. It is not necessarily a safe one to throw.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 2)
    }

    nonisolated static func distance(_ away: Int) -> String {
        switch away {
        case 0: "complete"
        case 1: "1 tile away"
        default: "\(away) tiles away"
        }
    }

    // MARK: Parts

    private func part(_ group: HandLayout.Group) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Flow(spacing: 1.5, lineSpacing: 2) {
                ForEach(Array(group.slots.enumerated()), id: \.offset) { _, slot in
                    switch slot {
                    case .held(let face): TileView(face: face, width: tile, style: look.tiles)
                    case .missing(let face): wanted(face, width: tile)
                    case .oneOf(let faces): choice(nil, [faces])
                    case .blank: unknown
                    }
                }
                if group.anyCount > 0 { choice("any \(group.anyCount) of", [group.anyOf]) }
                if !group.either.isEmpty { choice(nil, group.either) }
            }
            let caption = group.word + (group.onTable ? ", on the table" : "")
            if !group.word.isEmpty {
                Text(caption).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spoken(group, american: look.american))
    }

    /// A tile still to come: drawn faintly, with a broken line round it.
    private func wanted(_ face: TileFace, width: CGFloat) -> some View {
        TileView(face: face, width: width, style: look.tiles)
            .opacity(0.45)
            .overlay {
                RoundedRectangle(cornerRadius: width * 0.16)
                    .strokeBorder(toCome, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
            }
    }

    /// A tile still to come that could be any of a great many.
    private var unknown: some View {
        RoundedRectangle(cornerRadius: tile * 0.16)
            .strokeBorder(toCome, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
            .frame(width: tile, height: TileView.height(for: tile))
            .overlay { Text("?").font(.system(size: tile * 0.6, weight: .semibold)).foregroundStyle(toCome) }
    }

    /// Tiles still to come where there is a choice: each way of filling the gap, with "or" between.
    private func choice(_ label: String?, _ ways: [[TileFace]]) -> some View {
        let small = tile * 0.8
        // One tile from a list reads "5 or 8"; whole sets are kept apart the same way.
        let single = ways.count == 1 && label == nil
        let options: [[TileFace]] = single ? ways[0].map { [$0] } : ways
        return HStack(spacing: 3) {
            if let label { Text(label).font(.caption2.weight(.semibold)).foregroundStyle(toCome) }
            ForEach(Array(options.enumerated()), id: \.offset) { at, faces in
                if at > 0 { Text("or").font(.caption2.weight(.semibold)).foregroundStyle(toCome) }
                HStack(spacing: 1) {
                    ForEach(Array(faces.enumerated()), id: \.offset) { _, face in
                        TileView(face: face, width: small, style: look.tiles).opacity(0.55)
                    }
                }
            }
        }
        .padding(.horizontal, 3)
        .frame(height: TileView.height(for: tile))
        .overlay {
            RoundedRectangle(cornerRadius: tile * 0.16)
                .strokeBorder(toCome, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
        }
    }

    private func names(_ faces: [TileFace]) -> String {
        faces.map { $0.name(american: look.american) }.joined(separator: ", ")
    }

    /// One part of the hand in words, for VoiceOver.
    nonisolated static func spoken(_ group: HandLayout.Group, american: Bool = false) -> String {
        func names(_ faces: [TileFace], _ joiner: String = ", ") -> String {
            faces.map { $0.name(american: american) }.joined(separator: joiner)
        }
        var held: [TileFace] = []
        var needs: [String] = []
        var unknown = 0
        for slot in group.slots {
            switch slot {
            case .held(let face): held.append(face)
            case .missing(let face): needs.append(face.name(american: american))
            case .oneOf(let faces): needs.append(names(faces, " or "))
            case .blank: unknown += 1
            }
        }
        if group.anyCount > 0 { needs.append("any \(group.anyCount) of " + names(group.anyOf)) }
        if !group.either.isEmpty { needs.append(group.either.map { names($0) }.joined(separator: ", or ")) }
        if unknown > 0 { needs.append(unknown == 1 ? "1 more tile" : "\(unknown) more tiles") }
        var out = group.word.isEmpty ? "" : group.word + (group.onTable ? ", on the table" : "") + ": "
        out += held.isEmpty ? "nothing yet" : names(held)
        if !needs.isEmpty { out += ". Still to come: " + needs.joined(separator: "; ") }
        return out
    }
}

/// Lays views out in rows, starting a new row when the next view will not fit.
struct Flow: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? .infinity, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(bounds.width, subviews)
        for (i, view) in subviews.enumerated() {
            view.place(at: CGPoint(x: bounds.minX + rows.frames[i].minX, y: bounds.minY + rows.frames[i].minY), anchor: .topLeading,
                       proposal: ProposedViewSize(rows.frames[i].size))
        }
    }

    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(ProposedViewSize(width: width.isFinite ? width : nil, height: nil))
            if x > 0 && x + size.width > width + 0.5 {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            widest = max(widest, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (CGSize(width: widest, height: y + rowHeight), frames)
    }
}
