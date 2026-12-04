import SwiftUI

final class GameStore: ObservableObject {
    enum Screen { case start, playing, gameOver }

    static let highScoreKey = "pacarcade.highScore"
    static let dpadKey = "pacarcade.dpad"
    private static let soundKey = "pacarcade.sound"

    @Published var screen: Screen = .start
    @Published var score = 0
    @Published var lives = 3
    @Published var level = 1

    @Published var isPaused = false {
        didSet { scene.userPaused = isPaused }
    }

    @Published var soundOn = true {
        didSet {
            RetroAudio.shared.isMuted = !soundOn
            UserDefaults.standard.set(soundOn, forKey: GameStore.soundKey)
        }
    }

    let scene: GameScene
    private var extraLifeGiven = false

    init() {
        scene = GameScene(size: GameScene.sceneSize)
        let saved = UserDefaults.standard.object(forKey: GameStore.soundKey) as? Bool ?? true
        soundOn = saved
        RetroAudio.shared.isMuted = !saved
        scene.store = self
    }

    var highScore: Int {
        UserDefaults.standard.integer(forKey: GameStore.highScoreKey)
    }

    // MARK: Жизненный цикл игры

    func startGame() {
        score = 0
        lives = 3
        level = 1
        extraLifeGiven = false
        isPaused = false
        screen = .playing
        scene.startNewGame()
    }

    func finishGame() {
        isPaused = false
        screen = .gameOver
    }

    func quitToMenu() {
        isPaused = false
        screen = .start
    }

    // MARK: Вызовы из сцены

    func addScore(_ points: Int) {
        score += points
        if score > highScore {
            UserDefaults.standard.set(score, forKey: GameStore.highScoreKey)
        }
        if !extraLifeGiven && score >= 10_000 {
            extraLifeGiven = true
            lives += 1
            RetroAudio.shared.play(.extraLife)
        }
    }

    func loseLife() {
        lives -= 1
    }
}
