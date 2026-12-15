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
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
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
