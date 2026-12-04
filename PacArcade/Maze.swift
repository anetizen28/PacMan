import CoreGraphics

enum Direction: CaseIterable {
    case up, down, left, right, none

    /// Сетка: ось Y направлена вниз (как в строках карты).
    var dx: CGFloat {
        switch self {
        case .left: return -1
        case .right: return 1
        default: return 0
        }
    }

    var dy: CGFloat {
        switch self {
        case .up: return -1
        case .down: return 1
        default: return 0
        }
    }

    var ix: Int { Int(dx) }
    var iy: Int { Int(dy) }

    var opposite: Direction {
        switch self {
        case .up: return .down
        case .down: return .up
        case .left: return .right
        case .right: return .left
        case .none: return .none
        }
    }
}

struct GridPoint: Hashable {
    var x: Int
    var y: Int
}

struct WallVertex: Hashable {
    let x: Int
    let y: Int
}

/// Тайловая карта 28×31.
/// '#' стена, '.' точка, 'o' энерджайзер, '-' дверца дома призраков, ' ' пустой проход.
enum Maze {
    static let cols = 28
    static let rows = 31
    static let tunnelRow = 14

    static let layout: [String] = [
        "############################",
        "#............##............#",
        "#.####.#####.##.#####.####.#",
        "#o####.#####.##.#####.####o#",
        "#.####.#####.##.#####.####.#",
        "#..........................#",
        "#.####.##.########.##.####.#",
        "#.####.##.########.##.####.#",
        "#......##....##....##......#",
        "######.##### ## #####.######",
        "######.##### ## #####.######",
        "######.##          ##.######",
        "######.## ###--### ##.######",
        "######.## #      # ##.######",
        "      .   #      #   .      ",
        "######.## #      # ##.######",
        "######.## ######## ##.######",
        "######.##          ##.######",
        "######.## ######## ##.######",
        "######.## ######## ##.######",
        "#............##............#",
        "#.####.#####.##.#####.####.#",
        "#.####.#####.##.#####.####.#",
        "#o..##.......  .......##..o#",
        "###.##.##.########.##.##.###",
        "###.##.##.########.##.##.###",
        "#......##....##....##......#",
        "#.##########.##.##########.#",
        "#.##########.##.##########.#",
        "#..........................#",
        "############################"
    ]

    private static let grid: [[Character]] = layout.map { Array($0) }

    static func char(_ x: Int, _ y: Int) -> Character? {
        guard y >= 0, y < rows, x >= 0, x < cols else { return nil }
        return grid[y][x]
    }

    static func isWall(_ x: Int, _ y: Int) -> Bool {
        char(x, y) == "#"
    }

    /// Проходимость для Пакмана и призраков (дверца не проходима — ею управляет логика дома).
    /// Выход за левый/правый край в ряду тоннеля разрешён.
    static func isPassable(_ x: Int, _ y: Int) -> Bool {
        if y == tunnelRow && (x < 0 || x >= cols) { return true }
        guard let c = char(x, y) else { return false }
        return c != "#" && c != "-"
    }

    /// Четыре клетки, где призраки в обычных режимах не могут повернуть вверх.
    static func isNoUp(_ x: Int, _ y: Int) -> Bool {
        (x == 12 || x == 15) && (y == 11 || y == 23)
    }

    static func isTunnel(_ x: Int, _ y: Int) -> Bool {
        y == tunnelRow && (x <= 5 || x >= 22)
    }

    // MARK: Контуры стен

    /// Замкнутые контуры границ стен (вершины в узлах сетки, Y вниз), только угловые точки.
    static let outlineLoops: [[WallVertex]] = buildOutlineLoops()

    private static func buildOutlineLoops() -> [[WallVertex]] {
        var edges: [WallVertex: [WallVertex]] = [:]

        func add(_ a: WallVertex, _ b: WallVertex) {
            edges[a, default: []].append(b)
        }

        for y in 0..<rows {
            for x in 0..<cols where isWall(x, y) {
                if !isWall(x, y - 1) { add(WallVertex(x: x, y: y), WallVertex(x: x + 1, y: y)) }
                if !isWall(x + 1, y) { add(WallVertex(x: x + 1, y: y), WallVertex(x: x + 1, y: y + 1)) }
                if !isWall(x, y + 1) { add(WallVertex(x: x + 1, y: y + 1), WallVertex(x: x, y: y + 1)) }
                if !isWall(x - 1, y) { add(WallVertex(x: x, y: y + 1), WallVertex(x: x, y: y)) }
            }
        }

        var loops: [[WallVertex]] = []
        let starts = edges.keys.sorted { ($0.y, $0.x) < ($1.y, $1.x) }

        for start in starts {
            while let list = edges[start], !list.isEmpty {
                var rest = list
                var next = rest.removeFirst()
                edges[start] = rest
                var loop = [start]
                while next != start {
                    loop.append(next)
                    guard var l = edges[next], !l.isEmpty else { break }
                    let n = l.removeFirst()
                    edges[next] = l
                    next = n
                }
                loops.append(simplify(loop))
            }
        }
        return loops
    }

    private static func simplify(_ loop: [WallVertex]) -> [WallVertex] {
        let n = loop.count
        guard n > 3 else { return loop }
        var out: [WallVertex] = []
        for i in 0..<n {
            let prev = loop[(i + n - 1) % n]
            let cur = loop[i]
            let next = loop[(i + 1) % n]
            let ax = cur.x - prev.x, ay = cur.y - prev.y
            let bx = next.x - cur.x, by = next.y - cur.y
            if ax != bx || ay != by { out.append(cur) }
        }
        return out
    }
}
