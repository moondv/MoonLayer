//
//  DevicesView.swift
//  MoonLayer
//
//  연결된 기기 정보 확인과 기기 이름 변경
//

import SwiftUI
import CoreBluetooth

struct DevicesView: View {
    @EnvironmentObject private var ble: BLEManager

    var body: some View {
        Page("기기 관리", subtitle: "연결된 키패드의 정보를 확인하고 이름을 바꿀 수 있어요") {
            VStack(spacing: 20) {
                heroCard
                infoCard
                knownDevicesCard
            }
        }
    }

    // MARK: 현재 기기

    private var heroCard: some View {
        HStack(spacing: 20) {
            MoonLayerLogo(size: 80)

            VStack(alignment: .leading, spacing: 8) {
                if let device = ble.connectedDevice {
                    DeviceNameEditor(device: device, large: true)
                    Text("원래 이름 · \(device.originalName)")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                } else {
                    Text("연결된 기기 없음")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(idleDescription)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    StatusPill()
                    SignalBars(rssi: ble.rssi)
                }
            }

            Spacer()

            VStack(spacing: 8) {
                Button(ble.connectionState == .connected ? "다시 연결" : "연결하기") {
                    ble.reconnect()
                }
                .buttonStyle(PillButtonStyle(prominent: true))

                if ble.connectionState != .disconnected {
                    Button("연결 해제") {
                        ble.disconnect()
                    }
                    .buttonStyle(PillButtonStyle(destructive: true))
                }
            }
        }
        .card(padding: 22, radius: 24)
    }

    private var idleDescription: String {
        switch ble.connectionState {
        case .scanning: return "\(BLEManager.deviceName)을(를) 찾는 중이에요…"
        case .disconnected: return "‘연결하기’를 눌러 다시 찾아보세요"
        case .connected: return ""
        }
    }

    // MARK: 상세 정보

    private var infoCard: some View {
        VStack(spacing: 0) {
            infoRow("기기 이름 (광고 이름)", BLEManager.deviceName)
            Divider()
            infoRow("연결 상태", ble.connectionState.rawValue)
            Divider()
            HStack {
                Text("신호 세기")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(ble.rssi.map { "\($0) dBm" } ?? "–")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
            }
            .font(.system(size: 13))
            .padding(.vertical, 11)
            Divider()
            HStack {
                Text("연결 시간")
                    .foregroundStyle(.secondary)
                Spacer()
                if let since = ble.connectedSince {
                    Text(since, style: .timer)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                } else {
                    Text("–")
                }
            }
            .font(.system(size: 13))
            .padding(.vertical, 11)
            Divider()
            infoRow("기기 ID", ble.connectedDeviceID?.uuidString ?? "–", monospaced: true)
            Divider()
            infoRow("서비스 UUID", BLEManager.serviceUUID.uuidString, monospaced: true)
            Divider()
            infoRow("알림 특성 UUID", BLEManager.notifyCharacteristicUUID.uuidString, monospaced: true)
            Divider()
            infoRow("키 구성", "4 × 4 · 16개")
            Divider()
            infoRow("받은 입력 수", "\(ble.totalPresses)회")
            Divider()
            infoRow("마지막 끊김", ble.lastDisconnect ?? "없음")
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("끊기면 자동으로 다시 연결")
                        .font(.system(size: 13))
                    Text("끄면 직접 ‘연결하기’를 눌러야 해요")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("", isOn: $ble.autoReconnect)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .padding(.vertical, 10)
        }
        .card(padding: 18)
    }

    private func infoRow(_ title: String, _ value: String, monospaced: Bool = false) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: monospaced ? 11.5 : 13, weight: .medium, design: monospaced ? .monospaced : .default))
                .textSelection(.enabled)
                .lineLimit(1)
        }
        .font(.system(size: 13))
        .padding(.vertical, 11)
    }

    // MARK: 기억된 기기

    private var knownDevicesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("기억된 기기 \(ble.knownDevices.count)")
                .font(.system(size: 14, weight: .semibold))

            if ble.knownDevices.isEmpty {
                Text("아직 연결해 본 기기가 없어요")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(ble.knownDevices) { device in
                        knownRow(device)
                        if device.id != ble.knownDevices.last?.id {
                            Divider()
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
    }

    private func knownRow(_ device: DeviceRecord) -> some View {
        let isConnected = device.id == ble.connectedDeviceID

        return HStack(spacing: 12) {
            SymbolIcon(name: "keyboard", size: 26)
            VStack(alignment: .leading, spacing: 2) {
                DeviceNameEditor(device: device, large: false)
                HStack(spacing: 4) {
                    Text("마지막 연결")
                    Text(device.lastSeen, style: .relative)
                    Text("전")
                }
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }
            Spacer()
            if isConnected {
                Text("연결됨")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.primary.opacity(0.75))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.07), in: Capsule())
            } else {
                Button("삭제") {
                    ble.forget(device.id)
                }
                .buttonStyle(PillButtonStyle(destructive: true))
            }
        }
        .padding(.vertical, 8)
    }
}

/// 이름 옆 연필 버튼으로 그 자리에서 기기 이름을 바꾼다.
struct DeviceNameEditor: View {
    @EnvironmentObject private var ble: BLEManager
    let device: DeviceRecord
    var large = false

    @State private var editing = false
    @State private var draft = ""

    var body: some View {
        if editing {
            HStack(spacing: 8) {
                TextField("기기 이름", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 220)
                    .onSubmit(commit)
                Button("저장", action: commit)
                    .buttonStyle(PillButtonStyle(prominent: true))
                Button("취소") { editing = false }
                    .buttonStyle(PillButtonStyle())
            }
        } else {
            HStack(spacing: 8) {
                Text(device.displayName)
                    .font(large ? .system(size: 22, weight: .bold, design: .rounded) : .system(size: 14, weight: .semibold))
                Button {
                    draft = device.displayName
                    editing = true
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: large ? 13 : 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("이름 변경")
            }
        }
    }

    private func commit() {
        ble.rename(device.id, to: draft)
        editing = false
    }
}

/// 신호 세기를 막대 네 개로 보여준다.
struct SignalBars: View {
    let rssi: Int?

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<4, id: \.self) { index in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(index < level ? Color.primary.opacity(0.75) : Color.primary.opacity(0.15))
                    .frame(width: 4, height: CGFloat(6 + index * 4))
            }
        }
        .help(rssi.map { "신호 세기 \($0) dBm" } ?? "신호 없음")
    }

    private var level: Int {
        guard let rssi else { return 0 }
        if rssi > -55 { return 4 }
        if rssi > -67 { return 3 }
        if rssi > -80 { return 2 }
        return 1
    }
}
