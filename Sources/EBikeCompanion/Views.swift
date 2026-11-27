import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("车辆", systemImage: "bolt.circle") }
            RideView()
                .tabItem { Label("骑行", systemImage: "bicycle") }
            RecordsView()
                .tabItem { Label("记录", systemImage: "list.bullet.rectangle") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .tint(Theme.brand)
    }
}

// MARK: - 首页（参考极核 App 首页版式）

struct HomeView: View {
    @EnvironmentObject var store: DataStore
    @EnvironmentObject var ble: BLEManager
    @State private var showDevices = false
    @State private var showAddCharge = false

    private var socInfo: (soc: Int, caption: String)? {
        if let live = ble.live {
            return (live.soc, "实时数据 · 保护板已连接")
        }
        if let last = store.lastKnownSOC {
            return (last.soc, "上次记录 · \(timeAgo(last.date))")
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bgGradient.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        socBlock
                        if let live = ble.live { liveStrip(live) }
                        bikeArt
                        quickActions
                        statCards
                        if let live = ble.live, !live.cellsMV.isEmpty { cellCard(live) }
                        maintenanceCard
                        Spacer(minLength: 8)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showDevices) { DeviceSheet() }
            .sheet(isPresented: $showAddCharge) { AddChargeView() }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text(store.settings.vehicleName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(Theme.ink)
            Spacer()
            Button { showDevices = true } label: {
                Image(systemName: "bluetooth")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(ble.connectedName != nil ? .white : Theme.brand)
                    .frame(width: 48, height: 48)
                    .background(ble.connectedName != nil ? Theme.brand : Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
            }
        }
    }

    private var socBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let info = socInfo {
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    Text("\(info.soc)")
                        .font(.system(size: 56, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Text("%").font(.system(size: 20, weight: .medium))
                    Text("\(fmt(store.estimatedRangeKm(soc: info.soc)))km")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundColor(Theme.ink)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.10))
                        Capsule().fill(Theme.ink)
                            .frame(width: geo.size.width * CGFloat(info.soc) / 100.0)
                    }
                }
                .frame(height: 5)
                Text(info.caption)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            } else {
                Text("-- %").font(.system(size: 40, weight: .bold)).foregroundColor(Theme.ink)
                Text("暂无电量数据：连接蚂蚁保护板可自动读取，或先记一笔充电")
                    .font(.system(size: 13)).foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func liveStrip(_ live: BMSLive) -> some View {
        HStack(spacing: 0) {
            liveCell("电压", "\(fmt(live.voltage, 1)) V")
            liveCell("电流", "\(fmt(live.current, 1)) A")
            liveCell("功率", "\(fmt(live.power)) W")
            liveCell("温度", live.tempsC.first.map { "\(fmt($0))°C" } ?? "--")
        }
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func liveCell(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 16, weight: .semibold)).foregroundColor(Theme.ink)
            Text(title).font(.system(size: 11)).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var bikeArt: some View {
        Group {
            if let img = BikeArt.image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 185)
            } else {
                Image(systemName: "bicycle")
                    .font(.system(size: 90))
                    .foregroundColor(.secondary)
                    .frame(height: 185)
            }
        }
    }

    private var quickActions: some View {
        HStack(spacing: 44) {
            roundAction(icon: "plus.circle", label: "记充电") { showAddCharge = true }
            roundAction(icon: "dot.radiowaves.left.and.right", label: "找设备") { showDevices = true }
        }
        .frame(maxWidth: .infinity)
    }

    private func roundAction(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 24))
                    .foregroundColor(Theme.ink)
                    .frame(width: 62, height: 62)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
                Text(label).font(.system(size: 13)).foregroundColor(.secondary)
            }
        }
    }

    private var statCards: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            statCard("本月骑行", "\(fmt(store.ridesThisMonthKm, 1)) km")
            statCard("本月电费（估算）", "¥\(fmt(store.chargeCostThisMonth, 1))")
            statCard("满电续航（\(store.learnedFullRangeKm != nil ? "实测" : "标称")）",
                     "\(fmt(store.effectiveFullRangeKm)) km")
            if let decay = store.rangeDecayPercent {
                statCard("续航衰减", "\(fmt(decay, 1)) %")
            } else {
                statCard("总里程", "\(fmt(store.currentOdometerKm)) km")
            }
        }
    }

    private func statCard(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.system(size: 20, weight: .semibold)).foregroundColor(Theme.ink)
            Text(title).font(.system(size: 12)).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func cellCard(_ live: BMSLive) -> some View {
        let spread = live.cellSpreadMV
        return VStack(alignment: .leading, spacing: 6) {
            Text("电芯状态").font(.system(size: 15, weight: .semibold)).foregroundColor(Theme.ink)
            Text("共 \(live.cellsMV.count) 串 · 最高 \(live.cellsMV.max() ?? 0) mV · 最低 \(live.cellsMV.min() ?? 0) mV · 压差 \(spread) mV")
                .font(.system(size: 13)).foregroundColor(.secondary)
            if spread > 50 {
                Text("压差偏大，建议做一次均衡充电")
                    .font(.system(size: 13)).foregroundColor(.orange)
            }
            Text("循环次数 \(live.cycles) 次 · 剩余容量 \(fmt(live.remainingAh, 1)) / \(fmt(live.nominalAh, 1)) Ah")
                .font(.system(size: 13)).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var maintenanceCard: some View {
        let due = store.maintenance.filter { store.maintenanceDue($0) }
        return Group {
            if !due.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("保养提醒").font(.system(size: 15, weight: .semibold)).foregroundColor(Theme.ink)
                    ForEach(due) { item in
                        Text("· \(item.name) 已到期（每 \(fmt(item.intervalKm)) km）")
                            .font(.system(size: 13)).foregroundColor(.orange)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.white.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }
}

// MARK: - 骑行页

struct RideView: View {
    @EnvironmentObject var store: DataStore
    @EnvironmentObject var ble: BLEManager
    @EnvironmentObject var ride: RideTracker
    @State private var draftEndSOC: Int = 0
    @State private var pendingRecord: RideRecord? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bgGradient.ignoresSafeArea()
                VStack(spacing: 22) {
                    Spacer()
                    Text(fmt(ride.isRiding ? ride.currentSpeedKmh : 0, 0))
                        .font(.system(size: 84, weight: .bold))
                        .foregroundColor(Theme.ink)
                    Text("km/h").foregroundColor(.secondary)
                    HStack(spacing: 34) {
                        rideStat("距离", "\(fmt(ride.distanceKm, 2)) km")
                        rideStat("时长", durationText(ride.elapsedSec))
                        rideStat("最高", "\(fmt(ride.maxSpeedKmh)) km/h")
                    }
                    Spacer()
                    if ride.isRiding {
                        Button {
                            let endSOC = ble.live?.soc
                            if let rec = ride.stop(socEnd: endSOC) {
                                draftEndSOC = endSOC ?? store.lastKnownSOC?.soc ?? 0
                                pendingRecord = rec
                            }
                        } label: {
                            Text("结束骑行")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Color.red.opacity(0.85))
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    } else if pendingRecord != nil {
                        finishForm
                    } else {
                        Button {
                            ride.start(socStart: ble.live?.soc ?? store.lastKnownSOC?.soc)
                        } label: {
                            Text("开始骑行")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(Theme.brand)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        Text("用手机 GPS 记录距离与速度，不依赖车辆硬件")
                            .font(.system(size: 12)).foregroundColor(.secondary)
                    }
                    Spacer().frame(height: 10)
                }
                .padding(.horizontal, 24)
            }
            .navigationTitle("骑行")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var finishForm: some View {
        VStack(spacing: 12) {
            Text("本次骑行 \(fmt(pendingRecord?.distanceKm ?? 0, 2)) km")
                .font(.system(size: 16, weight: .medium))
            Stepper("结束电量：\(draftEndSOC)%", value: $draftEndSOC, in: 0...100)
            HStack(spacing: 12) {
                Button("不保存") { pendingRecord = nil }
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(Color.white).clipShape(RoundedRectangle(cornerRadius: 12))
                Button("保存记录") {
                    if var rec = pendingRecord {
                        rec.socEnd = draftEndSOC
                        store.rides.append(rec)
                        store.save()
                    }
                    pendingRecord = nil
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(Theme.brand).clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.8))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func rideStat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 18, weight: .semibold)).foregroundColor(Theme.ink)
            Text(title).font(.system(size: 12)).foregroundColor(.secondary)
        }
    }

    private func durationText(_ sec: Int) -> String {
        String(format: "%d:%02d", sec / 60, sec % 60)
    }
}
