//
//  SidebarView.swift
//  MoonLayer
//

import SwiftUI

struct SidebarView: View {
    @Binding var selection: AppTab
    @EnvironmentObject private var profile: ProfileStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                MoonLayerLogo(size: 34)
                Text("MoonLayer")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
            }
            .padding(.horizontal, 18)
            .padding(.top, 34)
            .padding(.bottom, 20)

            VStack(spacing: 3) {
                ForEach(AppTab.sidebarTabs) { tab in
                    SidebarRow(tab: tab, isSelected: selection == tab) {
                        selection = tab
                    }
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            userButton
                .padding(.horizontal, 10)
                .padding(.bottom, 14)
        }
        .ignoresSafeArea(.container, edges: .top)
        .frame(width: 240)
        .frame(maxHeight: .infinity)
        .background(Theme.sidebar, ignoresSafeAreaEdges: .all)
    }

    private var userButton: some View {
        UserButton(isSelected: selection == .settings, avatar: profile.avatar, name: profile.displayName) {
            selection = .settings
        }
    }
}

private struct UserButton: View {
    let isSelected: Bool
    let avatar: NSImage?
    let name: String
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                AvatarView(image: avatar, size: 28)
                Text(name)
                    .font(.system(size: 13.5, weight: .medium))
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(fill)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }

    /// 눌린(선택된) 상태는 컬러 없이 순수한 회색
    private var fill: Color {
        if isSelected { return Color.gray.opacity(0.28) }
        return isHovering ? Color.gray.opacity(0.14) : .clear
    }
}

private struct SidebarRow: View {
    let tab: AppTab
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                SymbolIcon(name: tab.symbol, size: 22)
                Text(tab.title)
                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(rowFill)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }

    private var rowFill: Color {
        if isSelected { return Color.gray.opacity(0.28) }
        return isHovering ? Color.gray.opacity(0.14) : .clear
    }
}
