import SpriteKit

/// Базовый движущийся объект. Позиция — в тайлах, центр тайла (i, j) = (i, j).
class Actor {
    var pos: CGPoint
    var dir: Direction

    init(pos: CGPoint = .zero, dir: Direction = .none) {
        self.pos = pos
        self.dir = dir
    }

    var tile: GridPoint {
        GridPoint(x: Int(pos.x.rounded()), y: Int(pos.y.rounded()))
    }

    var isAtCenter: Bool {
        abs(pos.x - pos.x.rounded()) < 0.0001 && abs(pos.y - pos.y.rounded()) < 0.0001
    }

    /// Расстояние до следующего центра тайла в текущем направлении (1 — если мы уже в центре).
    func distanceToNextCenter() -> CGFloat {
        switch dir {
        case .right: return Actor.forward(pos.x)
        case .left: return Actor.backward(pos.x)
        case .down: return Actor.forward(pos.y)
        case .up: return Actor.backward(pos.y)
        case .none: return 0
        }
    }

    func snapToCenter() {
        pos.x = pos.x.rounded()
        pos.y = pos.y.rounded()
    }

    /// Телепортация через тоннель: виртуальные тайлы от -2 до 29 лежат за краями экрана.
    func wrapTunnel() {
        if pos.x < -2 {
            pos.x += 31
        } else if pos.x > 29 {
            pos.x -= 31
        }
    }

    private static func forward(_ v: CGFloat) -> CGFloat {
        let f = v - floor(v)
        return f < 0.0001 ? 1 : 1 - f
    }

    private static func backward(_ v: CGFloat) -> CGFloat {
        let f = v - floor(v)
        return f < 0.0001 ? 1 : f
    }
}

final class Pac: Actor {
    var desired: Direction = .left
    var facing: Direction = .left
    /// Пауза при поедании точек (классическое замедление).
    var pause: Double = 0
    var isMoving = false
    let node: SKSpriteNode

    init() {
        node = SKSpriteNode(texture: Sprites.pacFrames[1], size: CGSize(width: 28, height: 28))
        super.init(pos: .zero, dir: .left)
    }
}

enum GhostState {
    case house      // ждёт в доме, покачивается
    case leaving    // выходит из дома
    case active     // на лабиринте (scatter / chase / frightened)
    case eaten      // «глаза», летят домой
    case entering   // «глаза» спускаются в дом
}

final class Ghost: Actor {
    let kind: GhostKind
    var state: GhostState = .house
    var frightened = false
    var bobPhase: Double = 0
    var dotCounter = 0
    var dotLimit = 0

    let node = SKNode()
    let body = SKSpriteNode()
    let eyes = SKSpriteNode()

    init(kind: GhostKind) {
        self.kind = kind
        super.init(pos: .zero, dir: .none)
        let size = CGSize(width: 28, height: 28)
        body.size = size
        eyes.size = size
        body.zPosition = 0
        eyes.zPosition = 1
        node.addChild(body)
        node.addChild(eyes)
    }
}
