//
//  BookmarkCardView.swift
//  Geranium
//
//  Created by Codex on 22.05.2024.
//  MK 扁平卡片风格（圆角 24、渐变发丝边、状态胶囊）。
//

import SwiftUI

struct BookmarkCardView: View {
    var bookmark: Bookmark
    var isActive: Bool
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                MKTile(symbol: isActive ? "location.fill" : "bookmark.fill", size: 40)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(bookmark.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(MK.text)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if isActive {
                            MKStatusPill(text: "正在使用", kind: .ok)
                        }
                    }

                    if let note = bookmark.note, !note.isEmpty {
                        Text(note)
                            .font(.subheadline)
                            .foregroundColor(MK.secondary)
                            .lineLimit(2)
                    }

                    Text(bookmark.coordinateDescription)
                        .font(.footnote)
                        .foregroundColor(MK.tertiary)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .mkCard()
            .contentShape(RoundedRectangle(cornerRadius: MK.cardRadius, style: .circular))
        }
        .buttonStyle(MKPressStyle())
    }
}

/// 左滑露出「编辑 / 删除」：卡片整体左移，右侧是两块与卡片同高、圆角一致的按钮，
/// 替代系统 swipeActions 的直角色块。同一时间只展开一行（openID 由列表持有）。
struct MKSwipeRow<Content: View>: View {
    let id: UUID
    @Binding var openID: UUID?
    var enabled: Bool = true
    var onEdit: () -> Void
    var onDelete: () -> Void
    @ViewBuilder var content: () -> Content

    @State private var drag: CGFloat = 0
    @State private var horizontal: Bool?
    private let buttonWidth: CGFloat = 68
    private let spacing: CGFloat = 8
    private var revealWidth: CGFloat { buttonWidth * 2 + spacing * 2 }
    private var isOpen: Bool { openID == id }

    var body: some View {
        let base: CGFloat = isOpen ? -revealWidth : 0
        let offset = min(0, max(-revealWidth - 24, base + drag))
        let progress = min(1, -offset / revealWidth)

        // offset 不改布局，按钮放在 background 里就和卡片同高、固定在右侧。
        content()
            .offset(x: offset)
            .overlay {
                // 展开时点卡片只收起，不触发选择。
                if isOpen {
                    Color.clear.contentShape(Rectangle())
                        .offset(x: offset)
                        .onTapGesture { close() }
                }
            }
            .background(alignment: .trailing) {
                HStack(spacing: spacing) {
                    actionButton("编辑", "pencil", Color(uiColor: .systemOrange)) { close(); onEdit() }
                    actionButton("删除", "trash", Color(uiColor: .systemRed)) { close(); onDelete() }
                }
                .opacity(Double(progress))
                .scaleEffect(0.85 + 0.15 * progress, anchor: .trailing)
                .allowsHitTesting(isOpen)
            }
        .simultaneousGesture(enabled ? swipe(base: base) : nil)
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: isOpen)
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
    }

    private func swipe(base: CGFloat) -> some Gesture {
            DragGesture(minimumDistance: 12, coordinateSpace: .local)
                .onChanged { v in
                    if horizontal == nil {
                        horizontal = abs(v.translation.width) > abs(v.translation.height)
                        if horizontal == true, openID != id { withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) { openID = nil } }
                    }
                    guard horizontal == true else { return }
                    drag = v.translation.width
                }
                .onEnded { v in
                    defer { horizontal = nil }
                    guard horizontal == true else { return }
                    let projected = base + v.predictedEndTranslation.width
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                        if projected < -revealWidth / 2 { openID = id } else if openID == id { openID = nil }
                        drag = 0
                    }
                }
    }

    private func close() {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { openID = nil }
    }

    private func actionButton(_ title: String, _ symbol: String, _ color: Color, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 18, weight: .semibold))
                Text(title).font(.system(size: 12, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(width: buttonWidth)
            .frame(maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 20, style: .circular).fill(color))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .circular)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1 / UIScreen.main.scale))
        }
        .buttonStyle(MKPressStyle())
        .accessibilityLabel(Text(title))
    }
}

/// 卡片按下：略暗并缩到 98%。
struct MKPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
