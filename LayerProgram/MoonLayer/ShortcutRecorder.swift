//
//  ShortcutRecorder.swift
//  MoonLayer
//
//  버튼을 누르고 원하는 키 조합을 입력해 단축키를 등록하는 컨트롤.
//  ⌘ 조합은 keyDown이 아니라 performKeyEquivalent로 전달되므로 두 경로를 모두 받는다.
//

import SwiftUI
import AppKit
import Carbon.HIToolbox

struct ShortcutRecorderButton: View {
    var shortcut: ShortcutKey?
    var onChange: (ShortcutKey?) -> Void

    @State private var isRecording = false

    var body: some View {
        HStack(spacing: 6) {
            Button {
                isRecording.toggle()
            } label: {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isRecording ? Color.white : Color.primary)
                    .lineLimit(1)
                    .frame(minWidth: 104)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isRecording ? Color.orange : Color.primary.opacity(0.08))
                    )
            }
            .buttonStyle(.plain)
            .background {
                if isRecording {
                    KeyCaptureView(
                        onCapture: { captured in
                            isRecording = false
                            onChange(captured)
                        },
                        onCancel: {
                            isRecording = false
                        }
                    )
                    .frame(width: 0, height: 0)
                }
            }

            Button {
                isRecording = false
                onChange(nil)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .opacity(shortcut == nil ? 0 : 1)
            .disabled(shortcut == nil)
            .help("단축키 해제")
        }
    }

    private var title: String {
        if isRecording { return "키를 누르세요…" }
        return shortcut?.display ?? "등록"
    }
}

private struct KeyCaptureView: NSViewRepresentable {
    var onCapture: (ShortcutKey) -> Void
    var onCancel: () -> Void

    func makeNSView(context: Context) -> CaptureNSView {
        let view = CaptureNSView()
        view.onCapture = onCapture
        view.onCancel = onCancel
        return view
    }

    func updateNSView(_ nsView: CaptureNSView, context: Context) {
        nsView.onCapture = onCapture
        nsView.onCancel = onCancel
    }
}

private final class CaptureNSView: NSView {
    var onCapture: ((ShortcutKey) -> Void)?
    var onCancel: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
        }
    }

    override func keyDown(with event: NSEvent) {
        handle(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        handle(event)
        return true
    }

    override func resignFirstResponder() -> Bool {
        DispatchQueue.main.async { [weak self] in
            self?.onCancel?()
        }
        return true
    }

    private func handle(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if event.keyCode == UInt16(kVK_Escape), modifiers.isEmpty {
            onCancel?()
            return
        }
        onCapture?(ShortcutKey.from(event: event))
    }
}
