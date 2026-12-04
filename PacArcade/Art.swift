import UIKit
import SpriteKit

enum GhostKind: Int, CaseIterable {
    case blinky, pinky, inky, clyde

    var color: UIColor {
        switch self {
        case .blinky: return Art.hex(0xFF0000)
        case .pinky: return Art.hex(0xFFB8FF)
        case .inky: return Art.hex(0x00FFFF)
        case .clyde: return Art.hex(0xFFB851)
        }
    }
}

enum FruitKind: Int, CaseIterable {
    case cherry, strawberry, orange, apple, melon, galaxian, bell, key

    var points: Int {
        switch self {
        case .cherry: return 100
        case .strawberry: return 300
        case .orange: return 500
        case .apple: return 700
        case .melon: return 1000
        case .galaxian: return 2000
        case .bell: return 3000
        case .key: return 5000
        }
    }

    static func forLevel(_ level: Int) -> FruitKind {
        switch level {
        case ...1: return .cherry
        case 2: return .strawberry
        case 3, 4: return .orange
        case 5, 6: return .apple
        case 7, 8: return .melon
        case 9, 10: return .galaxian
        case 11, 12: return .bell
        default: return .key
        }
    }
}

/// Все спрайты рисуются кодом через Core Graphics (никаких внешних картинок).
enum Art {
    static let canvas = CGSize(width: 28, height: 28)
    static let pixelScale: CGFloat = 3

    static func hex(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat((v >> 16) & 0xFF) / 255,
                green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255,
                alpha: 1)
    }

    private static func render(_ draw: () -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = pixelScale
        format.opaque = false
        return UIGraphicsImageRenderer(size: canvas, format: format).image { _ in draw() }
    }

    // MARK: Pac-Man

    /// heading: угол, куда «смотрит» рот (0 — вправо, -π/2 — вверх); half: полураствор рта.
    static func pac(heading: CGFloat, half: CGFloat) -> UIImage {
        render {
            if half >= CGFloat.pi - 0.01 { return }
            let path: UIBezierPath
            if half < 0.01 {
                path = UIBezierPath(ovalIn: CGRect(x: 1, y: 1, width: 26, height: 26))
            } else {
                let c = CGPoint(x: 14, y: 14)
                path = UIBezierPath()
                path.move(to: c)
                path.addArc(withCenter: c, radius: 13,
                            startAngle: heading + half,
                            endAngle: heading + 2 * CGFloat.pi - half,
                            clockwise: true)
                path.close()
            }
            hex(0xFFFF00).setFill()
            path.fill()
        }
    }

    static let pacLeft: UIImage = pac(heading: CGFloat.pi, half: 0.6)

    // MARK: Призраки

    private static func ghostPath(frame: Int) -> UIBezierPath {
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 1, y: 14))
        p.addArc(withCenter: CGPoint(x: 14, y: 14), radius: 13,
                 startAngle: CGFloat.pi, endAngle: 0, clockwise: true)
        let xs: [CGFloat] = [27, 22.5, 18, 14, 10, 5.5, 1]
        let hi: CGFloat = 22
        let lo: CGFloat = 27
        for (i, x) in xs.enumerated() {
            let low = (i % 2 == 0) == (frame == 0)
            p.addLine(to: CGPoint(x: x, y: low ? lo : hi))
        }
        p.close()
        return p
    }

    static func ghostBodyImage(color: UIColor, frame: Int) -> UIImage {
        render {
            color.setFill()
            ghostPath(frame: frame).fill()
        }
    }

    static func eyesImage(_ dir: Direction) -> UIImage {
        render {
            var off = CGPoint.zero
            switch dir {
            case .up: off = CGPoint(x: 0, y: -2.5)
            case .down: off = CGPoint(x: 0, y: 2.5)
            case .left: off = CGPoint(x: -2, y: 0)
            case .right: off = CGPoint(x: 2, y: 0)
            case .none: off = CGPoint(x: -2, y: 0)
            }
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(x: 5, y: 6.5, width: 8, height: 10)).fill()
            UIBezierPath(ovalIn: CGRect(x: 15, y: 6.5, width: 8, height: 10)).fill()
            hex(0x2121DE).setFill()
            UIBezierPath(ovalIn: CGRect(x: 9 + off.x - 2, y: 11.5 + off.y - 2.5, width: 4, height: 5)).fill()
            UIBezierPath(ovalIn: CGRect(x: 19 + off.x - 2, y: 11.5 + off.y - 2.5, width: 4, height: 5)).fill()
        }
    }

    /// Испуганный призрак: синий (white = false) или белый с красным лицом (white = true) для мигания.
    static func frightImage(white: Bool, frame: Int) -> UIImage {
        render {
            let bodyColor = white ? hex(0xFFFFFF) : hex(0x2121DE)
            let faceColor = white ? hex(0xFF0000) : hex(0xFFB8AE)
            bodyColor.setFill()
            ghostPath(frame: frame).fill()
            faceColor.setFill()
            UIBezierPath(rect: CGRect(x: 8, y: 9, width: 3.5, height: 3.5)).fill()
            UIBezierPath(rect: CGRect(x: 16.5, y: 9, width: 3.5, height: 3.5)).fill()
            let mouth = UIBezierPath()
            let pts: [CGPoint] = [
                CGPoint(x: 4, y: 20), CGPoint(x: 7.5, y: 17), CGPoint(x: 11, y: 20),
                CGPoint(x: 14.5, y: 17), CGPoint(x: 18, y: 20), CGPoint(x: 21.5, y: 17),
                CGPoint(x: 24, y: 20)
            ]
            mouth.move(to: pts[0])
            for p in pts.dropFirst() { mouth.addLine(to: p) }
            mouth.lineWidth = 1.8
            faceColor.setStroke()
            mouth.stroke()
        }
    }

    /// Готовый призрак (тело + глаза) для SwiftUI-иконок.
    static let ghostIcons: [UIImage] = GhostKind.allCases.map { kind in
        let body = ghostBodyImage(color: kind.color, frame: 0)
        let eyes = eyesImage(.right)
        return render {
            let rect = CGRect(origin: .zero, size: canvas)
            body.draw(in: rect)
            eyes.draw(in: rect)
        }
    }

    static let frightIcon: UIImage = frightImage(white: false, frame: 0)

    // MARK: Фрукты

    static let fruitImages: [FruitKind: UIImage] = {
        var dict: [FruitKind: UIImage] = [:]
        for kind in FruitKind.allCases { dict[kind] = drawFruit(kind) }
        return dict
    }()

    static func fruitImage(_ kind: FruitKind) -> UIImage {
        fruitImages[kind] ?? UIImage()
    }

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UIColor) {
        color.setFill()
        UIBezierPath(ovalIn: CGRect(x: x, y: y, width: w, height: h)).fill()
    }

    private static func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UIColor) {
        color.setFill()
        UIBezierPath(rect: CGRect(x: x, y: y, width: w, height: h)).fill()
    }

    private static func drawFruit(_ kind: FruitKind) -> UIImage {
        render {
            let green = hex(0x00B000)
            let red = hex(0xFF0000)
            switch kind {
            case .cherry:
                green.setStroke()
                let s1 = UIBezierPath()
                s1.move(to: CGPoint(x: 8.5, y: 18))
                s1.addQuadCurve(to: CGPoint(x: 17, y: 4), controlPoint: CGPoint(x: 9, y: 8))
                s1.lineWidth = 1.8
                s1.stroke()
                let s2 = UIBezierPath()
                s2.move(to: CGPoint(x: 19.5, y: 19))
                s2.addQuadCurve(to: CGPoint(x: 17, y: 4), controlPoint: CGPoint(x: 18, y: 10))
                s2.lineWidth = 1.8
                s2.stroke()
                oval(16, 2, 9, 4.5, green)
                oval(2.5, 15, 11, 11, red)
                oval(14, 16, 11, 11, red)
                oval(5, 18, 2.5, 2.5, .white)
                oval(16.5, 19, 2.5, 2.5, .white)

            case .strawberry:
                let p = UIBezierPath()
                p.move(to: CGPoint(x: 14, y: 26))
                p.addCurve(to: CGPoint(x: 3, y: 11), controlPoint1: CGPoint(x: 7, y: 23), controlPoint2: CGPoint(x: 3, y: 16))
                p.addCurve(to: CGPoint(x: 14, y: 8), controlPoint1: CGPoint(x: 3, y: 7), controlPoint2: CGPoint(x: 9, y: 7))
                p.addCurve(to: CGPoint(x: 25, y: 11), controlPoint1: CGPoint(x: 19, y: 7), controlPoint2: CGPoint(x: 25, y: 7))
                p.addCurve(to: CGPoint(x: 14, y: 26), controlPoint1: CGPoint(x: 25, y: 16), controlPoint2: CGPoint(x: 21, y: 23))
                p.close()
                red.setFill()
                p.fill()
                let seed = hex(0xFFFF00)
                for pt in [CGPoint(x: 9, y: 12), CGPoint(x: 17, y: 12), CGPoint(x: 13, y: 16),
                           CGPoint(x: 8, y: 17), CGPoint(x: 18, y: 17), CGPoint(x: 13, y: 21)] {
                    rect(pt.x, pt.y, 2, 2, seed)
                }
                rect(7, 4, 14, 4, green)
                rect(12, 2, 4, 3, green)

            case .orange:
                oval(4, 6, 20, 20, hex(0xFFB851))
                oval(8, 9, 4, 4, hex(0xFFE0A0))
                oval(11, 2, 8, 5, green)
                rect(13.5, 3, 1.5, 5, hex(0x7A4A00))

            case .apple:
                oval(3, 8, 13, 17, red)
                oval(12, 8, 13, 17, red)
                oval(6, 11, 3, 5, hex(0xFFA0A0))
                rect(13, 3, 2, 6, hex(0x7A4A00))
                oval(15, 2, 8, 4, green)

            case .melon:
                oval(4, 6, 20, 20, hex(0x00B000))
                let veins = UIBezierPath()
                veins.move(to: CGPoint(x: 8, y: 12)); veins.addLine(to: CGPoint(x: 20, y: 22))
                veins.move(to: CGPoint(x: 20, y: 11)); veins.addLine(to: CGPoint(x: 9, y: 22))
                veins.move(to: CGPoint(x: 14, y: 8)); veins.addLine(to: CGPoint(x: 14, y: 24))
                veins.lineWidth = 1.4
                hex(0x9CFF9C).setStroke()
                veins.stroke()
                rect(13, 2, 2, 5, green)

            case .galaxian:
                let wings = UIBezierPath()
                wings.move(to: CGPoint(x: 2, y: 7))
                wings.addLine(to: CGPoint(x: 14, y: 19))
                wings.addLine(to: CGPoint(x: 26, y: 7))
                wings.addLine(to: CGPoint(x: 22, y: 20))
                wings.addLine(to: CGPoint(x: 14, y: 26))
                wings.addLine(to: CGPoint(x: 6, y: 20))
                wings.close()
                hex(0x2121DE).setFill()
                wings.fill()
                rect(12, 9, 4, 15, hex(0xFFFF00))
                oval(10.5, 2.5, 7, 7, red)

            case .bell:
                let bell = UIBezierPath()
                bell.move(to: CGPoint(x: 4, y: 22))
                bell.addCurve(to: CGPoint(x: 14, y: 3), controlPoint1: CGPoint(x: 6, y: 12), controlPoint2: CGPoint(x: 8, y: 3))
                bell.addCurve(to: CGPoint(x: 24, y: 22), controlPoint1: CGPoint(x: 20, y: 3), controlPoint2: CGPoint(x: 22, y: 12))
                bell.close()
                hex(0xFFFF00).setFill()
                bell.fill()
                rect(3, 21, 22, 3, hex(0xFFFF00))
                oval(11.5, 23, 5, 4, hex(0x00FFFF))

            case .key:
                let ring = UIBezierPath(ovalIn: CGRect(x: 8, y: 2.5, width: 12, height: 9))
                ring.lineWidth = 3
                hex(0x00FFFF).setStroke()
                ring.stroke()
                rect(12.5, 11, 3, 15, hex(0x00FFFF))
                rect(15.5, 19, 5, 2.5, hex(0x00FFFF))
                rect(15.5, 23, 5, 2.5, hex(0x00FFFF))
            }
        }
    }
}

/// Текстуры SpriteKit, созданные из векторных изображений при первом обращении.
enum Sprites {
    static let pacFrames: [SKTexture] = {
        let halves: [CGFloat] = [0, 0.42, 0.85]
        return halves.map { SKTexture(image: Art.pac(heading: 0, half: $0)) }
    }()

    static let pacDeath: [SKTexture] = {
        (0...11).map { i in
            SKTexture(image: Art.pac(heading: -CGFloat.pi / 2, half: CGFloat.pi * CGFloat(i) / 11))
        }
    }()

    static let ghostBody: [[SKTexture]] = {
        GhostKind.allCases.map { kind in
            (0...1).map { SKTexture(image: Art.ghostBodyImage(color: kind.color, frame: $0)) }
        }
    }()

    static let frightBlue: [SKTexture] = {
        (0...1).map { SKTexture(image: Art.frightImage(white: false, frame: $0)) }
    }()

    static let frightWhite: [SKTexture] = {
        (0...1).map { SKTexture(image: Art.frightImage(white: true, frame: $0)) }
    }()

    static let eyes: [Direction: SKTexture] = {
        var dict: [Direction: SKTexture] = [:]
        for d in [Direction.up, .down, .left, .right] {
            dict[d] = SKTexture(image: Art.eyesImage(d))
        }
        return dict
    }()

    static let fruit: [FruitKind: SKTexture] = {
        var dict: [FruitKind: SKTexture] = [:]
        for k in FruitKind.allCases { dict[k] = SKTexture(image: Art.fruitImage(k)) }
        return dict
    }()
}
