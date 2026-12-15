//
//  BookmarksScreen.swift
//  Geranium
//
//  Created by Codex on 22.05.2024.
//

import SwiftUI

struct BookmarksScreen: View {
    @ObservedObject var viewModel: BookmarksViewModel
    @EnvironmentObject private var bookmarkStore: BookmarkStore
    @State private var openSwipeID: UUID?
    @State private var editMode: EditMode = .inactive

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack {
                    bookmarksList
                }
            } else {
                NavigationView {
                    bookmarksList
                }
            }
        }
        .sheet(item: $viewModel.editorMode) { mode in
            BookmarkEditorView(mode: mode, onSave: { name, coordinate, note in
                viewModel.saveBookmark(name: name, coordinate: coordinate, note: note)
            }, onCancel: {
                viewModel.dismissEditor()
            })
        }
        .confirmationDialog(
            "检测到旧版 LocSim 收藏，是否导入？",
            isPresented: $viewModel.showImportPrompt,
            titleVisibility: .visible
        ) {
            Button("导入", action: viewModel.performLegacyImport)
            Button("取消", role: .cancel) {}
        }
        .alert(isPresented: $viewModel.showImportResult) {
            Alert(title: Text("导入结果"),
                  message: Text(viewModel.importResultMessage ?? ""),
                  dismissButton: .default(Text("确定")))
        }
        .onAppear {
            viewModel.evaluateLegacyState()
        }
    }

    private var bookmarksList: some View {
        List {
            if bookmarkStore.bookmarks.isEmpty {
                VStack(spacing: 12) {
                    MKTile(symbol: "bookmark.slash", color: MK.secondary, size: 56)
                    Text("暂无收藏")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(MK.text)
                    Text("在地图上放置定位点或使用右上角的 + 号即可保存常用位置。")
                        .font(.footnote)
                        .foregroundColor(MK.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 28)
                .padding(.horizontal, 20)
                .frame(maxWidth: .infinity)
                .mkCard()
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            } else {
                MKSectionHeader(title: "收藏的地点")
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 2, trailing: 16))
                    .moveDisabled(true)
                    .deleteDisabled(true)

                    ForEach(bookmarkStore.bookmarks) { bookmark in
                        MKSwipeRow(id: bookmark.id, openID: $openSwipeID, enabled: editMode != .active,
                                   onEdit: { viewModel.edit(bookmark) },
                                   onDelete: { viewModel.delete(bookmark) }) {
                            BookmarkCardView(bookmark: bookmark,
                                             isActive: bookmark.id == bookmarkStore.lastUsedBookmarkID,
                                             action: {
                                viewModel.select(bookmark)
                            })
                        }
                        // 系统左滑删除会和自定义左滑冲突，只在编辑模式下允许系统删除。
                        .deleteDisabled(editMode != .active)
                    }
                    .onMove(perform: viewModel.moveBookmarks)
                    .onDelete(perform: viewModel.deleteBookmarks)
            }
        }
        .listStyle(.plain)
        .environment(\.editMode, $editMode)
        .onChange(of: editMode) { mode in if mode == .active { openSwipeID = nil } }
        .mkHideListBackground()
        .mkPageBackground()
        .navigationTitle("收藏")
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if !bookmarkStore.bookmarks.isEmpty {
                    EditButton()
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                Button(action: viewModel.addBookmark) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 20, weight: .semibold))
                }
                .accessibilityLabel(Text("新增收藏"))
            }
        }
    }
}
