//
//  MapScreen.swift
//  Geranium
//
//  Created by Codex on 22.05.2024.
//

import SwiftUI
import MapKit
#if canImport(UIKit)
import UIKit
#endif

struct MapScreen: View {
    @ObservedObject var viewModel: MapViewModel
    @EnvironmentObject private var bookmarkStore: BookmarkStore
    @FocusState private var searchFocused: Bool
    @State private var keyboardShown = false

    /// 底部留白：平时让出 Dock，键盘弹出时只留一点间距。
    private var bottomGap: CGFloat { keyboardShown ? 10 : DockMetrics.reserved }

    var body: some View {
        ZStack(alignment: .top) {
            MapCanvasView(region: $viewModel.mapRegion,
                          selectedCoordinate: viewModel.selectedLocation?.coordinate,
                          activeCoordinate: viewModel.activeLocation?.coordinate,
                          onTap: { coordinate in
                              dismissKeyboard()
                              viewModel.handleMapTap(coordinate)
                          },
                          onRegionChange: viewModel.updateMapCenter)
            .ignoresSafeArea(edges: [.top, .bottom])

            VStack(spacing: 12) {
                searchBar
                    .padding(.top, 50)

                if viewModel.isSearching {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("正在搜索…")
                            .font(.subheadline)
                            .foregroundColor(MK.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .mkCard(radius: MK.fieldRadius, material: true)
                    .padding(.horizontal)
                } else if viewModel.showSearchResults && !viewModel.searchResults.isEmpty {
                    SearchResultList(results: viewModel.searchResults, onSelect: { result in
                        dismissKeyboard()
                        viewModel.selectSearchResult(result)
                    })
                        .padding(.horizontal)
                }

                Spacer()
            }

            VStack {
                Spacer()
                MapControlPanel(viewModel: viewModel)
                    .padding(.horizontal)
                    .padding(.top)
                    .padding(.bottom, bottomGap)
            }

            FloatingAddButton(bottomGap: bottomGap, action: viewModel.openBookmarkCreator)
        }
        // 键盘弹出时面板跟着顶上去，但贴着键盘，不再留出 Dock 的位置。
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardShown = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardShown = false }
        }
        .alert(isPresented: $viewModel.showErrorAlert) {
            Alert(title: Text(""),
                  message: Text(viewModel.errorMessage ?? "发生未知错误"),
                  dismissButton: .default(Text("确定")))
        }
        .sheet(item: $viewModel.editorMode, onDismiss: {
            viewModel.completeEditorFlow()
        }) { mode in
            BookmarkEditorView(mode: mode,
                               onSave: { name, coordinate, note in
                                   bookmarkStore.addBookmark(name: name, coordinate: coordinate, note: note)
                                   viewModel.completeEditorFlow()
                               },
                               onCancel: {
                                   viewModel.completeEditorFlow()
                               })
        }
        .onChange(of: viewModel.searchText) { newValue in
            if newValue.isEmpty {
                viewModel.clearSearch()
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") {
                    dismissKeyboard()
                }
            }
        }
        .onAppear {
            viewModel.requestLocationPermission()
        }
    }

    private func dismissKeyboard() {
        searchFocused = false
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil,
                                        from: nil,
                                        for: nil)
        #endif
    }

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(MK.tertiary)
            TextField("搜索地点", text: $viewModel.searchText, onCommit: {
                dismissKeyboard()
                viewModel.performSearch()
            })
            .textInputAutocapitalization(.never)
            .disableAutocorrection(true)
            .focused($searchFocused)
            .submitLabel(.search)

            if !viewModel.searchText.isEmpty {
                Button(action: viewModel.clearSearch) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(MK.tertiary)
                }
            }
        }
        .foregroundColor(MK.text)
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .mkCard(radius: MK.fieldRadius, material: true)
        .padding(.horizontal)
    }
}

private struct MapControlPanel: View {
    @ObservedObject var viewModel: MapViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                MKTile(symbol: viewModel.isSpoofingActive ? "location.fill" : "mappin.and.ellipse", size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.selectedLocation?.label ?? "当前预览")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(MK.text)
                        .lineLimit(1)
                    Text(viewModel.selectedLocation?.coordinateDescription ?? "点击地图即可放置定位点")
                        .font(.footnote)
                        .foregroundColor(MK.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                MKStatusPill(text: viewModel.isSpoofingActive ? "模拟中" : "未模拟",
                             kind: viewModel.isSpoofingActive ? .ok : .neutral)
            }

            Button(action: viewModel.toggleSpoofing) {
                Text(viewModel.primaryButtonTitle)
            }
            .buttonStyle(MKCapsuleButtonStyle(tint: viewModel.isSpoofingActive ? MK.danger : MK.accent,
                                              filled: !viewModel.isSpoofingActive))
            .disabled(viewModel.primaryButtonDisabled)
        }
        .padding(16)
        .mkCard(material: true)
    }
}

private struct FloatingAddButton: View {
    var bottomGap: CGFloat
    var action: () -> Void

    var body: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button(action: action) {
                    Image(systemName: "plus")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(MK.accent)
                        .frame(width: 54, height: 54)
                        .mkCard(radius: 27, material: true)
                }
                .padding(.trailing, 24)
                .padding(.bottom, 120 + bottomGap)
            }
        }
    }
}

private struct SearchResultList: View {
    var results: [SearchResult]
    var onSelect: (SearchResult) -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(results) { result in
                    Button(action: { onSelect(result) }) {
                        HStack(spacing: 12) {
                            MKTile(symbol: "mappin", size: 30)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(result.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(MK.text)
                                if !result.subtitle.isEmpty {
                                    Text(result.subtitle)
                                        .font(.footnote)
                                        .foregroundColor(MK.secondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxHeight: 260)
        .mkCard(radius: MK.fieldRadius, material: true)
    }
}
