// Bella's Reef iOS — closed source.

import BellasReefAPI
import Foundation

/// Renders `GET /api/v1/hub-status` (the hub machine's own vitals) into the
/// strings the System tab's Hub status leaf shows. Pure functions, tested
/// against coco's measured values — the same fixtures the backend pins.
public enum HubStatusFormat {

    /// The fresher of the fetched snapshot and the stream's live `host` frame
    /// (contracts 4.5.0), as the one type the System tab renders. A fetch
    /// alone froze the leaf at whatever it read on appearance — 59.5 °C for
    /// eleven minutes on 2026-10-02 while coco was off.
    public static func freshest(
        fetched: Components.Schemas.HubStatusView?, live: Components.Schemas.HostStatus?
    ) -> Components.Schemas.HubStatusView? {
        guard let live else { return fetched }
        if let fetched, fetched.updatedAt >= live.emittedAt { return fetched }
        return .init(
            cpuCount: live.cpuCount, load15m: live.load15m, load1m: live.load1m,
            load5m: live.load5m, memAvailableKb: live.memAvailableKb,
            memTotalKb: live.memTotalKb, tempC: live.tempC, updatedAt: live.emittedAt,
            uptimeS: live.uptimeS
        )
    }

    /// "555 MB of 991 MB" — used derived as total minus available, the same
    /// arithmetic `free -m` prints as "used" plus cache pressure honesty:
    /// MemAvailable is what the kernel says could be had, which is the number
    /// an operator actually wants.
    public static func memoryLine(totalKB: Int, availableKB: Int) -> String {
        let usedMB = (totalKB - availableKB) / 1024
        let totalMB = totalKB / 1024
        return "\(usedMB) MB of \(totalMB) MB"
    }

    /// Used fraction for the capsule bar; 0 when the total is unknown rather
    /// than a division by zero.
    public static func memoryFraction(totalKB: Int, availableKB: Int) -> Double {
        guard totalKB > 0 else { return 0 }
        return Double(totalKB - availableKB) / Double(totalKB)
    }

    /// "0.42 · 0.38 · 0.33" — the classic 1/5/15 triple, in that order.
    public static func loadLine(load1m: Double, load5m: Double, load15m: Double) -> String {
        [load1m, load5m, load15m].map { String(format: "%.2f", $0) }.joined(separator: " · ")
    }

    /// "46.3 °C" or "115.3 °F"; nil renders as an em dash — a host with no
    /// thermal zone reports nothing, and nothing must never look like
    /// freezing.
    ///
    /// In the operator's unit, like every other temperature in the app. It
    /// was hardcoded Celsius until 2026-12-22, when the System tab showed
    /// "55.1 °C" two rows above a Units footer promising Fahrenheit.
    public static func temperatureLine(
        tempC: Double?, unit: TemperatureUnitPreference, locale: Locale = .current
    ) -> String {
        guard let tempC else { return "—" }
        let value = TemperatureDisplay.value(celsius: tempC, as: unit, locale: locale)
        return "\(value) \(TemperatureDisplay.symbol(for: unit, locale: locale))"
    }

    /// Coarse on purpose: uptime is a "since when" answer, not a stopwatch.
    public static func uptimeLine(seconds: Double) -> String {
        let total = Int(seconds)
        if total < 60 { return "less than a minute" }
        let days = total / 86400
        let hours = (total % 86400) / 3600
        let minutes = (total % 3600) / 60
        if days > 0 { return "\(days) d \(hours) h" }
        if hours > 0 { return "\(hours) h \(minutes) min" }
        return "\(minutes) min"
    }
}
