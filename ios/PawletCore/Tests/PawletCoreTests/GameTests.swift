import XCTest
@testable import PawletCore

final class GameTests: XCTestCase {
    var data: GameData!
    var clock: Date!
    var calendar: Calendar!

    override func setUpWithError() throws {
        data = try GameData.bundled()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        clock = date(2026, 12, 11, 12, 10)
    }

    func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    func makeGame(device: DeviceStatus = FixedDevice(), store: SaveStore = MemorySaveStore()) -> Game {
        Game(data: data, store: store, device: device, calendar: calendar, now: { [unowned self] in self.clock })
    }

    // Android ile aynı günlük görevler
    func testJavaShuffleMatchesAndroidVectors() {
        XCTAssertFalse(data.quests.selection.testVectors.isEmpty)
        for v in data.quests.selection.testVectors {
            XCTAssertEqual(Game.questOrder(seed: v.seed, poolSize: data.quests.pool.count), v.order, v.date)
        }
    }

    func testTodayQuestsUseLocalDate() {
        let game = makeGame()
        XCTAssertEqual(game.dayKey(), "20261211")
        let expected = data.quests.selection.testVectors.first { $0.date == "20261211" }!.today
        XCTAssertEqual(game.todayQuests.map(\.index), expected)
    }

    func testSharedFormulasUnchanged() {
        // Formül değişirse Swift tarafı da güncellenmeli.
        XCTAssertEqual(data.levels.xpToNext, "40 + 20 * level")
        XCTAssertEqual(Game.xpToNext(level: 1), 60)
    }

    func testDecayWhileAwake() {
        let game = makeGame()
        clock = clock + 2 * 3600
        game.update()
        XCTAssertEqual(game.state.food, 85 - 11, accuracy: 0.001)
        XCTAssertEqual(game.state.fun, 80 - 13, accuracy: 0.001)
        XCTAssertEqual(game.state.energy, 90 - 8, accuracy: 0.001)
    }

    func testChargingFeedsAndCatchUpIsCapped() {
        let game = makeGame(device: FixedDevice(batteryPercent: 80, isCharging: true))
        clock = clock + 1 * 3600
        game.update()
        XCTAssertEqual(game.state.food, 85 - 5.5 + 18, accuracy: 0.001)
        clock = clock + 500 * 3600
        game.update()
        XCTAssertEqual(game.state.fun, 0)
        XCTAssertEqual(game.state.updatedAt, clock)
    }

    func testSleepRestoresEnergy() {
        clock = date(2026, 12, 11, 23, 0)
        let game = makeGame()
        clock = clock + 2 * 3600
        game.update()
        XCTAssertEqual(game.state.energy, 100)
        XCTAssertEqual(game.mood, .sleeping)
    }

    func testFeedAddsFoodXpAndQuest() {
        clock = date(2026, 12, 9, 12, 10) // feed görevi bugün var
        let game = makeGame()
        XCTAssertTrue(game.todayQuests.contains { $0.id == "feed" })
        game.perform(.feed)
        XCTAssertEqual(game.state.food, 100)
        XCTAssertEqual(game.state.fun, 83)
        XCTAssertEqual(game.state.xp, 5)
        XCTAssertEqual(game.progress(game.todayQuests.first { $0.id == "feed" }!), 1)
        XCTAssertEqual(game.mood, .eating)
    }

    func testPetCooldown() {
                let game = makeGame()
        game.perform(.pet)
        game.perform(.pet)
        XCTAssertEqual(game.state.xp, 1)
        clock = clock + 2
        game.perform(.pet)
        XCTAssertEqual(game.state.xp, 2)
        XCTAssertEqual(game.state.fun, 88, accuracy: 0.01)
    }

    func testLevelUpGivesCoins() {
        let game = makeGame()
        game.addXp(65)
        XCTAssertEqual(game.state.level, 2)
        XCTAssertEqual(game.state.xp, 5)
        XCTAssertEqual(game.state.coins, 150)
        XCTAssertEqual(game.takeEvents(), [.levelUp(2)])
    }

    func testDailyBonusOnceAndClaim() {
        let game = makeGame()
        for q in game.todayQuests { game.addQuest(q.id, amount: q.target, max: q.id == "score") }
        game.addQuest(game.todayQuests[0].id)
        XCTAssertEqual(game.state.coins, 100 + 60)
        XCTAssertTrue(game.claim(game.todayQuests[0]))
        XCTAssertFalse(game.claim(game.todayQuests[0]))
        XCTAssertEqual(game.state.coins, 160 + game.todayQuests[0].reward)
        XCTAssertEqual(game.state.xp, 10)
    }

    func testMoodPriority() {
        let game = makeGame(device: FixedDevice(batteryPercent: 10, isCharging: false))
        XCTAssertEqual(game.mood, .hungry)
        game.device = FixedDevice(batteryPercent: 25, isCharging: false)
        XCTAssertEqual(game.mood, .tired)
        game.device = FixedDevice()
        XCTAssertEqual(game.mood, .awake)
        clock = date(2026, 12, 11, 12, 40)
        XCTAssertEqual(game.mood, .napping)
    }

    func testLocksAndPremium() {
        let game = makeGame()
        XCTAssertTrue(game.has("sp_0"))
        XCTAssertFalse(game.has("sp_3"))
        game.unlock("sp_3")
        XCTAssertTrue(game.has("sp_3"))
        game.setPremium(true)
        XCTAssertTrue(game.has("it_tv"))
    }

    func testSaveRoundTrip() {
        let store = MemorySaveStore()
        let game = makeGame(store: store)
        game.addCoins(25)
        let again = makeGame(store: store)
        XCTAssertEqual(again.state.coins, 125)
    }
}
