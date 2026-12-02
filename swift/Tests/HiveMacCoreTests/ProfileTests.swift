import XCTest
@testable import HiveMacCore

final class ProfileTests: XCTestCase {
    func testFieldReadsPythonKeysAndKeepsNatroDefaultsForTheRest() {
        let f = FieldConfig(json: ["name": "Rose", "minutes": 25, "backpack_percent": 80, "return_method": "reset", "enabled": false])
        XCTAssertEqual(f.name, "rose")
        XCTAssertEqual(f.minutes, 25); XCTAssertEqual(f.backpackPercent, 80)
        XCTAssertEqual(f.returnMethod, "reset"); XCTAssertFalse(f.enabled)
        XCTAssertEqual(f.pattern, "corner_x_snake"); XCTAssertEqual(f.camera, "right")     // Natro's rose defaults
        XCTAssertEqual(f.sprinklerLocation, "lower right")
    }

    func testFieldJSONRoundTrip() {
        var f = FieldConfig(name: "pepper"); f.minutes = 7.5; f.invertLR = true; f.shiftLock = true
        let back = FieldConfig(json: f.json)
        XCTAssertEqual(back, f)
    }

    func testProfileSaveLoadAndAProfileWithOnlyNames() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("p-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmp) }
        var p = Profile(name: "night", fields: [FieldConfig(name: "clover"), FieldConfig(name: "stump")], notes: "n")
        p.fields[1].enabled = false
        try p.save(to: tmp)
        XCTAssertEqual(try Profile.load(tmp), p)
        // A profile with a field that only names itself gets Natro's defaults for it.
        try Data(#"{"name": "x", "fields": [{"name": "sunflower"}]}"#.utf8).write(to: tmp)
        let d = try Profile.load(tmp)
        XCTAssertEqual(d.fields.first?.pattern, "corner_x_snake")
        XCTAssertEqual(d.fields.first?.returnMethod, "walk")
    }

    func testEmptyProfileFallsBackToOneField() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("e-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmp) }
        try Data(#"{"name":"x","fields":[]}"#.utf8).write(to: tmp)
        XCTAssertEqual(try Profile.load(tmp).fields.map(\.name), ["sunflower"])
    }

    func testHiveProfileRoundTripThroughTheStore() {
        let store = ConfigStore(defaults: ["hive": ["color": "mixed", "bee_count": 50, "avg_bee_level": 10, "cub_buddy": false, "backpack_percent": 90]], url: nil)
        var h = HiveProfile(store: store)
        XCTAssertEqual(h.beeCount, 50); XCTAssertFalse(h.cubBuddy)
        h.color = "blue"; h.cubBuddy = true; h.beeCount = 42; h.write(to: store)
        XCTAssertEqual(HiveProfile(store: store), h)
    }

    func testExtraStepsRoundTrip() throws {
        var bug = ExtraStep(kind: "bug_run"); bug.bugs = ["werewolf", "king beetle"]; bug.everyMinutes = 45
        var pl = ExtraStep(kind: "planters"); pl.planterFields = ["rose", "", "clover"]; pl.planterTypes = ["petal", "paper", "candy"]; pl.harvestHours = 6
        let p = Profile(name: "t", fields: [FieldConfig(name: "rose")], extras: [bug, pl])
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("extras-\(UUID().uuidString).json")
        try p.save(to: url); defer { try? FileManager.default.removeItem(at: url) }
        let back = try Profile.load(url)
        XCTAssertEqual(back.extras.map(\.kind), ["bug_run", "planters"])
        XCTAssertEqual(back.extras[0].bugs, ["werewolf", "king beetle"])
        XCTAssertEqual(back.extras[0].everyMinutes, 45)
        XCTAssertEqual(back.extras[1].planterFields, ["rose", "", "clover"])
        XCTAssertEqual(back.extras[1].planterTypes, ["petal", "paper", "candy"])
        XCTAssertEqual(back.extras[1].harvestHours, 6)
    }
}

final class FieldColorsTests: XCTestCase {
    func testBlueHiveLikesBlueFieldsAndSkipsKnownRedOnes() {
        XCTAssertTrue(FieldColors.fits(field: "Bamboo", hive: "blue"))
        XCTAssertFalse(FieldColors.fits(field: "rose", hive: "blue"))
    }

    func testMixedHiveAndUnknownFieldsAlwaysFit() {
        XCTAssertTrue(FieldColors.fits(field: "rose", hive: "mixed"))
        XCTAssertTrue(FieldColors.fits(field: "cactus", hive: "red"))
    }

    func testRecommendedFollowsGameOrder() {
        XCTAssertEqual(FieldColors.recommended(for: "red"), ["mushroom", "strawberry", "rose", "pepper"])
        XCTAssertTrue(FieldColors.recommended(for: "mixed").isEmpty)
    }
}

final class RunOrderTests: XCTestCase {
    func testTheSameFieldCanBeInARunTwice() {
        var p = Profile(fields: [FieldConfig(name: "sunflower"), FieldConfig(name: "pine tree"), FieldConfig(name: "sunflower")])
        XCTAssertEqual(Set(p.orderKeys).count, 3)
        let last = "f:" + p.fields[2].id.uuidString
        p.move(last, before: "f:" + p.fields[0].id.uuidString)
        XCTAssertEqual(p.fields.map(\.name), ["sunflower", "sunflower", "pine tree"])
    }

    func testExtrasMoveBetweenFields() {
        var p = Profile(fields: [FieldConfig(name: "sunflower"), FieldConfig(name: "pine tree"), FieldConfig(name: "rose")],
                        extras: [ExtraStep(kind: "bug_run")])
        let bug = "e:" + p.extras[0].id.uuidString
        let sun = "f:" + p.fields[0].id.uuidString, pine = "f:" + p.fields[1].id.uuidString, rose = "f:" + p.fields[2].id.uuidString
        XCTAssertEqual(p.orderKeys.last, bug)               // default: after every field
        p.move(bug, before: pine)
        XCTAssertEqual(p.orderKeys, [sun, bug, pine, rose])
        p.move(rose, before: sun)
        XCTAssertEqual(p.fields.map(\.name), ["rose", "sunflower", "pine tree"])
        XCTAssertEqual(p.orderKeys, [rose, sun, bug, pine])
    }
}

final class PlanterTimerTests: XCTestCase {
    func testOnlyGrownSlotsAreReady() {
        var e = ExtraStep(kind: "planters")
        e.planterFields = ["rose", "pine tree", ""]; e.harvestHours = 4
        e.planterPlanted = [1000, 1000 + 3 * 3600, 1000]
        let now = 1000.0 + 4 * 3600
        XCTAssertEqual(e.planterRemaining(0, now: now), 0)
        XCTAssertEqual(e.planterRemaining(1, now: now), 3 * 3600)
        XCTAssertNil(e.planterRemaining(2, now: now))
        XCTAssertEqual(e.planterSlotsReady(now: now), [0])
    }

    func testPlanterGrowTimeComesFromThePlanterAndTheField() {
        var pl = ExtraStep(kind: "planters")
        pl.planterFields = ["rose", "bamboo", "pine tree"]; pl.planterTypes = ["paper", "hydroponic", "festive"]
        XCTAssertEqual(pl.growHours(0), 1)                      // Natro: paper, 1 hour anywhere
        XCTAssertEqual(pl.growHours(1), 8.73, accuracy: 0.01)   // hydroponic is faster near blue flowers
        XCTAssertEqual(pl.growHours(2), PlanterGrowth.fallbackHours)
        pl.planterPlanted = [1_000, 0, 0]
        XCTAssertEqual(pl.planterRemaining(0, now: 1_000 + 1800), 1800)
        pl.harvestHours = 3                                     // an override still wins
        XCTAssertEqual(pl.growHours(0), 3)
    }
}

final class RoundEstimateTests: XCTestCase {
    func testStepsAddToTheRoundEstimate() {
        var clock = ExtraStep(kind: "pickups"); clock.bugs = ["wealth clock", "honey dispenser"]
        var memory = ExtraStep(kind: "memory"); memory.bugs = ["normal memory match"]
        var planters = ExtraStep(kind: "planters"); planters.planterFields = ["pine tree", "", "bamboo"]
        XCTAssertEqual(clock.estimatedMinutes, 1.4, accuracy: 0.01)
        XCTAssertEqual(memory.estimatedMinutes, 3)
        XCTAssertEqual(planters.estimatedMinutes, 4)
        memory.enabled = false
        XCTAssertEqual(memory.estimatedMinutes, 0)
    }
}

final class LogPolicyTests: XCTestCase {
    private func store(_ values: [String: Any]) -> ConfigStore { ConfigStore(defaults: ["app": values], url: nil) }

    func testLoggingIsOnByDefault() {
        XCTAssertTrue(LogPolicy.isEnabled(store([:])))
    }

    func testTheSwitchWinsOverTheOlderLogFileSetting() {
        XCTAssertFalse(LogPolicy.isEnabled(store(["log_enabled": false])))
        XCTAssertTrue(LogPolicy.isEnabled(store(["log_enabled": true, "log_mode": "off"])))
    }

    func testAnOlderOffLogFileSettingStillTurnsLoggingOff() {
        XCTAssertFalse(LogPolicy.isEnabled(store(["log_mode": "off"])))
        XCTAssertEqual(LogPolicy.fileMode(store(["log_mode": "off"])), "capped")
        XCTAssertEqual(LogPolicy.fileMode(store(["log_mode": "all"])), "all")
    }
}
