import SpriteKit
import UIKit

final class GameScene: SKScene {
    // MARK: Геометрия

    static let T: CGFloat = 16          // размер тайла в единицах сцены
    static let pad: CGFloat = 4         // поле вокруг лабиринта
    static let sceneSize = CGSize(
        width: CGFloat(Maze.cols) * T + 2 * pad,
        height: CGFloat(Maze.rows) * T + 2 * pad
    )

    private static let baseSpeed = 9.47  // тайлов/сек при 100% (75.75 px/s при тайле 8 px)

    weak var store: GameStore?
    var userPaused = false

    // MARK: Типы

    private enum Phase { case ready, playing, freeze, dying, levelClear, gameOver }

    private struct LevelSpeed {
        var pac: Double
        var ghost: Double
        var tunnel: Double
        var pacFright: Double
        var ghostFright: Double
    }

    // MARK: Узлы

    private let world = SKNode()
    private let dotLayer = SKNode()
    private let actorLayer = SKNode()
    private let fxLayer = SKNode()
    private var wallOuter = SKShapeNode()
    private var wallInner = SKShapeNode()
    private let readyLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    private let gameOverLabel = SKLabelNode(fontNamed: "Menlo-Bold")

    private var dotNodes: [[SKNode?]] = []
    private var fruitNode: SKSpriteNode?

    private let dotColor = Art.hex(0xFFB8AE)
    private let wallBlue = Art.hex(0x2121FF)

    // MARK: Актёры и состояние

    private let pac = Pac()
    private var ghosts: [Ghost] = []

    private let audio = RetroAudio.shared
    private let haptics = Haptics.shared

    private var phase: Phase = .ready
    private var lastTime: TimeInterval = 0
    private var animTime: Double = 0

    private var level = 1
    private var firstStart = true
    private var levelSpeed = GameScene.speeds(for: 1)
    private var schedule: [Double] = []
    private var modeIndex = 0
    private var modeTimer = 0.0
    private var frightTimer = 0.0
    private var frightDuration = 0.0
    private var combo = 0
    private var noDotTimer = 0.0
    private var releaseCooldown = 0.0
    private var useGlobalCounter = false
    private var globalCounter = 0

    private var dotsRemaining = 0
    private var dotsEaten = 0

    private var readyTimer = 0.0
    private var freezeTimer = 0.0
    private var frozenGhost: Ghost?
    private var dieTimer = 0.0
    private var deathStarted = false
    private var clearTimer = 0.0
    private var gameOverTimer = 0.0
    private var gameOverSent = false
    private var hideGhosts = false
    private var hidePac = false

    private var fruitTimer = 0.0
    private var fruitSpawned = 0
    private var fruitKind: FruitKind = .cherry

    // MARK: Инициализация

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .aspectFit
        anchorPoint = .zero
        backgroundColor = .black
        buildWorld()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var T: CGFloat { Self.T }

    /// Центр тайла (gx, gy) в системе координат мира (Y вверх).
    private func point(_ gx: CGFloat, _ gy: CGFloat) -> CGPoint {
        CGPoint(x: (gx + 0.5) * T, y: (CGFloat(Maze.rows) - gy - 0.5) * T)
    }

    private func buildWorld() {
        world.position = CGPoint(x: Self.pad, y: Self.pad)
        addChild(world)

        buildWalls()

        dotLayer.zPosition = 1
        world.addChild(dotLayer)
        actorLayer.zPosition = 3
        world.addChild(actorLayer)
        fxLayer.zPosition = 10
        world.addChild(fxLayer)

        pac.node.zPosition = 5
        actorLayer.addChild(pac.node)
        ghosts = GhostKind.allCases.map { Ghost(kind: $0) }
        for (i, g) in ghosts.enumerated() {
            g.node.zPosition = CGFloat(1 + i)
            actorLayer.addChild(g.node)
        }

        readyLabel.text = "READY!"
        readyLabel.fontSize = 17
        readyLabel.fontColor = Art.hex(0xFFFF00)
        readyLabel.verticalAlignmentMode = .center
        readyLabel.horizontalAlignmentMode = .center
        readyLabel.position = point(13.5, 17)
        fxLayer.addChild(readyLabel)

        gameOverLabel.text = "GAME  OVER"
        gameOverLabel.fontSize = 17
        gameOverLabel.fontColor = Art.hex(0xFF0000)
        gameOverLabel.verticalAlignmentMode = .center
        gameOverLabel.horizontalAlignmentMode = .center
        gameOverLabel.position = point(13.5, 17)
        gameOverLabel.isHidden = true
        fxLayer.addChild(gameOverLabel)
    }

    // MARK: Стены (двойные неоново-синие линии со скруглёнными углами)

    private func buildWalls() {
        let r = T * 0.4
        let path = CGMutablePath()
        for loop in Maze.outlineLoops where loop.count >= 3 {
            let pts = loop.map {
                CGPoint(x: CGFloat($0.x) * T, y: (CGFloat(Maze.rows) - CGFloat($0.y)) * T)
            }
            let n = pts.count
            path.move(to: CGPoint(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2))
            for i in 1...n {
                path.addArc(tangent1End: pts[i % n], tangent2End: pts[(i + 1) % n], radius: r)
            }
            path.closeSubpath()
        }

        wallOuter = SKShapeNode(path: path)
        wallOuter.strokeColor = wallBlue
        wallOuter.lineWidth = 4
        wallOuter.fillColor = .clear
        wallOuter.lineJoin = .round
        wallOuter.isAntialiased = true
        wallOuter.zPosition = 0
        world.addChild(wallOuter)

        wallInner = SKShapeNode(path: path)
        wallInner.strokeColor = .black
        wallInner.lineWidth = 1.6
        wallInner.fillColor = .clear
        wallInner.lineJoin = .round
        wallInner.isAntialiased = true
        wallInner.zPosition = 0.5
        world.addChild(wallInner)

        // Полупрозрачная дверца дома призраков
        let door = SKSpriteNode(color: Art.hex(0xFFB8DE), size: CGSize(width: 2 * T, height: 3))
        door.alpha = 0.65
        door.position = point(13.5, 12)
        door.zPosition = 1
        world.addChild(door)
    }

    // MARK: Точки

    private func buildDots() {
        dotLayer.removeAllChildren()
        dotNodes = Array(repeating: Array(repeating: nil, count: Maze.cols), count: Maze.rows)
        dotsRemaining = 0

        for y in 0..<Maze.rows {
            for x in 0..<Maze.cols {
                let c = Maze.char(x, y) ?? "#"
                if c == "." {
                    let n = SKSpriteNode(color: dotColor, size: CGSize(width: 4, height: 4))
                    n.position = point(CGFloat(x), CGFloat(y))
                    dotLayer.addChild(n)
                    dotNodes[y][x] = n
                    dotsRemaining += 1
                } else if c == "o" {
                    let n = SKShapeNode(circleOfRadius: 6.5)
                    n.fillColor = dotColor
                    n.strokeColor = .clear
                    n.position = point(CGFloat(x), CGFloat(y))
                    n.run(.repeatForever(.sequence([
                        .wait(forDuration: 0.18), .hide(), .wait(forDuration: 0.18), .unhide()
                    ])))
                    dotLayer.addChild(n)
                    dotNodes[y][x] = n
                    dotsRemaining += 1
                }
            }
        }
    }

    // MARK: Параметры уровней

    private static func speeds(for level: Int) -> LevelSpeed {
        switch level {
        case 1:
            return LevelSpeed(pac: 0.80, ghost: 0.75, tunnel: 0.40, pacFright: 0.90, ghostFright: 0.50)
        case 2...4:
            return LevelSpeed(pac: 0.90, ghost: 0.85, tunnel: 0.45, pacFright: 0.95, ghostFright: 0.55)
        case 5...20:
            return LevelSpeed(pac: 1.00, ghost: 0.95, tunnel: 0.50, pacFright: 1.00, ghostFright: 0.60)
        default:
            return LevelSpeed(pac: 0.90, ghost: 0.95, tunnel: 0.50, pacFright: 0.90, ghostFright: 0.60)
        }
    }

    private func configureLevel() {
        levelSpeed = Self.speeds(for: level)
        switch level {
        case 1:
            schedule = [7, 20, 7, 20, 5, 20, 5, .infinity]
        case 2...4:
            schedule = [7, 20, 7, 20, 5, 1033, 1.0 / 60.0, .infinity]
        default:
            schedule = [5, 20, 5, 20, 5, 1037, 1.0 / 60.0, .infinity]
        }
        let table: [Double] = [6, 5, 4, 3, 2, 5, 2, 2, 1, 5, 2, 1, 1, 3, 1, 1, 0, 1, 0]
        frightDuration = level - 1 < table.count ? table[level - 1] : 0
        fruitKind = FruitKind.forLevel(level)
    }

    private func elroyLimit() -> Int {
        switch level {
        case 1: return 20
        case 2: return 30
        case 3...5: return 40
        case 6...8: return 50
        case 9...11: return 60
        case 12...14: return 80
        case 15...18: return 100
        default: return 120
        }
    }

    private func elroyLevel() -> Int {
        let limit = elroyLimit()
        if dotsRemaining <= limit / 2 { return 2 }
        if dotsRemaining <= limit { return 1 }
        return 0
    }

    // MARK: Старт игры / уровня

    func startNewGame() {
        level = 1
        firstStart = true
        useGlobalCounter = false
        gameOverSent = false
        gameOverLabel.isHidden = true
        store?.level = 1
        setupLevel()
    }

    private func setupLevel() {
        configureLevel()
        buildDots()
        dotsEaten = 0
        fruitSpawned = 0
        removeFruit()
        wallOuter.removeAllActions()
        wallOuter.strokeColor = wallBlue
        resetActors()
        beginReady()
    }

    private func nextLevel() {
        level += 1
        store?.level = level
        useGlobalCounter = false
        setupLevel()
    }

    private func resetActors() {
        pac.pos = CGPoint(x: 13.5, y: 23)
        pac.dir = .left
        pac.facing = .left
        pac.desired = .left
        pac.pause = 0
        pac.isMoving = false

        for g in ghosts {
            g.frightened = false
            g.dotCounter = 0
            g.bobPhase = 0
            switch g.kind {
            case .blinky:
                g.pos = CGPoint(x: 13.5, y: 11)
                g.dir = .left
                g.state = .active
                g.dotLimit = 0
            case .pinky:
                g.pos = CGPoint(x: 13.5, y: 14)
                g.dir = .down
                g.state = .house
                g.dotLimit = 0
            case .inky:
                g.pos = CGPoint(x: 11.5, y: 14)
                g.dir = .up
                g.state = .house
                g.dotLimit = level == 1 ? 30 : 0
            case .clyde:
                g.pos = CGPoint(x: 15.5, y: 14)
                g.dir = .up
                g.state = .house
                g.dotLimit = level == 1 ? 60 : (level == 2 ? 50 : 0)
            }
        }

        modeIndex = 0
        modeTimer = schedule.first ?? 7
        frightTimer = 0
        combo = 0
        noDotTimer = 0
        releaseCooldown = 0
        globalCounter = 0
        hideGhosts = false
        hidePac = false
        frozenGhost = nil
        removeFruit()
    }

    private func beginReady() {
        phase = .ready
        readyLabel.isHidden = false
        if firstStart {
            readyTimer = 3.3
            audio.play(.start)
            firstStart = false
        } else {
            readyTimer = 1.8
        }
    }

    // MARK: Ввод

    func setDirection(_ d: Direction) {
        guard d != .none else { return }
        pac.desired = d
    }

    // MARK: Главный цикл

    override func update(_ currentTime: TimeInterval) {
        var dt = lastTime == 0 ? 0 : currentTime - lastTime
        lastTime = currentTime
        dt = min(max(dt, 0), 1.0 / 20.0)

        if !userPaused && dt > 0 {
            animTime += dt
            switch phase {
            case .ready:
                readyTimer -= dt
                if readyTimer <= 0 {
                    readyLabel.isHidden = true
                    phase = .playing
                }
            case .playing:
                updatePlaying(dt)
            case .freeze:
                freezeTimer -= dt
                if freezeTimer <= 0 {
                    phase = .playing
                    hidePac = false
                    frozenGhost = nil
                }
            case .dying:
                updateDying(dt)
            case .levelClear:
                updateLevelClear(dt)
            case .gameOver:
                gameOverTimer -= dt
                if gameOverTimer <= 0 && !gameOverSent {
                    gameOverSent = true
                    store?.finishGame()
                }
            }
        }
        updateVisuals()
    }

    private func updatePlaying(_ dt: Double) {
        noDotTimer += dt
        updateModeTimers(dt)
        updateReleases(dt)

        movePac(dt)
        if phase != .playing { return }

        for g in ghosts { updateGhost(g, dt) }
        checkCollisions()
        if phase != .playing { return }

        if fruitNode != nil {
            fruitTimer -= dt
            if fruitTimer <= 0 { removeFruit() }
        }
    }

    // MARK: Режимы призраков

    private func updateModeTimers(_ dt: Double) {
        if frightTimer > 0 {
            frightTimer -= dt
            if frightTimer <= 0 {
                frightTimer = 0
                for g in ghosts { g.frightened = false }
                combo = 0
            }
        } else {
            modeTimer -= dt
            if modeTimer <= 0 && modeIndex < schedule.count - 1 {
                modeIndex += 1
                modeTimer = schedule[modeIndex]
                for g in ghosts where g.state == .active && !g.frightened {
                    reverse(g)
                }
            }
        }
    }

    private func reverse(_ g: Ghost) {
        guard g.dir != .none else { return }
        g.dir = g.dir.opposite
    }

    private func isScatter(_ g: Ghost) -> Bool {
        if modeIndex % 2 != 0 { return false }
        if g.kind == .blinky && elroyLevel() > 0 { return false }
        return true
    }

    // MARK: Выпуск призраков из дома

    private func globalLimit(_ kind: GhostKind) -> Int {
        switch kind {
        case .pinky: return 7
        case .inky: return 17
        default: return 32
        }
    }

    private func updateReleases(_ dt: Double) {
        releaseCooldown -= dt
        guard releaseCooldown <= 0,
              let g = ghosts.first(where: { $0.state == .house }) else { return }

        var ready: Bool
        if useGlobalCounter {
            ready = globalCounter >= globalLimit(g.kind)
        } else {
            ready = g.dotCounter >= g.dotLimit
        }
        if !ready && noDotTimer >= (level < 5 ? 4.0 : 3.0) {
            ready = true
            noDotTimer = 0
        }
        if ready { releaseGhost(g) }
    }

    private func releaseGhost(_ g: Ghost) {
        g.state = .leaving
        releaseCooldown = 0.45
        if useGlobalCounter && g.kind == .clyde && globalCounter >= 32 {
            useGlobalCounter = false
        }
    }

    // MARK: Движение

    /// Универсальное продвижение по сетке: решения о повороте принимаются в центрах тайлов.
    private func advance(_ a: Actor, distance: CGFloat, decide: (Actor) -> Void) {
        var d = distance
        var guardCount = 0
        while d > 0.0001 && guardCount < 10 {
            guardCount += 1
            if a.isAtCenter {
                decide(a)
                if a.dir == .none { return }
            }
            let toNext = a.distanceToNextCenter()
            let step = min(d, toNext)
            a.pos.x += a.dir.dx * step
            a.pos.y += a.dir.dy * step
            d -= step
            if step >= toNext - 0.00001 { a.snapToCenter() }
            a.wrapTunnel()
        }
    }

    // MARK: Пакман

    private func canMove(from t: GridPoint, _ d: Direction) -> Bool {
        guard d != .none else { return false }
        return Maze.isPassable(t.x + d.ix, t.y + d.iy)
    }

    private func decidePac(_ a: Actor) {
        let t = pac.tile
        let before = pac.dir
        if canMove(from: t, pac.desired) {
            pac.dir = pac.desired
        } else if !canMove(from: t, pac.dir) {
            pac.dir = .none
        }
        if pac.dir != .none {
            pac.facing = pac.dir
            if before != .none && pac.dir != before && pac.dir != before.opposite {
                haptics.play(.turn)
            }
        }
    }

    /// Небольшое «прощение» поздней команды: поворот в пределах 0.3 тайла после центра перекрёстка.
    private func tryLateTurn() {
        guard pac.dir != .none, pac.desired != .none,
              pac.desired != pac.dir, pac.desired != pac.dir.opposite else { return }
        let cx = pac.pos.x.rounded()
        let cy = pac.pos.y.rounded()
        let dist = abs(pac.pos.x - cx) + abs(pac.pos.y - cy)
        guard dist > 0.001 && dist <= 0.3 else { return }
        let passed = (pac.pos.x - cx) * pac.dir.dx + (pac.pos.y - cy) * pac.dir.dy > 0
        guard passed,
              Maze.isPassable(Int(cx) + pac.desired.ix, Int(cy) + pac.desired.iy) else { return }
        pac.pos = CGPoint(x: cx, y: cy)
        pac.dir = pac.desired
        pac.facing = pac.desired
        haptics.play(.turn)
    }

    private func movePac(_ dt: Double) {
        var t = dt
        if pac.pause > 0 {
            let used = min(pac.pause, t)
            pac.pause -= used
            t -= used
        }

        // Разворот на 180° возможен в любой момент
        if pac.dir != .none && pac.desired == pac.dir.opposite {
            pac.dir = pac.desired
            pac.facing = pac.desired
        }
        tryLateTurn()

        let pct = frightTimer > 0 ? levelSpeed.pacFright : levelSpeed.pac
        let speed = Self.baseSpeed * pct
        advance(pac, distance: CGFloat(speed * t)) { [unowned self] a in
            self.decidePac(a)
        }
        pac.isMoving = pac.dir != .none

        eatDotAtPacTile()
        checkFruit()
    }

    private func eatDotAtPacTile() {
        guard phase == .playing else { return }
        let t = pac.tile
        guard t.x >= 0, t.x < Maze.cols, t.y >= 0, t.y < Maze.rows,
              let node = dotNodes[t.y][t.x] else { return }

        dotNodes[t.y][t.x] = nil
        node.removeFromParent()
        let isEnergizer = Maze.char(t.x, t.y) == "o"
        dotsRemaining -= 1
        dotsEaten += 1

        if isEnergizer {
            store?.addScore(50)
            pac.pause += 3.0 / 60.0
            eatEnergizer()
        } else {
            store?.addScore(10)
            pac.pause += 1.0 / 60.0
            audio.playWaka()
        }
        onDotEaten()

        if dotsRemaining == 0 { startLevelClear() }
    }

    private func onDotEaten() {
        noDotTimer = 0
        if useGlobalCounter {
            globalCounter += 1
        } else if let g = ghosts.first(where: { $0.state == .house }) {
            g.dotCounter += 1
        }
        if dotsEaten == 70 && fruitSpawned == 0 {
            spawnFruit()
        } else if dotsEaten == 170 && fruitSpawned == 1 {
            spawnFruit()
        }
    }

    private func eatEnergizer() {
        audio.play(.energizer)
        haptics.play(.energizer)
        combo = 0
        if frightDuration > 0 {
            frightTimer = frightDuration
            for g in ghosts where g.state != .eaten && g.state != .entering {
                g.frightened = true
                if g.state == .active { reverse(g) }
            }
        } else {
            for g in ghosts where g.state == .active { reverse(g) }
        }
    }

    // MARK: Призраки

    private func ghostSpeed(_ g: Ghost) -> Double {
        if g.state == .eaten { return 13.0 }
        var pct = levelSpeed.ghost
        if g.kind == .blinky && g.state == .active && !g.frightened {
            pct += Double(elroyLevel()) * 0.05
        }
        if g.frightened { pct = levelSpeed.ghostFright }
        let t = g.tile
        if Maze.isTunnel(t.x, t.y) { pct = levelSpeed.tunnel }
        return Self.baseSpeed * pct
    }

    private func updateGhost(_ g: Ghost, _ dt: Double) {
        switch g.state {
        case .house, .leaving, .entering:
            updateHouseMotion(g, dt)
        case .active, .eaten:
            let speed = ghostSpeed(g)
            advance(g, distance: CGFloat(speed * dt)) { [unowned self] a in
                self.decideGhost(a)
            }
        }
    }

    private func decideGhost(_ a: Actor) {
        guard let g = a as? Ghost else { return }
        let t = g.tile

        // Глаза добрались до входа в дом
        if g.state == .eaten && t.y == 11 && (t.x == 13 || t.x == 14) {
            g.state = .entering
            g.dir = .none
            return
        }

        var options: [Direction] = []
        for d in [Direction.up, .left, .down, .right] {
            if g.dir != .none && d == g.dir.opposite { continue }
            if !Maze.isPassable(t.x + d.ix, t.y + d.iy) { continue }
            if d == .up && g.state == .active && !g.frightened && Maze.isNoUp(t.x, t.y) { continue }
            options.append(d)
        }
        if options.isEmpty {
            let back: Direction = g.dir == .none ? .left : g.dir.opposite
            options = [back]
        }

        if g.frightened && g.state == .active {
            g.dir = options.randomElement() ?? options[0]
            return
        }

        let target = targetTile(for: g)
        var best = options[0]
        var bestDist = Int.max
        for d in options {
            let nx = t.x + d.ix
            let ny = t.y + d.iy
            let dist = (nx - target.x) * (nx - target.x) + (ny - target.y) * (ny - target.y)
            if dist < bestDist {
                bestDist = dist
                best = d
            }
        }
        g.dir = best
    }

    private func scatterTarget(_ kind: GhostKind) -> GridPoint {
        switch kind {
        case .blinky: return GridPoint(x: 25, y: -3)
        case .pinky: return GridPoint(x: 2, y: -3)
        case .inky: return GridPoint(x: 27, y: 31)
        case .clyde: return GridPoint(x: 0, y: 31)
        }
    }

    private func ahead(of p: GridPoint, _ d: Direction, _ n: Int) -> GridPoint {
        var x = p.x + d.ix * n
        let y = p.y + d.iy * n
        if d == .up { x -= n }      // классическая ошибка переполнения оригинала
        return GridPoint(x: x, y: y)
    }

    private func targetTile(for g: Ghost) -> GridPoint {
        if g.state == .eaten { return GridPoint(x: 13, y: 11) }
        if isScatter(g) { return scatterTarget(g.kind) }

        let pt = pac.tile
        let facing = pac.facing
        switch g.kind {
        case .blinky:
            return pt
        case .pinky:
            return ahead(of: pt, facing, 4)
        case .inky:
            let pivot = ahead(of: pt, facing, 2)
            let b = ghosts[0].tile
            return GridPoint(x: b.x + 2 * (pivot.x - b.x), y: b.y + 2 * (pivot.y - b.y))
        case .clyde:
            let t = g.tile
            let dx = t.x - pt.x
            let dy = t.y - pt.y
            return dx * dx + dy * dy > 64 ? pt : scatterTarget(.clyde)
        }
    }

    /// Движение внутри дома: покачивание, выход и возвращение «глаз».
    private func updateHouseMotion(_ g: Ghost, _ dt: Double) {
        let doorX: CGFloat = 13.5
        switch g.state {
        case .house:
            g.bobPhase += dt * 7.0
            g.pos.y = 14 + CGFloat(sin(g.bobPhase)) * 0.28
            g.dir = cos(g.bobPhase) > 0 ? .down : .up

        case .leaving:
            let step = CGFloat(4.5 * dt)
            let dy = 14 - g.pos.y
            let dx = doorX - g.pos.x
            if abs(dy) > 0.02 && abs(dx) > 0.02 {
                g.pos.y += max(-step, min(step, dy))
                g.dir = dy > 0 ? .down : .up
            } else if abs(dx) > 0.02 {
                g.pos.x += max(-step, min(step, dx))
                g.dir = dx > 0 ? .right : .left
            } else {
                g.pos.x = doorX
                g.pos.y -= step
                g.dir = .up
                if g.pos.y <= 11 {
                    g.pos = CGPoint(x: doorX, y: 11)
                    g.state = .active
                    g.dir = .left
                }
            }

        case .entering:
            let step = CGFloat(8.0 * dt)
            let dx = doorX - g.pos.x
            if abs(dx) > 0.02 {
                g.pos.x += max(-step, min(step, dx))
                g.dir = dx > 0 ? .right : .left
            } else {
                g.pos.x = doorX
                g.pos.y += step
                g.dir = .down
                if g.pos.y >= 14 {
                    g.pos = CGPoint(x: doorX, y: 14)
                    g.state = .leaving
                    g.frightened = false
                }
            }

        default:
            break
        }
    }

    // MARK: Столкновения

    private func checkCollisions() {
        guard phase == .playing else { return }
        for g in ghosts where g.state == .active {
            let dx = g.pos.x - pac.pos.x
            let dy = g.pos.y - pac.pos.y
            if dx * dx + dy * dy < 0.45 {
                if g.frightened {
                    eatGhost(g)
                    return
                } else {
                    killPac()
                    return
                }
            }
        }
    }

    private func eatGhost(_ g: Ghost) {
        combo = min(combo + 1, 4)
        let pts = 200 << (combo - 1)
        g.frightened = false
        g.state = .eaten
        store?.addScore(pts)
        popup("\(pts)", at: g.pos, color: Art.hex(0x00FFFF))
        audio.play(.eatGhost)
        haptics.play(.ghost)

        phase = .freeze
        freezeTimer = 0.8
        frozenGhost = g
        hidePac = true
    }

    private func killPac() {
        phase = .dying
        dieTimer = 0
        deathStarted = false
        pac.isMoving = false
        removeFruit()
    }

    private func updateDying(_ dt: Double) {
        dieTimer += dt
        if dieTimer >= 0.9 && !deathStarted {
            deathStarted = true
            hideGhosts = true
            audio.play(.death)
            haptics.play(.death)
        }
        guard deathStarted else { return }

        let t = dieTimer - 0.9
        let frames = Sprites.pacDeath
        let idx = min(frames.count - 1, Int(t / 0.12))
        pac.node.texture = frames[idx]
        pac.node.zRotation = 0

        if t >= 1.44 + 1.0 {
            finishDeath()
        }
    }

    private func finishDeath() {
        store?.loseLife()
        if (store?.lives ?? 0) <= 0 {
            phase = .gameOver
            gameOverLabel.isHidden = false
            gameOverTimer = 2.4
            hidePac = true
        } else {
            useGlobalCounter = true
            resetActors()
            beginReady()
        }
    }

    // MARK: Конец уровня

    private func startLevelClear() {
        phase = .levelClear
        clearTimer = 0
        pac.isMoving = false
        removeFruit()
        haptics.play(.energizer)
    }

    private func updateLevelClear(_ dt: Double) {
        clearTimer += dt
        if clearTimer > 0.8 { hideGhosts = true }
        if clearTimer > 1.2 {
            hidePac = true
            let k = Int((clearTimer - 1.2) / 0.2)
            wallOuter.strokeColor = (k % 2 == 0) ? .white : wallBlue
        }
        if clearTimer >= 2.9 {
            nextLevel()
        }
    }

    // MARK: Фрукты и всплывающие очки

    private func spawnFruit() {
        fruitSpawned += 1
        removeFruit()
        let node = SKSpriteNode(texture: Sprites.fruit[fruitKind], size: CGSize(width: 28, height: 28))
        node.position = point(13.5, 17)
        node.zPosition = 2
        actorLayer.addChild(node)
        fruitNode = node
        fruitTimer = 9.3 + Double.random(in: 0...0.7)
    }

    private func removeFruit() {
        fruitNode?.removeFromParent()
        fruitNode = nil
    }

    private func checkFruit() {
        guard fruitNode != nil, phase == .playing else { return }
        let dx = pac.pos.x - 13.5
        let dy = pac.pos.y - 17
        if dx * dx + dy * dy < 0.6 {
            store?.addScore(fruitKind.points)
            popup("\(fruitKind.points)", at: CGPoint(x: 13.5, y: 17), color: Art.hex(0xFFB8FF))
            audio.play(.fruit)
            removeFruit()
        }
    }

    private func popup(_ text: String, at g: CGPoint, color: UIColor) {
        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = text
        label.fontSize = 12
        label.fontColor = color
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.position = point(g.x, g.y)
        label.zPosition = 10
        fxLayer.addChild(label)
        label.run(.sequence([.wait(forDuration: 1.0), .removeFromParent()]))
    }

    // MARK: Визуализация

    private func rotation(for d: Direction) -> CGFloat {
        switch d {
        case .right, .none: return 0
        case .up: return CGFloat.pi / 2
        case .left: return CGFloat.pi
        case .down: return -CGFloat.pi / 2
        }
    }

    private func updateVisuals() {
        pac.node.isHidden = hidePac
        pac.node.position = point(pac.pos.x, pac.pos.y)
        if phase != .dying {
            var idx = 1
            if pac.isMoving && phase == .playing {
                idx = [1, 2, 1, 0][Int(animTime * 18) % 4]
            }
            pac.node.texture = Sprites.pacFrames[idx]
            pac.node.zRotation = rotation(for: pac.facing)
        }

        let frame = Int(animTime * 10) % 2
        let flashing = frightTimer > 0 && frightTimer <= 2.0
        let white = flashing && Int(frightTimer * 5) % 2 == 0

        for g in ghosts {
            g.node.position = point(g.pos.x, g.pos.y)
            g.node.isHidden = hideGhosts || (phase == .freeze && g === frozenGhost)

            let faceDir: Direction = g.dir == .none ? .left : g.dir
            switch g.state {
            case .eaten, .entering:
                g.body.isHidden = true
                g.eyes.isHidden = false
                g.eyes.texture = Sprites.eyes[faceDir]
            default:
                if g.frightened {
                    g.body.isHidden = false
                    g.eyes.isHidden = true
                    g.body.texture = (white ? Sprites.frightWhite : Sprites.frightBlue)[frame]
                } else {
                    g.body.isHidden = false
                    g.eyes.isHidden = false
                    g.body.texture = Sprites.ghostBody[g.kind.rawValue][frame]
                    g.eyes.texture = Sprites.eyes[faceDir]
                }
            }
        }
    }
}
