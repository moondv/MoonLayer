//
//  ProfileStore.swift
//  MoonLayer
//
//  사용자 이름과 프로필 사진
//

import AppKit
import Combine

final class ProfileStore: ObservableObject {
    private static let nameKey = "ProfileStore.name"
    private static let defaultName = "User"

    @Published var name: String {
        didSet { UserDefaults.standard.set(name, forKey: Self.nameKey) }
    }
    @Published private(set) var avatar: NSImage?

    init() {
        name = UserDefaults.standard.string(forKey: Self.nameKey) ?? Self.defaultName
        avatar = NSImage(contentsOf: Self.avatarURL)
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultName : trimmed
    }

    /// 사진을 정사각형으로 잘라 256px로 줄여 저장한다.
    func setAvatar(from url: URL) {
        guard let source = NSImage(contentsOf: url), source.size.width > 0, source.size.height > 0 else {
            NSSound.beep()
            return
        }
        let side = min(source.size.width, source.size.height)
        let cropRect = NSRect(
            x: (source.size.width - side) / 2,
            y: (source.size.height - side) / 2,
            width: side,
            height: side
        )
        let target = NSSize(width: 256, height: 256)
        let output = NSImage(size: target)
        output.lockFocus()
        source.draw(in: NSRect(origin: .zero, size: target), from: cropRect, operation: .copy, fraction: 1)
        output.unlockFocus()

        guard let tiff = output.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else { return }
        do {
            try FileManager.default.createDirectory(
                at: Self.avatarURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try png.write(to: Self.avatarURL)
            avatar = NSImage(data: png)
        } catch {
            NSSound.beep()
        }
    }

    func removeAvatar() {
        try? FileManager.default.removeItem(at: Self.avatarURL)
        avatar = nil
    }

    private static var avatarURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("MoonLayer", isDirectory: true).appendingPathComponent("avatar.png")
    }
}
