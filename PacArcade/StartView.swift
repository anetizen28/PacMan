import SwiftUI

struct StartView: View {
    @EnvironmentObject private var store: GameStore
    @AppStorage(GameStore.highScoreKey) private var highScore = 0
    @State private var revealed = 0

    private let ticker = Timer.publish(every: 0.55, on: .main, in: .common).autoconnect()

    private let rows: [(kind: GhostKind, nick: String, name: String, color: Color)] = [
        (.blinky, "- SHADOW", "BLINKY", Color(red: 1, green: 0, blue: 0)),
        (.pinky, "- SPEEDY", "PINKY", Color(red: 1, green: 0.72, blue: 1)),
        (.inky, "- BASHFUL", "INKY", Color(red: 0, green: 1, blue: 1)),
        (.clyde, "- POKEY", "CLYDE", Color(red: 1, green: 0.72, blue: 0.32))
    ]

    var body: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 8)

            Text("PAC ARCADE")
                .font(.system(size: 40, weight: .black, design: .monospaced))
                .foregroundColor(ArcadeStyle.yellow)
                .shadow(color: ArcadeStyle.blue, radius: 0, x: 3, y: 3)
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            Text("CHARACTER  /  NICKNAME")
                .font(ArcadeStyle.font(14))
                .foregroundColor(.white)

            VStack(alignment: .leading, spacing: 10) {
                ForEach(0..<rows.count, id: \.self) { i in
                    let row = rows[i]
                    HStack(spacing: 10) {
                        Image(uiImage: Art.ghostIcons[row.kind.rawValue])
                            .resizable()
                            .frame(width: 34, height: 34)
                        Text(row.nick)
                            .font(ArcadeStyle.font(16))
                            .foregroundColor(row.color)
                            .frame(width: 130, alignment: .leading)
                        Text(row.name)
                            .font(ArcadeStyle.font(16))
                            .foregroundColor(row.color)
                    }
                    .opacity(revealed > i ? 1 : 0)
                }
            }

            VStack(spacing: 10) {
                HStack(spacing: 14) {
                    HStack(spacing: 6) {
                        Circle().fill(Color(red: 1, green: 0.72, blue: 0.68)).frame(width: 6, height: 6)
                        Text("10 PTS").font(ArcadeStyle.font(15)).foregroundColor(.white)
                    }
                    HStack(spacing: 6) {
                        Circle().fill(Color(red: 1, green: 0.72, blue: 0.68)).frame(width: 14, height: 14)
                        Text("50 PTS").font(ArcadeStyle.font(15)).foregroundColor(.white)
                    }
                }
                HStack(spacing: 8) {
                    Image(uiImage: Art.frightIcon)
                        .resizable()
                        .frame(width: 26, height: 26)
                    Text("200 400 800 1600")
                        .font(ArcadeStyle.font(14))
                        .foregroundColor(ArcadeStyle.cyan)
                }
                HStack(spacing: 4) {
                    ForEach(FruitKind.allCases, id: \.rawValue) { kind in
                        Image(uiImage: Art.fruitImage(kind))
                            .resizable()
                            .frame(width: 24, height: 24)
                    }
                }
            }
            .opacity(revealed >= 5 ? 1 : 0)

            VStack(spacing: 4) {
                Text("HIGH SCORE")
                    .font(ArcadeStyle.font(14))
                    .foregroundColor(.white)
                Text(highScore == 0 ? "00" : "\(highScore)")
                    .font(ArcadeStyle.font(22))
                    .foregroundColor(.white)
            }

            TimelineView(.periodic(from: .now, by: 0.5)) { context in
                let on = Int(context.date.timeIntervalSinceReferenceDate / 0.5) % 2 == 0
                ArcadeButton(title: "START") {
                    store.startGame()
                }
                .opacity(on ? 1 : 0.55)
            }
            .padding(.top, 6)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .onReceive(ticker) { _ in
            if revealed < 5 { revealed += 1 }
        }
    }
}
