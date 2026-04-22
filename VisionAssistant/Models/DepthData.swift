import Foundation

struct DepthGrid {
    static let rows = 5
    static let cols = 5

    /// Row-major 5x5 depth values in meters.
    /// Row 0 = top of frame, Row 4 = bottom. Col 0 = left, Col 4 = right.
    var samples: [[Float]]

    static let zero = DepthGrid(
        samples: Array(repeating: Array(repeating: Float(0), count: cols), count: rows)
    )

    var center: Float { samples[Self.rows / 2][Self.cols / 2] }
    var left: Float   { samples[Self.rows / 2][1] }
    var right: Float  { samples[Self.rows / 2][Self.cols - 2] }

    var minimumDistance: Float {
        let all = samples.flatMap { $0 }.filter { $0 > 0 }
        return all.min() ?? Float.greatestFiniteMagnitude
    }

    /// Effective distance for obstacle alerting, weighted by how centered each cell is.
    /// Center column = actual distance, edges = inflated so they need to be much closer
    /// before triggering alerts.
    ///
    ///   Column weights (multiplied onto the raw depth):
    ///     far-left(0) = 3.0×   left(1) = 1.6×   center(2) = 1.0×   right(3) = 1.6×   far-right(4) = 3.0×
    ///   Row weights:
    ///     top(0) = 2.0×   upper(1) = 1.3×   middle(2) = 1.0×   lower(3) = 1.3×   bottom(4) = 2.0×
    var pathDistance: Float {
        let colWeights: [Float] = [3.0, 1.6, 1.0, 1.6, 3.0]
        let rowWeights: [Float] = [2.0, 1.3, 1.0, 1.3, 2.0]

        var best: Float = .greatestFiniteMagnitude
        for r in 0..<Self.rows {
            for c in 0..<Self.cols {
                let raw = samples[r][c]
                guard raw > 0 else { continue }
                let effective = raw * colWeights[c] * rowWeights[r]
                if effective < best { best = effective }
            }
        }
        return best
    }

    /// Closest reading in each of the three UI zones (left third, center third, right third).
    var zoneMinimums: (left: Float, center: Float, right: Float) {
        let leftCols  = 0..<2
        let midCols   = 2..<3
        let rightCols = 3..<5

        func zoneMin(_ colRange: Range<Int>) -> Float {
            var best: Float = .greatestFiniteMagnitude
            for r in 0..<DepthGrid.rows {
                for c in colRange {
                    let v = samples[r][c]
                    if v > 0 && v < best { best = v }
                }
            }
            return best == .greatestFiniteMagnitude ? 0 : best
        }
        return (zoneMin(leftCols), zoneMin(midCols), zoneMin(rightCols))
    }

    private static let rowLabels = ["top", "upper", "middle", "lower", "bottom"]
    private static let colLabels = ["far-left", "left", "center", "right", "far-right"]

    /// Human-readable grid for the AI prompt.
    var asTextGrid: String {
        var lines: [String] = []
        lines.append("Depth grid (5×5) from LiDAR — distances in meters:")
        lines.append("Columns: far-left | left | center | right | far-right")
        for r in 0..<DepthGrid.rows {
            let vals = (0..<DepthGrid.cols).map { c -> String in
                let v = samples[r][c]
                return v > 0 ? String(format: "%.2f", v) : "  —  "
            }
            lines.append("\(Self.rowLabels[r].padding(toLength: 8, withPad: " ", startingAt: 0)): \(vals.joined(separator: " | "))")
        }
        lines.append("Nearest obstacle overall: \(minimumDistance > 0 && minimumDistance < Float.greatestFiniteMagnitude ? String(format: "%.2f", minimumDistance) + "m" : "none")")
        return lines.joined(separator: "\n")
    }
}

typealias DepthSummary = DepthGrid

enum ObstacleProximity {
    case clear
    case far
    case nearby
    case critical

    var label: String {
        switch self {
        case .clear: return "Clear"
        case .far: return "Detected"
        case .nearby: return "Caution"
        case .critical: return "STOP"
        }
    }
}
