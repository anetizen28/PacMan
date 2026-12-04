import SwiftUI

enum ArcadeStyle {
    static let yellow = Color(red: 1, green: 1, blue: 0)
    static let blue = Color(red: 0.13, green: 0.13, blue: 1)
    static let red = Color(red: 1, green: 0, blue: 0)
    static let cyan = Color(red: 0, green: 1, blue: 1)

    static func font(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy, design: .monospaced)
    }
}

/// Верхняя панель в стиле аркадного автомата: пауза, 1UP, HIGH SCORE, уровень, звук.
struct HUDBar: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage(GameStore.highScoreKey) private var highScore = 0

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Button {
                store.isPaused = true
            } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
            }

            Spacer(minLength: 0)

            VStack(spacing: 2) {
                TimelineView(.periodic(from: .now, by: 0.3)) { context in
                    let on = Int(context.date.timeIntervalSinceReferenceDate / 0.3) % 2 == 0
                    Text("1UP")
                        .font(ArcadeStyle.font(14))
                        .foregroundColor(.white)
                        .opacity(on ? 1 : 0)
                }
                Text(store.score == 0 ? "00" : "\(store.score)")
                    .font(ArcadeStyle.font(16))
                    .foregroundColor(.white)
            }

            Spacer(minLength: 0)

            VStack(spacing: 2) {
                Text("HIGH SCORE")
                    .font(ArcadeStyle.font(14))
                    .foregroundColor(.white)
                Text(max(highScore, store.score) == 0 ? "00" : "\(max(highScore, store.score))")
                    .font(ArcadeStyle.font(16))
                    .foregroundColor(.white)
            }

            Spacer(minLength: 0)

            VStack(spacing: 2) {
                Text("LEVEL")
                    .font(ArcadeStyle.font(14))
                    .foregroundColor(.white)
                Text("\(store.level)")
                    .font(ArcadeStyle.font(16))
                    .foregroundColor(ArcadeStyle.yellow)
            }

            Spacer(minLength: 0)

            Button {
                store.soundOn.toggle()
            } label: {
                Image(systemName: store.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 4)
    }
}

/// Нижняя панель: жизни (иконки Пакмана) и индикаторы фруктов последних уровней.
struct BottomBar: View {
    @EnvironmentObject private var store: GameStore

    private var fruitLevels: [Int] {
        Array(max(1, store.level - 6)...max(1, store.level))
    }

    var body: some View {
        HStack {
            HStack(spacing: 4) {
                ForEach(0..<min(max(store.lives, 0), 6), id: \.self) { _ in
                    Image(uiImage: Art.pacLeft)
                        .resizable()
                        .frame(width: 24, height: 24)
                }
            }
            Spacer()
            HStack(spacing: 2) {
                ForEach(fruitLevels, id: \.self) { lvl in
                    Image(uiImage: Art.fruitImage(FruitKind.forLevel(lvl)))
                        .resizable()
                        .frame(width: 24, height: 24)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
    }
}

/// Полупрозрачный D-Pad (включается в меню паузы).
struct DPadView: View {
    @EnvironmentObject private var store: GameStore

    var body: some View {
        VStack(spacing: 6) {
            pad(.up, "chevron.up")
            HStack(spacing: 6) {
                pad(.left, "chevron.left")
                Color.clear.frame(width: 58, height: 58)
                pad(.right, "chevron.right")
            }
            pad(.down, "chevron.down")
        }
        .opacity(0.4)
    }

    private func pad(_ direction: Direction, _ icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 26, weight: .black))
            .foregroundColor(.white)
            .frame(width: 58, height: 58)
            .background(Color.white.opacity(0.22))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in store.scene.setDirection(direction) }
            )
    }
}

struct ArcadeButton: View {
    let title: String
    var color: Color = ArcadeStyle.yellow
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(ArcadeStyle.font(20))
                .foregroundColor(color)
                .frame(maxWidth: 240)
                .padding(.vertical, 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(color, lineWidth: 2)
                )
        }
    }
}
