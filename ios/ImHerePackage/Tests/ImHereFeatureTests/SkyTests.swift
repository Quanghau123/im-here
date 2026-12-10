import Foundation
import Testing
@testable import ImHereFeature

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600) ?? .gmt
    return calendar
}()

@Suite("Sky")
struct SkyTests {
    @Test func skyMatchesHourBuckets() {
        for hour in 0..<5 { #expect(Sky.forHour(hour) == .night) }
        for hour in 5..<10 { #expect(Sky.forHour(hour) == .dawn) }
        for hour in 10..<16 { #expect(Sky.forHour(hour) == .day) }
        for hour in 16..<19 { #expect(Sky.forHour(hour) == .dusk) }
        for hour in 19..<24 { #expect(Sky.forHour(hour) == .night) }
    }

    @Test func fixedModeOverridesHour() throws {
        let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12)))
        #expect(Sky.current(mode: .auto, at: noon, calendar: calendar) == .day)
        #expect(Sky.current(mode: .night, at: noon, calendar: calendar) == .night)
        #expect(Sky.current(mode: .dawn, at: noon, calendar: calendar) == .dawn)
        #expect(Sky.current(mode: .dusk, at: noon, calendar: calendar) == .dusk)
    }

    @Test func blendedRGBMatchesPureSkyOutsideWindowAndMidpointAtBoundary() throws {
        let noon = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12, minute: 0)))
        let noonRGB = Sky.blendedRGB(at: noon, calendar: calendar)
        #expect(noonRGB.count == 9)
        let dayFirst = channels(Sky.day.hexes[0])
        #expect(abs(noonRGB[0].red - dayFirst[0]) < 0.001)
        #expect(abs(noonRGB[0].green - dayFirst[1]) < 0.001)
        #expect(abs(noonRGB[0].blue - dayFirst[2]) < 0.001)

        // Đúng mốc 10:00 (giữa dawn và day): trộn chính xác 50/50.
        let boundary = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 10, minute: 0)))
        let midRGB = Sky.blendedRGB(at: boundary, calendar: calendar)
        let dawnFirst = channels(Sky.dawn.hexes[0])
        #expect(abs(midRGB[0].red - (dawnFirst[0] + dayFirst[0]) / 2) < 0.001)
        #expect(abs(midRGB[0].green - (dawnFirst[1] + dayFirst[1]) / 2) < 0.001)
        #expect(abs(midRGB[0].blue - (dawnFirst[2] + dayFirst[2]) / 2) < 0.001)

        // Ngoài cửa sổ 45 phút (9:35 = -25 phút so với 10:00): thuần dawn.
        let beforeWindow = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 9, minute: 35)))
        let beforeRGB = Sky.blendedRGB(at: beforeWindow, calendar: calendar)
        #expect(abs(beforeRGB[0].red - dawnFirst[0]) < 0.001)

        // Trong cửa sổ phía trước mốc (9:50 = -10 phút): tiến gần day hơn dawn nhưng chưa tới midpoint.
        let insideBefore = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 9, minute: 50)))
        let insideRGB = Sky.blendedRGB(at: insideBefore, calendar: calendar)
        let minR = min(dawnFirst[0], dayFirst[0])
        let maxR = max(dawnFirst[0], dayFirst[0])
        #expect(insideRGB[0].red > minR && insideRGB[0].red < maxR)
    }

    #if DEBUG
    @MainActor
    @Test func demoDataMeetsSpecAndIncludesCheckOuts() throws {
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 8, minute: 30)))
        let store = DemoData.makeStore(now: now, calendar: calendar)
        defer {
            let root = store.photoURL(for: "2026-12-09").deletingLastPathComponent().deletingLastPathComponent()
            try? FileManager.default.removeItem(at: root)
        }

        #expect(!store.isCheckedIn(on: now))
        #expect(store.data.checkins.count == 26)
        #expect(store.data.offDays.count == 1)
        #expect(store.bestStreak(today: now) == 21)
        #expect(store.streak(today: now) == 5)

        let withCheckOutPhoto = store.data.checkins.values.filter { $0.checkOut?.photoFile != nil }
        let withTimeOnly = store.data.checkins.values.filter { $0.checkOut != nil && $0.checkOut?.photoFile == nil }
        let forgotOut = store.data.checkins.values.filter { $0.checkOut == nil }
        #expect(withCheckOutPhoto.count == 24)
        #expect(withTimeOnly.isEmpty)
        #expect(forgotOut.count == 2)
    }

    @MainActor
    @Test func demoDataSupportsTodayCheckedInAndCheckedOut() throws {
        let now = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 17, minute: 30)))
        let todayKey = calendar.dayKey(for: now)

        let inStore = DemoData.makeStore(now: now, todayMode: .checkedIn, calendar: calendar)
        defer {
            let root = inStore.photoURL(for: todayKey).deletingLastPathComponent().deletingLastPathComponent()
            try? FileManager.default.removeItem(at: root)
        }
        let todayIn = try #require(inStore.data.checkins[todayKey])
        #expect(todayIn.checkOut == nil)

        let outStore = DemoData.makeStore(now: now, todayMode: .checkedOut, calendar: calendar)
        defer {
            let root = outStore.photoURL(for: todayKey).deletingLastPathComponent().deletingLastPathComponent()
            try? FileManager.default.removeItem(at: root)
        }
        let todayOut = try #require(outStore.data.checkins[todayKey])
        #expect(todayOut.checkOut?.photoFile != nil)
        #expect(StreakRules.workedMinutes(todayOut) == 9 * 60 + 33)
    }
    #endif

    /// Chữ phụ (ink 80%) phải đạt WCAG AA 4.5:1 trên từng màu của lưới trời.
    @Test(arguments: [Sky.dawn, .day, .dusk, .night])
    func secondaryInkContrast(_ sky: Sky) {
        for bg in sky.hexes {
            let text = blend(sky.inkHex, over: bg, alpha: Sky.secondaryOpacity)
            let ratio = contrast(text, bg)
            #expect(ratio >= 4.5, "\(sky) nền \(String(bg, radix: 16)): \(ratio)")
        }
    }

    /// Chữ/icon cam trên bề mặt kính (`accentText`) phải đạt WCAG AA 4.5:1 trên từng màu của lưới trời.
    @Test(arguments: [Sky.dawn, .day, .dusk, .night])
    func accentTextContrastOnGlass(_ sky: Sky) {
        let glassAlpha = sky.isDark ? Sky.glassDarkAlpha : Sky.glassLightAlpha
        let glassColor: UInt32 = 0xFFFFFF
        for bg in sky.hexes {
            let glassSurface = blend(glassColor, over: bg, alpha: glassAlpha)
            let ratio = contrastRGB(channels(sky.accentTextHex), glassSurface)
            #expect(ratio >= 4.5, "\(sky) kính trên \(String(bg, radix: 16)): \(ratio)")
        }
    }

    @Test func skyGreetingsAndSettingsStatusText() {
        #expect(Sky.dawn.greeting == "Sáng sớm dịu nhẹ")
        #expect(Sky.day.greeting == "Nắng chiều dịu")
        #expect(Sky.dusk.greeting == "Hoàng hôn êm ả")
        #expect(Sky.night.greeting == "Đêm yên tĩnh")

        #expect(Sky.settingsStatusText(sky: .day, mode: .auto) == "Ban ngày · Tự động")
        #expect(Sky.settingsStatusText(sky: .night, mode: .night) == "Đêm · Cố định")
        #expect(Sky.settingsStatusText(sky: .dawn, mode: .dawn) == "Sáng sớm · Cố định")
        #expect(Sky.settingsStatusText(sky: .dusk, mode: .auto) == "Hoàng hôn · Tự động")
    }

    @Test func constellationStarCountClampsToSeven() {
        #expect(SkyAtmosphere.constellationStarCount(streak: -2) == 0)
        #expect(SkyAtmosphere.constellationStarCount(streak: 0) == 0)
        #expect(SkyAtmosphere.constellationStarCount(streak: 1) == 1)
        #expect(SkyAtmosphere.constellationStarCount(streak: 5) == 5)
        #expect(SkyAtmosphere.constellationStarCount(streak: 7) == 7)
        #expect(SkyAtmosphere.constellationStarCount(streak: 21) == 7)
    }

    @Test func ambientMotionPausedGate() {
        // Chỉ chạy khi không Reduce Motion, không Low Power, và scene đang active.
        #expect(!SkyAtmosphere.isPaused(reduceMotion: false, isLowPower: false, isSceneActive: true))

        // Bất kỳ điều kiện nào bật đều dừng hoạt ảnh nền.
        #expect(SkyAtmosphere.isPaused(reduceMotion: true, isLowPower: false, isSceneActive: true))
        #expect(SkyAtmosphere.isPaused(reduceMotion: false, isLowPower: true, isSceneActive: true))
        #expect(SkyAtmosphere.isPaused(reduceMotion: false, isLowPower: false, isSceneActive: false))
        #expect(SkyAtmosphere.isPaused(reduceMotion: true, isLowPower: true, isSceneActive: false))
    }

    @Test func pausedStateStopsMeshDriftAndShootingStar() {
        let stoppedDrift = SkyAtmosphere.meshCenterOffset(elapsed: 12.5, paused: true)
        #expect(stoppedDrift.dx == 0 && stoppedDrift.dy == 0)
        #expect(SkyAtmosphere.shootingStarPeriod >= 40)
        #expect(SkyAtmosphere.shootingStarProgress(elapsed: 41.7, paused: true) == nil)
        #expect(SkyAtmosphere.shootingStarProgress(elapsed: 41.7, paused: false) != nil)
        #expect(SkyAtmosphere.shootingStarProgress(elapsed: 10.0, paused: false) == nil)

        // Cung mặt trời/trăng nằm trong 0…1.
        #expect(SkyAtmosphere.celestialProgress(hourFloat: 5.0, isNight: false) == 0)
        #expect(SkyAtmosphere.celestialProgress(hourFloat: 12.0, isNight: false) == 0.5)
        #expect(SkyAtmosphere.celestialProgress(hourFloat: 19.0, isNight: false) == 1)
        #expect(SkyAtmosphere.celestialProgress(hourFloat: 19.0, isNight: true) == 0)
        #expect(SkyAtmosphere.celestialProgress(hourFloat: 0.0, isNight: true) == 0.5)
        #expect(SkyAtmosphere.celestialProgress(hourFloat: 5.0, isNight: true) == 1)
    }
}

private func channels(_ hex: UInt32) -> [Double] {
    [hex >> 16 & 0xFF, hex >> 8 & 0xFF, hex & 0xFF].map { Double($0) / 255 }
}

private func blend(_ top: UInt32, over bottom: UInt32, alpha: Double) -> [Double] {
    zip(channels(top), channels(bottom)).map { alpha * $0 + (1 - alpha) * $1 }
}

private func luminance(_ rgb: [Double]) -> Double {
    let lin = rgb.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
    return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]
}

private func contrast(_ text: [Double], _ bg: UInt32) -> Double {
    contrastRGB(text, channels(bg))
}

private func contrastRGB(_ a: [Double], _ b: [Double]) -> Double {
    let la = luminance(a), lb = luminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

@Suite("Companion")
struct CompanionTests {
    /// Giá trị lưu trong UserDefaults phải ổn định: đổi rawValue sẽ làm mất lựa chọn cũ của người dùng.
    @Test func storedValuesAreStable() {
        #expect(Companion.allCases.map(\.rawValue) == ["off", "dom", "cloud", "sparrow", "cat", "panda"])
        #expect(Companion(rawValue: "off") == .off)
        #expect(Companion(rawValue: "dom") == .dom)
        #expect(Companion(rawValue: "cloud") == .cloud)
        #expect(!Companion.off.isVisible)
        #expect(Companion.allCases.filter(\.isVisible).count == 5)
    }

    @Test func backupAcceptsLegacyAndNewCompanionValues() throws {
        for companion in Companion.allCases {
            let json = Data(#"{"skyMode":"auto","companion":"\#(companion.rawValue)"}"#.utf8)
            let preferences = try JSONDecoder().decode(AttendanceBackupPreferences.self, from: json)
            #expect(preferences.isValid)
        }
    }
}
