//
//  SettingsScreen.swift
//  Geranium
//
//  Created by Codex on 22.05.2024.
//  MK 扁平分组卡片风格。
//

import SwiftUI

struct SettingsScreen: View {
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack {
                    settingsList
                        .navigationTitle("设置")
                }
            } else {
                NavigationView {
                    settingsList
                        .navigationTitle("设置")
                }
            }
        }
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
    }

    private var settingsList: some View {
        ScrollView {
            VStack(spacing: 22) {
                MKGroup(header: "模拟行为") {
                    MKRow {
                        MKTile(symbol: "bookmark.fill")
                        Toggle(isOn: binding(\.autoStartFromBookmarks)) {
                            Text("点击收藏自动开始模拟")
                                .font(.system(size: 16))
                                .foregroundColor(MK.text)
                        }
                        .tint(MK.accent)
                    }

                    MKRow(divider: false) {
                        MKTile(symbol: "plus.magnifyingglass")
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("默认地图缩放")
                                    .font(.system(size: 16))
                                    .foregroundColor(MK.text)
                                Spacer()
                                Text(String(format: "%.0f 米", viewModel.settings.defaultZoomLevel))
                                    .font(.footnote)
                                    .foregroundColor(MK.secondary)
                            }
                            Slider(value: binding(\.defaultZoomLevel), in: 200...2000, step: 50)
                                .tint(MK.accent)
                        }
                    }
                }

                MKGroup(header: "关于") {
                    MKRow {
                        MKTile(symbol: "info.circle.fill")
                        Text("版本")
                            .font(.system(size: 16))
                            .foregroundColor(MK.text)
                        Spacer()
                        Text(version)
                            .font(.subheadline)
                            .foregroundColor(MK.secondary)
                    }

                    Link(destination: URL(string: "https://github.com/Wtrwx/Geranium")!) {
                        MKRow(divider: false) {
                            MKTile(symbol: "link")
                            Text("GitHub 项目主页")
                                .font(.system(size: 16))
                                .foregroundColor(MK.text)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(MK.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(MKPressStyle())
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .mkPageBackground()
    }

    private func binding<Value>(_ keyPath: ReferenceWritableKeyPath<LocSimSettings, Value>) -> Binding<Value> {
        Binding(
            get: { viewModel.settings[keyPath: keyPath] },
            set: { viewModel.settings[keyPath: keyPath] = $0 }
        )
    }
}
