// SPDX-License-Identifier: GPL-3.0-only
import Foundation

/// Ride energy meter: BMS pack power + controller speed, accumulated over the same intervals.
public final class EnergyMeter: @unchecked Sendable {
    public struct Stats: Sendable, Equatable {
        public var powerWatts: Double?
        public var usedWh = 0.0
        public var regenWh = 0.0
        public var distanceKm = 0.0
        public var whPerKm: Double?
        public var rangeKm: Double?
    }

    private let lock = NSLock()
    private var s = Stats()
    private var segments: [(km: Double, wh: Double)] = []
    private var voltSeconds = 0.0
    private var seconds = 0.0
    private let minKm = 0.5
    private let windowKm = 3.0

    public static let shared = EnergyMeter()
    public init() {}

    public var stats: Stats { lock.lock(); defer { lock.unlock() }; return s }

    public func reset() {
        lock.lock(); defer { lock.unlock() }
        s = Stats(); segments = []; voltSeconds = 0; seconds = 0
    }

    /// `powerWatts`: positive = discharge. Pass nil for stale data; that interval is skipped entirely.
    public func update(dt: Double, powerWatts: Double?, volts: Double?,
                       speedKmh: Double?, remainingAh: Double?) {
        lock.lock(); defer { lock.unlock() }
        s.powerWatts = powerWatts
        guard let p = powerWatts, let v = volts, let speed = speedKmh,
              dt > 0, dt <= 2 else { return }
        let moving = speed >= 1
        // Negative power while parked is charging, not regen.
        if !moving && p < 0 { return }
        let wh = p * dt / 3600
        let km = moving ? speed * dt / 3600 : 0
        if wh >= 0 { s.usedWh += wh } else { s.regenWh -= wh }
        s.distanceKm += km
        voltSeconds += v * dt
        seconds += dt

        // 100 m segments for the recent-consumption window.
        if let last = segments.last, last.km < 0.1 {
            segments[segments.count - 1] = (last.km + km, last.wh + wh)
        } else {
            segments.append((km, wh))
        }
        while segments.count > 1,
              segments.reduce(0, { $0 + $1.km }) - segments[0].km >= windowKm {
            segments.removeFirst()
        }

        s.whPerKm = s.distanceKm >= minKm ? (s.usedWh - s.regenWh) / s.distanceKm : nil
        let recentKm = segments.reduce(0) { $0 + $1.km }
        let recentWh = segments.reduce(0) { $0 + $1.wh }
        if s.distanceKm >= minKm, recentKm > 0, recentWh > 0, let ah = remainingAh {
            s.rangeKm = ah * (voltSeconds / seconds) / (recentWh / recentKm)
        } else {
            s.rangeKm = nil
        }
    }
}
