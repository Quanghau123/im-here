import Foundation
import Observation

/// Theo dõi Low Power Mode (`ProcessInfo.isLowPowerModeEnabled`) theo chuẩn Swift 6 Concurrency, không dùng GCD.
/// Đặt cục bộ trong `SkyBackground` (không đưa vào `@Environment`) để không làm vẽ lại `TabView` (P2-23).
@MainActor
@Observable
final class AmbientPowerMonitor {
    private(set) var isLowPowerModeEnabled: Bool

    init(isLowPowerModeEnabled: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled) {
        self.isLowPowerModeEnabled = isLowPowerModeEnabled
    }

    /// Lắng nghe `NSProcessInfoPowerStateDidChange` cho tới khi task của view bị huỷ.
    func observe() async {
        isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
        for await _ in NotificationCenter.default.notifications(named: .NSProcessInfoPowerStateDidChange) {
            isLowPowerModeEnabled = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }
}
