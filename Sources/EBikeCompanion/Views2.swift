import SwiftUI

// MARK: - 记录页

struct RecordsView: View {
    @EnvironmentObject var store: DataStore
    @State private var showAddCharge = false

    private static let dateFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm"
        return f
    }()

    var body: some View {
        NavigationStack {
            List {
                Section("续航分析") {
                    if let learned = store.learnedFullRangeKm {
                        LabeledContent("实测满电续航", value: "\(fmt(learned)) km")
                        if let decay = store.rangeDecayPercent {
                            LabeledContent("较新车衰减", value: "\(fmt(decay, 1)) %")
                        }
                    } else {
                        Text("至少记 2 次充电（带总里程）后，这里会算出真实满电续航和电池衰减")
                            .font(.system(size: 13)).foregroundColor(.secondary)
                    }
                }
                Section {
                    ForEach(store.charges.sorted { $0.date > $1.date }) { c in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Self.dateFmt.string(from: c.date)).font(.system(size: 15))
                                Text("里程 \(fmt(c.odometerKm)) km").font(.system(size: 12)).foregroundColor(.secondary)
                            }
                            Spacer()
                            Text("\(c.socBefore)% → \(c.socAfter)%")
                                .font(.system(size: 15, weight: .medium))
                        }
                    }
                    .onDelete { idx in
                        let sorted = store.charges.sorted { $0.date > $1.date }
                        for i in idx {
                            store.charges.removeAll { $0.id == sorted[i].id }
                        }
                        store.save()
                    }
                } header: {
                    HStack {
                        Text("充电记录")
                        Spacer()
                        Button("＋ 添加") { showAddCharge = true }.font(.system(size: 14))
                    }
                }
                Section("骑行记录") {
                    if store.rides.isEmpty {
                        Text("暂无骑行记录，去骑行页开始第一次记录")
                            .font(.system(size: 13)).foregroundColor(.secondary)
                    }
                    ForEach(store.rides.sorted { $0.start > $1.start }) { r in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Self.dateFmt.string(from: r.start)).font(.system(size: 15))
                                Text("最高 \(fmt(r.maxSpeedKmh)) km/h").font(.system(size: 12)).foregroundColor(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(fmt(r.distanceKm, 1)) km").font(.system(size: 15, weight: .medium))
                                if let s = r.socStart, let e = r.socEnd {
                                    Text("电量 \(s)% → \(e)%").font(.system(size: 12)).foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { idx in
                        let sorted = store.rides.sorted { $0.start > $1.start }
                        for i in idx {
                            store.rides.removeAll { $0.id == sorted[i].id }
                        }
                        store.save()
                    }
                }
            }
            .navigationTitle("记录")
            .sheet(isPresented: $showAddCharge) { AddChargeView() }
        }
    }
}

// MARK: - 添加充电记录

struct AddChargeView: View {
    @EnvironmentObject var store: DataStore
    @Environment(\.dismiss) private var dismiss
    @State private var odometer: Double = 0
    @State private var socBefore: Int = 20
    @State private var socAfter: Int = 100

    var body: some View {
        NavigationStack {
            Form {
                Section("本次充电") {
                    HStack {
                        Text("仪表总里程 (km)")
                        Spacer()
                        TextField("0", value: $odometer, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                    }
                    Stepper("充电前电量：\(socBefore)%", value: $socBefore, in: 0...100)
                    Stepper("充电后电量：\(socAfter)%", value: $socAfter, in: 0...100)
                }
                Section {
                    Text("小提示：每次充电都记一笔，续航和衰减才算得准。")
                        .font(.system(size: 12)).foregroundColor(.secondary)
                }
            }
            .navigationTitle("记一笔充电")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        store.charges.append(ChargeRecord(date: Date(), odometerKm: odometer,
                                                          socBefore: socBefore, socAfter: socAfter))
                        store.save()
                        dismiss()
                    }
                }
            }
            .onAppear {
                odometer = store.currentOdometerKm
                if let last = store.lastKnownSOC { socBefore = last.soc }
            }
        }
    }
}

// MARK: - 设备页（蓝牙扫描与连接）

struct DeviceSheet: View {
    @EnvironmentObject var ble: BLEManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("状态", value: ble.statusText)
                    if let name = ble.connectedName {
                        LabeledContent("已连接", value: name)
                        Button("断开连接", role: .destructive) { ble.disconnect() }
                    }
                }
                Section {
                    Button(ble.scanning ? "扫描中…" : "扫描附近蓝牙设备") {
                        ble.startScan()
                    }
                    .disabled(ble.scanning)
                    if ble.scanning {
                        Button("停止扫描") { ble.stopScan() }
                    }
                    ForEach(ble.discovered) { dev in
                        Button {
                            ble.connect(dev)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(dev.name).foregroundColor(.primary)
                                        if dev.looksLikeBMS {
                                            Text("疑似蚂蚁保护板")
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(Theme.brand)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text("信号 \(dev.rssi) dBm · 服务 \(dev.serviceUUIDs.isEmpty ? "—" : dev.serviceUUIDs.joined(separator: ", "))")
                                        .font(.system(size: 11)).foregroundColor(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundColor(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("附近设备（点按连接）")
                } footer: {
                    Text("带 FFE0 服务的设备是蚂蚁保护板的特征。控制器设备先记下名称和服务号，发给助理确认协议后再适配。")
                        .font(.system(size: 12))
                }
            }
            .navigationTitle("蓝牙设备")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear { ble.ensureStarted() }
        }
    }
}

// MARK: - 设置页

struct SettingsView: View {
    @EnvironmentObject var store: DataStore
    @State private var showDevices = false

    var body: some View {
        NavigationStack {
            Form {
                Section("车辆") {
                    HStack {
                        Text("车辆名称")
                        Spacer()
                        TextField("名称", text: $store.settings.vehicleName)
                            .multilineTextAlignment(.trailing)
                    }
                    numberRow("当前总里程 (km)", value: $store.settings.odometerKm)
                    numberRow("标称满电续航 (km)", value: $store.settings.nominalFullRangeKm)
                    numberRow("电池容量 (kWh)", value: $store.settings.batteryCapacityKwh)
                    numberRow("电价 (元/度)", value: $store.settings.pricePerKwh)
                }
                Section("蓝牙") {
                    Button("扫描 / 连接保护板") { showDevices = true }
                }
                Section("保养项目") {
                    ForEach($store.maintenance) { $item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                Text("每 \(fmt(item.intervalKm)) km · 还剩 \(fmt(max(0, item.intervalKm - (store.currentOdometerKm - item.lastDoneOdometerKm)))) km")
                                    .font(.system(size: 12)).foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("已保养") {
                                item.lastDoneOdometerKm = store.currentOdometerKm
                                store.save()
                            }
                            .font(.system(size: 13))
                        }
                    }
                }
                Section {
                    Text("全部数据只保存在这台手机上，不上传任何服务器。电量、续航为估算值，电池衰减以多次充电记录的实测为准。")
                        .font(.system(size: 12)).foregroundColor(.secondary)
                }
            }
            .navigationTitle("设置")
            .sheet(isPresented: $showDevices) { DeviceSheet() }
            .onChange(of: store.settings) { _ in store.save() }
        }
    }

    private func numberRow(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 100)
        }
    }
}
