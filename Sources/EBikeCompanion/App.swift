import SwiftUI

@main
struct EBikeCompanionApp: App {
    @StateObject private var store = DataStore()
    @StateObject private var ble = BLEManager()
    @StateObject private var ride = RideTracker()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(ble)
                .environmentObject(ride)
                .preferredColorScheme(.light)
        }
    }
}

enum Theme {
    static let brand = Color(red: 0.14, green: 0.42, blue: 0.99)   // 潮之圈蓝 #246BFD
    static let ink = Color(red: 0.09, green: 0.12, blue: 0.20)
    static let bgTop = Color(red: 0.84, green: 0.88, blue: 0.94)
    static let bgBottom = Color(red: 0.96, green: 0.97, blue: 0.99)
    static var bgGradient: LinearGradient {
        LinearGradient(colors: [bgTop, bgBottom], startPoint: .top, endPoint: .bottom)
    }
}

/// 车辆图（打包资源，取自车主本人车辆渲染图）
enum BikeArt {
    static let image: UIImage? = {
        guard let url = Bundle.module.url(forResource: "bike", withExtension: "png"),
              let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }()
}

func fmt(_ v: Double, _ digits: Int = 0) -> String {
    String(format: "%.\(digits)f", v)
}

func timeAgo(_ date: Date) -> String {
    let f = RelativeDateTimeFormatter()
    f.unitsStyle = .short
    return f.localizedString(for: date, relativeTo: Date())
}
