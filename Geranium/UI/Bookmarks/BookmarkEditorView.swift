//
//  BookmarkEditorView.swift
//  Geranium
//
//  Created by Codex on 22.05.2024.
//

import SwiftUI
import CoreLocation

struct BookmarkEditorView: View {
    var mode: BookmarkEditorMode
    var onSave: (String, CLLocationCoordinate2D, String?) -> Void
    var onCancel: () -> Void

    @State private var name: String
    @State private var note: String
    @State private var latitude: String
    @State private var longitude: String
    @State private var showValidationError = false

    init(mode: BookmarkEditorMode, onSave: @escaping (String, CLLocationCoordinate2D, String?) -> Void, onCancel: @escaping () -> Void) {
        self.mode = mode
        self.onSave = onSave
        self.onCancel = onCancel

        if let bookmark = mode.existingBookmark {
            _name = State(initialValue: bookmark.name)
            _note = State(initialValue: bookmark.note ?? "")
            _latitude = State(initialValue: String(bookmark.coordinate.latitude))
            _longitude = State(initialValue: String(bookmark.coordinate.longitude))
        } else if let seed = mode.seedLocation {
            _name = State(initialValue: "")
            _note = State(initialValue: seed.note ?? "")
            _latitude = State(initialValue: String(seed.latitude))
            _longitude = State(initialValue: String(seed.longitude))
        } else {
            _name = State(initialValue: "")
            _note = State(initialValue: "")
            _latitude = State(initialValue: "")
            _longitude = State(initialValue: "")
        }
    }

    var body: some View {
        Group {
            if #available(iOS 16.0, *) {
                NavigationStack { editor }
            } else {
                NavigationView { editor }
            }
        }
    }

    private var editor: some View {
        ScrollView {
            VStack(spacing: 22) {
                MKGroup(header: "基本信息") {
                    field("名称", text: $name, symbol: "textformat")
                    field("备注（可选）", text: $note, symbol: "note.text", divider: false)
                }

                MKGroup(header: "坐标") {
                    field("纬度", text: $latitude, symbol: "arrow.up.and.down", numeric: true)
                    field("经度", text: $longitude, symbol: "arrow.left.and.right", numeric: true, divider: false)
                }

                Button("保存", action: validateAndSave)
                    .buttonStyle(MKCapsuleButtonStyle(tint: MK.accent, filled: true))
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .mkPageBackground()
        .navigationTitle(mode.existingBookmark == nil ? "新增收藏" : "编辑收藏")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消", action: onCancel)
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("保存", action: validateAndSave)
                    .font(.system(size: 17, weight: .semibold))
            }
        }
        .alert(isPresented: $showValidationError) {
            Alert(title: Text("坐标无效"),
                  message: Text("请填写完整的经纬度。"),
                  dismissButton: .default(Text("确定")))
        }
    }

    private func field(_ title: String, text: Binding<String>, symbol: String,
                       numeric: Bool = false, divider: Bool = true) -> some View {
        MKRow(divider: divider) {
            MKTile(symbol: symbol)
            TextField(title, text: text)
                .font(.system(size: 16))
                .foregroundColor(MK.text)
                .keyboardType(numeric ? .numbersAndPunctuation : .default)
                .disableAutocorrection(numeric)
        }
    }

    private func validateAndSave() {
        guard
            let latitude = Double(latitude),
            let longitude = Double(longitude)
        else {
            showValidationError = true
            return
        }
        let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        onSave(name.isEmpty ? "未命名收藏" : name,
               coordinate,
               note.isEmpty ? nil : note)
    }
}
