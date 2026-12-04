import SwiftUI
import SpriteKit

struct ContentView: View {
    @EnvironmentObject private var store: GameStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch store.screen {
            case .start:
                StartView()
            case .playing, .gameOver:
                GameScreen()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active && store.screen == .playing {
                store.isPaused = true
            }
        }
    }
}

struct GameScreen: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage(GameStore.dpadKey) private var dpadOn = false
    @State private var anchor: CGPoint?

    private var ratio: CGFloat {
        GameScene.sceneSize.width / GameScene.sceneSize.height
    }

    /// Свайп в любом месте экрана; якорь сдвигается после каждого срабатывания,
    /// поэтому можно менять направление, не отрывая палец.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let a = anchor ?? value.startLocation
                let dx = value.location.x - a.x
                let dy = value.location.y - a.y
                if max(abs(dx), abs(dy)) >= 18 {
                    let d: Direction
                    if abs(dx) > abs(dy) {
                        d = dx > 0 ? .right : .left
                    } else {
                        d = dy > 0 ? .down : .up
                    }
                    store.scene.setDirection(d)
                    anchor = value.location
                } else if anchor == nil {
                    anchor = value.startLocation
                }
            }
            .onEnded { _ in anchor = nil }
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                HUDBar()
                SpriteView(scene: store.scene, preferredFramesPerSecond: 60)
                    .aspectRatio(ratio, contentMode: .fit)
                    .layoutPriority(1)
                    .allowsHitTesting(false)
                BottomBar()
                Spacer(minLength: 0)
                if dpadOn {
                    DPadView()
                        .padding(.bottom, 14)
                }
            }

            if store.isPaused && store.screen == .playing {
                PauseOverlay(dpadOn: $dpadOn)
            }
            if store.screen == .gameOver {
                GameOverOverlay()
            }
        }
        .contentShape(Rectangle())
        .simultaneousGesture(swipe)
    }
}

struct PauseOverlay: View {
    @EnvironmentObject private var store: GameStore
    @Binding var dpadOn: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.82).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("PAUSED")
                    .font(ArcadeStyle.font(34))
                    .foregroundColor(ArcadeStyle.yellow)
                    .padding(.bottom, 8)

                ArcadeButton(title: "RESUME") {
                    store.isPaused = false
                }
                ArcadeButton(title: dpadOn ? "D-PAD: ON" : "D-PAD: OFF", color: ArcadeStyle.cyan) {
                    dpadOn.toggle()
                }
                ArcadeButton(title: store.soundOn ? "SOUND: ON" : "SOUND: OFF", color: ArcadeStyle.cyan) {
                    store.soundOn.toggle()
                }
                ArcadeButton(title: "QUIT", color: ArcadeStyle.red) {
                    store.quitToMenu()
                }
            }
        }
    }
}

struct GameOverOverlay: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage(GameStore.highScoreKey) private var highScore = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.85).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("GAME OVER")
                    .font(ArcadeStyle.font(38))
                    .foregroundColor(ArcadeStyle.red)
                    .padding(.bottom, 10)

                VStack(spacing: 4) {
                    Text("SCORE")
                        .font(ArcadeStyle.font(16))
                        .foregroundColor(.white)
                    Text("\(store.score)")
                        .font(ArcadeStyle.font(30))
                        .foregroundColor(ArcadeStyle.yellow)
                }

                VStack(spacing: 4) {
                    Text(store.score >= highScore && store.score > 0 ? "NEW HIGH SCORE!" : "HIGH SCORE")
                        .font(ArcadeStyle.font(16))
                        .foregroundColor(.white)
                    Text("\(highScore)")
                        .font(ArcadeStyle.font(24))
                        .foregroundColor(ArcadeStyle.cyan)
                }
                .padding(.bottom, 14)

                ArcadeButton(title: "PLAY AGAIN") {
                    store.startGame()
                }
                ArcadeButton(title: "MENU", color: ArcadeStyle.cyan) {
                    store.quitToMenu()
                }
            }
        }
    }
}
