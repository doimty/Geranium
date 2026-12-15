//
//  LocationSpoofingEngine.swift
//  Geranium
//
//  Created by Codex on 22.05.2024.
//

import Foundation
import CoreLocation

@MainActor
final class LocationSpoofingEngine: ObservableObject {
    @Published private(set) var session = LocationSpoofingSession()
    /// 恢复出的用户原始选点（GCJ-02，未纠偏），用于地图上重新放回选中点。
    private(set) var restoredSourcePoint: LocationPoint?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        restorePersistedSession()
    }

    func startSpoofing(point: LocationPoint) {
        let correctedPoint = apply(point)
        session.state = .running(correctedPoint)
        session.lastError = nil
        persist(point)
    }

    func stopSpoofing() {
        LocSimManager.stopLocSim()
        session.state = .idle
        restoredSourcePoint = nil
        defaults.removeObject(forKey: Keys.activeSession)
    }

    func recordError(_ error: LocationSpoofingError) {
        session.lastError = error
    }

    // MARK: - 模拟状态持久化
    //
    // 模拟状态原来只存在内存里。App 退到后台被系统回收（或被划掉）后，locationd 里的模拟仍在运行，
    // 但重新打开时 session 回到 .idle、selectedLocation 为空：状态显示「已关闭」，按钮变成灰色的
    // 「开始模拟」，也无法停止。现在开启时把选点和本次开机时间写入 UserDefaults，停止时清除；
    // 启动时若同一次开机内记录还在，就恢复状态并重新下发一次同一位置（防止 locationd 被重启过）。
    // 重启手机后模拟本身已失效，记录按开机时间作废。

    private enum Keys {
        static let activeSession = "locsim.activeSession"
    }

    private struct PersistedSession: Codable {
        var latitude: Double
        var longitude: Double
        var altitude: Double
        var label: String?
        var note: String?
        var bootTime: TimeInterval
    }

    @discardableResult
    private func apply(_ point: LocationPoint) -> LocationPoint {
        let correctedCoordinate = CoordTransform.gcj02ToWgs84(point.coordinate)
        let correctedPoint = LocationPoint(coordinate: correctedCoordinate, altitude: point.altitude, label: point.label, note: point.note)

        let location = CLLocation(coordinate: correctedPoint.coordinate,
                                  altitude: correctedPoint.altitude,
                                  horizontalAccuracy: 5,
                                  verticalAccuracy: 5,
                                  timestamp: Date())

        LocSimManager.startLocSim(location: location)
        return correctedPoint
    }

    private func persist(_ point: LocationPoint) {
        guard let boot = Self.bootTime() else { return }
        let record = PersistedSession(latitude: point.latitude, longitude: point.longitude, altitude: point.altitude,
                                      label: point.label, note: point.note, bootTime: boot)
        if let data = try? JSONEncoder().encode(record) {
            defaults.set(data, forKey: Keys.activeSession)
        }
    }

    private func restorePersistedSession() {
        guard let data = defaults.data(forKey: Keys.activeSession),
              let record = try? JSONDecoder().decode(PersistedSession.self, from: data) else { return }
        // 开机时间对不上 = 手机重启过，模拟已失效，丢弃记录。
        guard let boot = Self.bootTime(), abs(boot - record.bootTime) < 2 else {
            defaults.removeObject(forKey: Keys.activeSession)
            return
        }
        let source = LocationPoint(latitude: record.latitude, longitude: record.longitude, altitude: record.altitude,
                                   label: record.label, note: record.note)
        let corrected = apply(source)
        restoredSourcePoint = source
        session.state = .running(corrected)
    }

    private static func bootTime() -> TimeInterval? {
        var tv = timeval()
        var size = MemoryLayout<timeval>.stride
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        guard sysctl(&mib, 2, &tv, &size, nil, 0) == 0 else { return nil }
        return TimeInterval(tv.tv_sec) + TimeInterval(tv.tv_usec) / 1_000_000
    }
}
