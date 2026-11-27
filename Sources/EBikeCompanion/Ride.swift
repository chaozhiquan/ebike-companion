import Foundation
import CoreLocation

/// GPS 骑行记录：不依赖车辆硬件，任何车都能用
final class RideTracker: NSObject, ObservableObject {
    @Published var isRiding = false
    @Published var distanceKm: Double = 0
    @Published var elapsedSec: Int = 0
    @Published var currentSpeedKmh: Double = 0
    @Published var maxSpeedKmh: Double = 0

    private let manager = CLLocationManager()
    private var lastLocation: CLLocation?
    private var startDate: Date?
    private var socStart: Int?
    private var timer: Timer?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .otherNavigation
        manager.distanceFilter = 5
    }

    func start(socStart: Int?) {
        self.socStart = socStart
        distanceKm = 0
        elapsedSec = 0
        currentSpeedKmh = 0
        maxSpeedKmh = 0
        lastLocation = nil
        startDate = Date()
        isRiding = true
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.startUpdatingLocation()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self, self.isRiding else { return }
            self.elapsedSec += 1
        }
    }

    /// 结束并生成一条骑行记录
    func stop(socEnd: Int?) -> RideRecord? {
        guard isRiding, let start = startDate else { return nil }
        isRiding = false
        manager.stopUpdatingLocation()
        timer?.invalidate()
        let rec = RideRecord(start: start, end: Date(), distanceKm: distanceKm,
                             maxSpeedKmh: maxSpeedKmh, socStart: socStart, socEnd: socEnd)
        startDate = nil
        return rec
    }
}

extension RideTracker: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isRiding else { return }
        for loc in locations {
            guard loc.horizontalAccuracy >= 0, loc.horizontalAccuracy < 40 else { continue }
            if let last = lastLocation {
                let d = loc.distance(from: last)
                // 过滤 GPS 漂移：两次定位间隔内的移动至少 2 米才计入
                if d >= 2 { distanceKm += d / 1000.0 }
            }
            lastLocation = loc
            if loc.speed >= 0 {
                currentSpeedKmh = loc.speed * 3.6
                maxSpeedKmh = max(maxSpeedKmh, currentSpeedKmh)
            }
        }
    }
}
