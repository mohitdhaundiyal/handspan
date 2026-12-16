import HandspanCore
import SwiftUI
import UniformTypeIdentifiers

@main
struct HandspanApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuPanel()
                .environmentObject(model)
        } label: {
            Image(systemName: model.onlineDevices.isEmpty ? "hand.raised" : "hand.raised.fill")
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuPanel: View {
    // View state lives in AppModel rather than @State: @State is a macro in current SDKs,
    // and its plugin ships only with Xcode, not the Command Line Tools.
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let error = model.startupError {
                Text(error).font(.callout).foregroundStyle(.red)
            }
            if let qr = model.pairingQR {
                PairingView(qr: qr)
            } else if let paired = model.lastPairing {
                Label("Paired with \(paired.name) · code \(paired.code)", systemImage: "checkmark.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.green)
            }
            devices
            if !model.snapshot.transfers.isEmpty { transfers }
            if !model.recent.isEmpty { recent }
            if !model.history.entries.isEmpty { ClipboardHistoryView() }
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 340)
        .background(model.dropTargeted ? Color.accentColor.opacity(0.08) : Color.clear)
        .onDrop(of: [.fileURL], isTargeted: $model.dropTargeted) { providers in
            guard let target = model.onlineDevices.first?.id else { return false }
            for provider in providers {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in model.send(files: [url], to: target) }
                }
            }
            return true
        }
    }

    private var header: some View {
        HStack {
            Text("Handspan").font(.headline)
            Spacer()
            Toggle("Clipboard sync", isOn: Binding(
                get: { model.snapshot.clipboardSyncEnabled },
                set: { model.setClipboardSync($0) }
            ))
            .toggleStyle(.switch)
            .controlSize(.small)
        }
    }

    @ViewBuilder private var devices: some View {
        if model.snapshot.devices.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("No devices yet").font(.subheadline)
                Text("Install Handspan on your Android phone, then scan the pairing code. Both devices need to be on the same Wi-Fi.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } else {
            ForEach(model.snapshot.devices) { status in
                DeviceRow(status: status)
            }
        }
    }

    private var transfers: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Transfers").font(.caption).foregroundStyle(.secondary)
            ForEach(model.snapshot.transfers.prefix(4)) { t in
                TransferRow(transfer: t)
            }
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Recent").font(.caption).foregroundStyle(.secondary)
            ForEach(model.recent) { item in
                RecentRow(item: item)
            }
        }
    }

    private var footer: some View {
        HStack {
            Button(model.pairingQR == nil ? "Pair new device…" : "Cancel pairing") {
                model.pairingQR == nil ? model.startPairing() : model.cancelPairing()
            }
            Spacer()
            Menu {
                Toggle("Launch at login", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                Button("Open Downloads/Handspan") {
                    try? FileManager.default.createDirectory(at: AppModel.downloadsDir, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(AppModel.downloadsDir)
                }
                Divider()
                Button("Quit Handspan") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }
}

struct PairingView: View {
    @EnvironmentObject var model: AppModel
    let qr: NSImage

    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: qr)
                .interpolation(.none)
                .resizable()
                .frame(width: 200, height: 200)
                .accessibilityLabel("Pairing QR code")
            Text("Scan with Handspan on your phone")
                .font(.callout)
            if let expires = model.snapshot.pairing?.expiresAt {
                Text("Expires \(expires, style: .relative)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
}

struct DeviceRow: View {
    @EnvironmentObject var model: AppModel
    let status: HostService.DeviceStatus

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(status.online ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
                .accessibilityLabel(status.online ? "Online" : "Offline")
            VStack(alignment: .leading, spacing: 1) {
                Text(status.device.name)
                Text(status.online ? "Connected" : "Not connected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                model.chooseFilesAndSend(to: status.id)
            } label: {
                Image(systemName: "paperplane")
            }
            .help("Send files…")
            .disabled(!status.online)
            Menu {
                Button("Send clipboard") { model.sendClipboard(to: status.id) }
                    .disabled(!status.online)
                Toggle("Accept files automatically", isOn: Binding(
                    get: { status.device.autoAccept },
                    set: { model.setAutoAccept($0, for: status.id) }
                ))
                Divider()
                Button("Unpair", role: .destructive) { model.unpair(status.id) }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }
}

struct TransferRow: View {
    @EnvironmentObject var model: AppModel
    let transfer: TransferProgress

    var body: some View {
        HStack {
            Image(systemName: transfer.direction == .incoming ? "arrow.down.circle" : "arrow.up.circle")
            VStack(alignment: .leading, spacing: 2) {
                Text(transfer.title).lineLimit(1).truncationMode(.middle)
                switch transfer.status {
                case .waiting:
                    Text("Waiting for the device…").font(.caption).foregroundStyle(.secondary)
                case .active:
                    ProgressView(value: Double(transfer.bytesDone), total: Double(max(transfer.bytesTotal, 1)))
                        .controlSize(.small)
                case .done:
                    Text("Done").font(.caption).foregroundStyle(.secondary)
                case let .failed(reason):
                    Text(reason).font(.caption).foregroundStyle(.red)
                }
            }
            Spacer()
            if transfer.status == .active || transfer.status == .waiting {
                Button { model.cancelTransfer(transfer.id) } label: { Image(systemName: "xmark.circle") }
                    .buttonStyle(.borderless)
                    .help("Cancel")
            }
        }
    }
}

struct RecentRow: View {
    @EnvironmentObject var model: AppModel
    let item: RecentItem

    var body: some View {
        HStack {
            switch item.kind {
            case let .link(url):
                Image(systemName: "link")
                Text(url.absoluteString).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button("Open") { NSWorkspace.shared.open(url) }.buttonStyle(.borderless)
            case let .text(text):
                Image(systemName: "text.alignleft")
                Text(text).lineLimit(1)
                Spacer()
                Button("Copy") { model.copy(text) }.buttonStyle(.borderless)
            case let .file(url):
                Image(systemName: "doc")
                Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Spacer()
                Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([url]) }.buttonStyle(.borderless)
            }
        }
        .font(.callout)
        .help("From \(item.from)")
    }
}

/// Recent clipboard texts from this Mac and the paired devices. Collapsed it shows
/// the newest few; expanded it adds search and scrolls through the rest.
struct ClipboardHistoryView: View {
    @EnvironmentObject var model: AppModel
    private static let collapsedCount = 3
    private static let rowHeight: CGFloat = 24

    var body: some View {
        let all = model.history.visible(matching: model.historyExpanded ? model.historyQuery : "")
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button {
                    model.historyExpanded.toggle()
                    if !model.historyExpanded { model.historyQuery = "" }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: model.historyExpanded ? "chevron.down" : "chevron.right")
                            .font(.caption2)
                        Text("Clipboard history")
                        Text("\(model.history.entries.count)").foregroundStyle(.tertiary)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                if model.historyExpanded {
                    Button("Clear") { model.clearHistory() }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .help("Remove every item except pinned ones")
                }
            }
            if model.historyExpanded {
                TextField("Search", text: $model.historyQuery)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                if all.isEmpty {
                    Text("No matches").font(.caption).foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(all) { HistoryRow(entry: $0) }
                        }
                    }
                    .frame(height: min(CGFloat(all.count) * Self.rowHeight, 264))
                }
            } else {
                ForEach(all.prefix(Self.collapsedCount)) { HistoryRow(entry: $0) }
            }
        }
    }
}

struct HistoryRow: View {
    @EnvironmentObject var model: AppModel
    let entry: ClipboardHistory.Entry

    var body: some View {
        HStack(spacing: 6) {
            Button { model.recopy(entry) } label: {
                HStack(spacing: 6) {
                    Image(systemName: entry.source == nil ? "laptopcomputer" : "iphone")
                        .foregroundStyle(.secondary)
                        .frame(width: 16)
                    Text(entry.text.replacingOccurrences(of: "\n", with: " "))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 4)
                    Text(entry.date, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Click to copy · " + (entry.source.map { "From \($0)" } ?? "Copied on this Mac"))
            Button { model.togglePin(entry) } label: {
                Image(systemName: entry.pinned ? "pin.fill" : "pin")
                    .foregroundStyle(entry.pinned ? Color.accentColor : .secondary)
            }
            .buttonStyle(.borderless)
            .help(entry.pinned ? "Unpin" : "Pin")
        }
        .font(.callout)
        .frame(height: 24)
        .contextMenu {
            Button("Copy") { model.recopy(entry) }
            Button(entry.pinned ? "Unpin" : "Pin") { model.togglePin(entry) }
            Divider()
            Button("Delete") { model.removeFromHistory(entry) }
        }
    }
}
