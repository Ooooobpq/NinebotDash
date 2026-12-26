import XCTest
@testable import NinebotDashCore

final class EnergyMeterTests: XCTestCase {
    func testConsumptionAndRange() {
        let m = EnergyMeter()
        // 36 km/h at 1080 W for 100 s = 1 km, 30 Wh
        for _ in 0..<100 { m.update(dt: 1, powerWatts: 1080, volts: 72, speedKmh: 36, remainingAh: 10) }
        XCTAssertEqual(m.stats.whPerKm ?? 0, 30, accuracy: 0.01)
        XCTAssertEqual(m.stats.rangeKm ?? 0, 24, accuracy: 0.1)
    }

    func testSkipsStaleDataAndCharging() {
        let m = EnergyMeter()
        m.update(dt: 1, powerWatts: nil, volts: 72, speedKmh: 36, remainingAh: 10)
        m.update(dt: 1, powerWatts: -500, volts: 72, speedKmh: 0, remainingAh: 10)
        XCTAssertEqual(m.stats.distanceKm, 0)
        XCTAssertEqual(m.stats.regenWh, 0)
    }
}
