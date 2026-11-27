import Foundation

// MARK: - Records

struct ChargeRecord: Identifiable, Codable {
    var id: UUID = UUID()
    var date: Date = Date()
    var odometerKm: Double = 0      // 仪表总里程（充电时）
    var socBefore: Int = 20         // 充电前电量 %
    var socAfter: Int = 100         // 充电后电量 %
}

struct RideRecord: Identifiable, Codable {
    var id: UUID = UUID()
    var start: Date = Date()
    var end: Date = Date()
    var distanceKm: Double = 0
    var maxSpeedKmh: Double = 0
    var socStart: Int? = nil        // 出发时电量 %（蓝牙实时或手动）
    var socEnd: Int? = nil          // 到达时电量 %
}

struct MaintenanceItem: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var intervalKm: Double          // 每多少公里做一次
    var lastDoneOdometerKm: Double  // 上次做时的总里程
}

struct AppSettings: Codable, Equatable {
    var vehicleName: String = "王甫"
    var nominalFullRangeKm: Double = 110   // 标称满电续航（新车）
    var batteryCapacityKwh: Double = 2.4   // 电池容量，用于估算电费
    var pricePerKwh: Double = 0.6          // 电价 元/度
    var odometerKm: Double = 0             // 当前仪表总里程（手动维护）
}

// MARK: - Store

final class DataStore: ObservableObject {
    @Published var charges: [ChargeRecord] = []
    @Published var rides: [RideRecord] = []
    @Published var maintenance: [MaintenanceItem] = []
    @Published var settings = AppSettings()

    private struct Snapshot: Codable {
        var charges: [ChargeRecord]
        var rides: [RideRecord]
        var maintenance: [MaintenanceItem]
        var settings: AppSettings
    }

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("ebike-store.json")
    }

    init() {
        load()
        if maintenance.isEmpty {
            maintenance = [
                MaintenanceItem(name: "刹车片检查", intervalKm: 3000, lastDoneOdometerKm: 0),
                MaintenanceItem(name: "轮胎磨损与胎压", intervalKm: 5000, lastDoneOdometerKm: 0),
                MaintenanceItem(name: "齿轮油更换", intervalKm: 8000, lastDoneOdometerKm: 0),
            ]
        }
    }

    func save() {
        let snap = Snapshot(charges: charges, rides: rides, maintenance: maintenance, settings: settings)
        if let data = try? JSONEncoder().encode(snap) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        charges = snap.charges
        rides = snap.rides
        maintenance = snap.maintenance
        settings = snap.settings
    }

    // MARK: - Derived values

    /// 当前已知总里程：设置值、充电记录、骑行累计三者取最大
    var currentOdometerKm: Double {
        let fromCharges = charges.map { $0.odometerKm }.max() ?? 0
        return max(settings.odometerKm, fromCharges)
    }

    /// 最近一次有记录的电量（充电后或骑行结束），附来源时间
    var lastKnownSOC: (soc: Int, date: Date)? {
        var best: (Int, Date)? = nil
        for c in charges {
            if best == nil || c.date > best!.1 { best = (c.socAfter, c.date) }
        }
        for r in rides {
            if let e = r.socEnd, best == nil || r.end > best!.1 { best = (e, r.end) }
        }
        return best
    }

    /// 用相邻两次充电之间的「里程差 / 电量差」估算真实满电续航，取最近 5 段中位数
    var learnedFullRangeKm: Double? {
        let sorted = charges.sorted { $0.date < $1.date }
        guard sorted.count >= 2 else { return nil }
        var segments: [Double] = []
        for i in 1..<sorted.count {
            let prev = sorted[i - 1], cur = sorted[i]
            let used = prev.socAfter - cur.socBefore
            let km = cur.odometerKm - prev.odometerKm
            if used >= 10, km > 1 {
                segments.append(km / Double(used) * 100.0)
            }
        }
        guard !segments.isEmpty else { return nil }
        let recent = Array(segments.suffix(5)).sorted()
        return recent[recent.count / 2]
    }

    /// 当前采用的满电续航：有实测用实测，否则用标称
    var effectiveFullRangeKm: Double {
        learnedFullRangeKm ?? settings.nominalFullRangeKm
    }

    func estimatedRangeKm(soc: Int) -> Double {
        effectiveFullRangeKm * Double(soc) / 100.0
    }

    var ridesThisMonthKm: Double {
        let cal = Calendar.current
        return rides.filter { cal.isDate($0.start, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.distanceKm }
    }

    /// 本月充电花费估算：补入电量比例 × 电池容量 × 电价（充电损耗按 1.15 估）
    var chargeCostThisMonth: Double {
        let cal = Calendar.current
        let sum = charges.filter { cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0.0) { acc, c in
                acc + Double(max(0, c.socAfter - c.socBefore)) / 100.0 * settings.batteryCapacityKwh * 1.15 * settings.pricePerKwh
            }
        return sum
    }

    /// 电池衰减：实测满电续航相对标称的下降百分比，没有实测数据时为 nil
    var rangeDecayPercent: Double? {
        guard let learned = learnedFullRangeKm, settings.nominalFullRangeKm > 0 else { return nil }
        return max(0, (settings.nominalFullRangeKm - learned) / settings.nominalFullRangeKm * 100.0)
    }

    func maintenanceDue(_ item: MaintenanceItem) -> Bool {
        currentOdometerKm - item.lastDoneOdometerKm >= item.intervalKm
    }
}
