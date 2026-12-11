import SwiftUI
import PawletCore

/// 1. adım ekranı: ihtiyaçlar, eylemler, altın/seviye ve günlük görevler.
/// Hayvan ve oda çizimi 2. adımda gelecek.
struct HomeView: View {
    @EnvironmentObject var model: GameModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let game = model.game
            let mood = game.mood
            ScrollView {
                VStack(spacing: 16) {
                    header(game)
                    Text("🐱").font(.system(size: 96)).opacity(mood.isAsleep ? 0.5 : 1)
                    Text(game.moodLabel(mood)).font(.headline)
                    needBar("Tokluk", game.state.food)
                    needBar("Neşe", game.state.fun)
                    needBar("Enerji", game.state.energy)
                    actions
                    quests(game)
                }
                .padding()
                .id(model.tick)
            }
        }
        .overlay(alignment: .top) {
            if let toast = model.toast {
                Text(toast).padding(10).background(.thinMaterial, in: Capsule())
                    .onTapGesture { model.toast = nil }
                    .task { try? await Task.sleep(for: .seconds(3)); model.toast = nil }
            }
        }
    }

    func header(_ game: Game) -> some View {
        HStack {
            Text("Sv \(game.state.level)").bold()
            ProgressView(value: Double(game.state.xp), total: Double(Game.xpToNext(level: game.state.level)))
            Text("🪙 \(game.state.coins)").bold()
        }
    }

    func needBar(_ title: String, _ value: Double) -> some View {
        HStack {
            Text(title).frame(width: 64, alignment: .leading)
            ProgressView(value: value, total: 100)
                .tint(value > 50 ? .green : value > 25 ? .orange : .red)
            Text("\(Int(value))").monospacedDigit().frame(width: 32)
        }
    }

    var actions: some View {
        HStack {
            button("Besle", .feed)
            button("Oyna", .play)
            button("Sev", .pet)
            button("Dinlen", .rest)
            button("Tımar", .groom)
        }
    }

    func button(_ title: String, _ action: PetAction) -> some View {
        Button(title) { model.perform(action) }
            .buttonStyle(.bordered)
            .font(.footnote)
    }

    func quests(_ game: Game) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Günlük görevler").font(.headline)
            ForEach(game.todayQuests, id: \.id) { q in
                HStack {
                    Text(q.title)
                    Spacer()
                    if game.isClaimed(q) {
                        Text("✓")
                    } else if game.isDone(q) {
                        Button("+\(q.reward)") { model.claim(q) }.buttonStyle(.borderedProminent)
                    } else {
                        Text("\(min(game.progress(q), q.target))/\(q.target)").monospacedDigit()
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
