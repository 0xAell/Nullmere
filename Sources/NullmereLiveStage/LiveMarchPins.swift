import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import NullmereLive

/// A caption for traffic already visible on the map. A group always
/// names its first army. The number at its end counts the others.
public struct LiveMarchPin: Equatable, Identifiable, Sendable {
    public let label: LiveArmyLabel
    public let arrow: String
    public let activity: String
    public let box: CGRect
    public fileprivate(set) var count: Int
    public var id: UInt64 { label.id }
    public var point: CGPoint { CGPoint(x: box.midX, y: box.midY) }
    public var badge: String { label.foe ? "!" : label.own ? "You" : label.ally ? "Ally" : "" }
    public var caption: String {
        let prefix = "Your army · "
        let name = label.own && label.words.hasPrefix(prefix) ? "· " + String(label.words.dropFirst(prefix.count)) + " troops" : label.words
        let action = !arrow.isEmpty && activity.hasPrefix("March ") ? String(activity.dropFirst(6)) : activity
        return [badge, arrow, action, name, count > 1 ? "+\(count - 1)" : ""].filter { !$0.isEmpty }.joined(separator: " ")
    }

    static func direction(dx: Double, dy: Double) -> Int? {
        guard dx.isFinite, dy.isFinite, dx * dx + dy * dy > 0.0001 else { return nil }
        return (Int((atan2(dy, dx) * 4 / .pi).rounded()) + 8) % 8
    }
}

extension LiveSession {
    /// Speak a compass direction, independent of a rotated view. The
    /// drawing uses the very same leg, projected into the current camera.
    func marchLeg(_ march: LiveMarch, at time: Double) -> LiveHex? {
        guard !reconnecting, !march.stands, time >= Double(march.departed), time < Double(march.arrives),
              march.route.count > 1 else { return nil }
        let index = Int(march.progress(at: time) * Double(march.route.count - 1))
        return march.route[min(index + 1, march.route.count - 1)]
    }

    func marchActivity(_ march: LiveMarch, own: Bool, at time: Double) -> String {
        if reconnecting { return "Last seen" }
        switch march.state {
        case LiveMarch.working: return "Working"
        case LiveMarch.fighting: return "Fighting"
        case LiveMarch.mustering: return "Forming"
        case LiveMarch.waiting: return "Waiting"
        default:
            if time < Double(march.departed) { return "Ready" }
            if time >= Double(march.arrives) { return "Arriving" }
            let movement = march.state == LiveMarch.returning ? "Home" : "March"
            return own ? "\(movement) \(LiveWords.clock(march.arrives - Int(time)))" : movement
        }
    }

    func spokenMarch(_ march: LiveMarch, own: Bool, at time: Double) -> String {
        let activity = marchActivity(march, own: own, at: time)
        let at = march.position(at: time)
        guard let next = marchLeg(march, at: time)?.centre,
              let index = LiveMarchPin.direction(dx: next.x - at.x, dy: next.y - at.y) else { return activity }
        return activity + ", heading " + ["east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast"][index]
    }

    /// Keep incoming threats and the player's own march readable first.
    /// In tight quarters use a nearby stack count rather than drawing one
    /// name through another. Rendering never changes which hex a tap picks.
    public func armyPins(in size: CGSize) -> [LiveMarchPin] {
        guard phase == .playing, size.width >= 96, size.height >= 22 else { return [] }
        let time = now
        func rank(_ label: LiveArmyLabel) -> Int { label.foe ? 0 : label.own ? 1 : label.ally ? 2 : 3 }
        let labels = armyLabels(in: size, at: time).sorted { (rank($0), $0.id) < (rank($1), $1.id) }
        guard !labels.isEmpty else { return [] }
        let width = min(size.width - 8, camera.scale < 40 ? 164 : 202)
        var occupied = cityLabels(in: size).map { CGRect(x: $0.point.x - 72, y: $0.point.y - 10, width: 144, height: 20) }
        occupied += markLabels(in: size).map { CGRect(x: $0.point.x - 88, y: $0.point.y - 10, width: 176, height: 20) }
        // The terrain remains interactive below the captions. Leave the
        // actual gate, city and march centres visible as well as tappable.
        func protect(_ point: CGPoint) {
            occupied.append(CGRect(x: point.x - 7, y: point.y - 7, width: 14, height: 14))
        }
        for gate in world.gates.values {
            if let point = viewPoint(of: gate.hex, in: size) { protect(point) }
        }
        for city in world.cities.values {
            if let point = viewPoint(of: city.hex, in: size) { protect(point) }
        }
        for label in labels {
            protect(CGPoint(x: label.point.x, y: label.point.y + Self.armyLift))
        }
        var pins: [LiveMarchPin] = []
        for label in labels {
            guard let march = world.marches[label.id] else { continue }
            let anchor = label.point
            if let i = pins.firstIndex(where: {
                rank($0.label) == rank(label) && abs($0.label.point.x - anchor.x) < 12 && abs($0.label.point.y - anchor.y) < 12
            }) {
                pins[i].count += 1
                continue
            }
            let x = min(max(4, anchor.x - width / 2), size.width - width - 4)
            var box: CGRect?
            for shift: CGFloat in [0, -23, 46, -46, 69, -69, 92, -92, 115, -115] {
                let candidate = CGRect(x: x, y: anchor.y - 10 + shift, width: width, height: 20)
                if candidate.minY >= 1 && candidate.maxY <= size.height - 1 && !occupied.contains(where: { $0.intersects(candidate) }) {
                    box = candidate
                    break
                }
            }
            guard let box else {
                // A last resort only when another army already fills this neighbourhood.
                if let i = pins.firstIndex(where: { abs($0.point.x - anchor.x) <= width / 2 && abs($0.point.y - anchor.y) < 90 }) {
                    pins[i].count += 1
                }
                continue
            }
            var arrow = ""
            if let next = marchLeg(march, at: time), let toward = viewPoint(of: next, in: size),
               let index = LiveMarchPin.direction(dx: toward.x - anchor.x, dy: toward.y - anchor.y - Self.armyLift) {
                arrow = ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][index]
            }
            let activity = marchActivity(march, own: label.own, at: time)
            pins.append(LiveMarchPin(label: label, arrow: arrow, activity: activity, box: box, count: 1))
            occupied.append(box)
        }
        return pins
    }
}
