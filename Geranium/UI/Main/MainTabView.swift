//
//  MainTabView.swift
//  Geranium
//
//  底栏：扁平毛玻璃浮动 Dock（移植自 MntKit 3.2.1 的 LiquidDock，无折射）。
//  系统 TabBar 保留用于页面容器与选中状态，但隐藏，由 LiquidDock 绘制标签。
//

import SwiftUI
import UIKit

enum GeraniumTab: Int, CaseIterable {
    case map, bookmarks, settings

    var title: String {
        switch self {
        case .map: return "地图"
        case .bookmarks: return "收藏"
        case .settings: return "设置"
        }
    }

    var symbol: String {
        switch self {
        case .map: return "map.fill"
        case .bookmarks: return "bookmark.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Dock 占用的底部空间，页面用它留出底部安全区。
enum DockMetrics {
    static var reserved: CGFloat { LiquidDock.height + LiquidDock.bottomGap + 8 }
}

struct MainTabView: View {
    @ObservedObject var mapViewModel: MapViewModel
    @ObservedObject var bookmarksViewModel: BookmarksViewModel
    @ObservedObject var settingsViewModel: SettingsViewModel
    @State private var selection: GeraniumTab = .map

    init(mapViewModel: MapViewModel, bookmarksViewModel: BookmarksViewModel, settingsViewModel: SettingsViewModel) {
        self.mapViewModel = mapViewModel
        self.bookmarksViewModel = bookmarksViewModel
        self.settingsViewModel = settingsViewModel
        // 系统底栏只做容器，不显示。
        UITabBar.appearance().isHidden = true
        MK.installAppearance()
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selection) {
                MapScreen(viewModel: mapViewModel)
                    .tag(GeraniumTab.map)
                    .hideSystemTabBar()

                BookmarksScreen(viewModel: bookmarksViewModel)
                    .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: DockMetrics.reserved) }
                    .tag(GeraniumTab.bookmarks)
                    .hideSystemTabBar()

                SettingsScreen(viewModel: settingsViewModel)
                    .safeAreaInset(edge: .bottom, spacing: 0) { Color.clear.frame(height: DockMetrics.reserved) }
                    .tag(GeraniumTab.settings)
                    .hideSystemTabBar()
            }

            LiquidDockBar(selection: $selection)
                .frame(maxWidth: 420)
                .frame(height: LiquidDock.height)
                .padding(.horizontal, 24)
                .padding(.bottom, LiquidDock.bottomGap)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

private extension View {
    @ViewBuilder
    func hideSystemTabBar() -> some View {
        if #available(iOS 16.0, *) {
            self.toolbar(.hidden, for: .tabBar)
        } else {
            self
        }
    }
}

/// SwiftUI 包装：LiquidDock 选中变化 <-> TabView selection。
struct LiquidDockBar: UIViewRepresentable {
    @Binding var selection: GeraniumTab

    func makeUIView(context: Context) -> LiquidDock {
        let dock = LiquidDock(GeraniumTab.allCases.map { ($0.title, $0.symbol) })
        dock.translatesAutoresizingMaskIntoConstraints = true
        dock.select(selection.rawValue, animated: false)
        dock.onSelect = { index in
            if let tab = GeraniumTab(rawValue: index) { context.coordinator.parent.selection = tab }
        }
        return dock
    }

    func updateUIView(_ dock: LiquidDock, context: Context) {
        context.coordinator.parent = self
        if dock.selected != selection.rawValue { dock.select(selection.rawValue, animated: true) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator {
        var parent: LiquidDockBar
        init(parent: LiquidDockBar) { self.parent = parent }
    }
}

// MARK: - 液态风格所需的颜色与触感（与 MntKit 同值）

enum Glass {
    static func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
    static func dyn(_ light: UIColor, _ dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
    static let separator = dyn(rgb(0xDDE1EC), UIColor(white: 1, alpha: 0.08))
    static let stroke = dyn(rgb(0xC9CEDD), UIColor(white: 1, alpha: 0.12))
    static func wash(_ dark: CGFloat, light: CGFloat) -> UIColor {
        dyn(rgb(0x2C49AE, light), UIColor(white: 1, alpha: dark))
    }
    static let text = dyn(rgb(0x141A33), rgb(0xEEF1FF))
}

enum LiquidTheme {
    /// 选中图标用应用自己的强调色，和地图页按钮一致。
    static let accent = UIColor(named: "AccentColor") ?? .systemPink
}

enum Haptics {
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
}

// MARK: - 扁平 Dock（MntKit 3.2.1）

/// Hairline edge that fades from top to bottom (MntKit 3.2.1 EdgeLayer).
final class EdgeLayer: CAGradientLayer {
    private let shape = CAShapeLayer()
    private static let top = Glass.wash(0.10, light: 0.14)
    private static let bottom = Glass.wash(0.04, light: 0.07)

    override init() {
        super.init()
        startPoint = CGPoint(x: 0.5, y: 0)
        endPoint = CGPoint(x: 0.5, y: 1)
        shape.fillColor = nil
        shape.strokeColor = UIColor.black.cgColor
        shape.lineWidth = 1
        mask = shape
    }

    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func fit(_ bounds: CGRect, radius: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        colors = [Self.top.cgColor, Self.bottom.cgColor]
        frame = bounds
        shape.frame = bounds
        let r = max(0, radius - 0.5)
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let rr = min(r, rect.width / 2, rect.height / 2)
        shape.path = rect.isEmpty ? nil : CGPath(roundedRect: rect, cornerWidth: rr, cornerHeight: rr, transform: nil)
        superlayer?.cornerCurve = .circular
        CATransaction.commit()
    }
}

/// Floating capsule tab bar. The capsule motion follows MetalTabbar by SHTM (MIT,
/// https://github.com/Tangerine-29/MetalTabbar): press the selected tab and drag the lifted capsule
/// across, or hold any tab briefly; on release it snaps to the nearest tab with a spring. A plain tap
/// moves the capsule with a short stretch. The Metal refraction is not ported (blur only, iOS 15 cost).
final class LiquidDock: UIView {
    static let height: CGFloat = 64
    static let bottomGap: CGFloat = 6
    var onSelect: ((Int) -> Void)?
    private(set) var selected = 0
    private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    private let pill = UIView()
    private var items: [DockItem] = []
    private let inset: CGFloat = 4
    /// The capsule is a little wider than one slot, so it overlaps its neighbours (MetalTabbar: 8.25).
    private let overlap: CGFloat = 8

    private var touch: UITouch?
    private var touchStartX: CGFloat = 0
    private var slotStartX: CGFloat = 0
    private var tracking = false
    private var lifted = false
    private var highlighted: Int?
    private var moved = false
    private var pendingSelect: Int?
    private var lastLensSize: CGSize = .zero

    private final class DockItem: UIView {
        let icon = UIImageView()
        let title = UILabel()
        var activate: (() -> Void)?
        init(_ text: String, _ symbol: String) {
            super.init(frame: .zero)
            icon.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold))
            icon.contentMode = .center
            title.text = text
            title.font = .systemFont(ofSize: 10.5, weight: .semibold)
            title.textAlignment = .center
            let stack = UIStackView(arrangedSubviews: [icon, title])
            stack.axis = .vertical
            stack.spacing = 2
            stack.alignment = .center
            stack.isUserInteractionEnabled = false
            addSubview(stack)
            stack.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([stack.centerXAnchor.constraint(equalTo: centerXAnchor),
                                         stack.centerYAnchor.constraint(equalTo: centerYAnchor)])
            isAccessibilityElement = true
            accessibilityLabel = text
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
        func mark(_ on: Bool, selected: Bool) {
            icon.tintColor = on ? LiquidTheme.accent : Self.off
            title.textColor = on ? Glass.text : Self.off
            accessibilityTraits = selected ? [.button, .selected] : .button
        }
        override func accessibilityActivate() -> Bool { activate?(); return true }
        private static let off = Glass.dyn(Glass.rgb(0x7A82A3), Glass.rgb(0x8F98BE))
    }

    init(_ specs: [(String, String)]) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isMultipleTouchEnabled = false
        // 与卡片统一：只用系统超薄毛玻璃，不再额外叠白色底。
        backgroundColor = .clear
        layer.cornerCurve = .continuous
        layer.borderWidth = 1 / UIScreen.main.scale
        layer.borderColor = Glass.stroke.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = Glass.rgb(0x281E0A).cgColor
        layer.shadowOpacity = 0  // 3.4: app-card style, no shadow
        layer.addSublayer(dockEdge)
        layer.shadowRadius = 18
        layer.shadowOffset = CGSize(width: 0, height: 10)
        blur.isUserInteractionEnabled = false
        blur.clipsToBounds = true
        blur.layer.cornerCurve = .continuous
        addSubview(blur)
        pill.isUserInteractionEnabled = false
        pill.backgroundColor = Self.pillRest
        pill.layer.cornerCurve = .continuous
        pill.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
        pill.layer.shadowColor = UIColor.black.cgColor
        pill.layer.shadowOpacity = 0.08
        pill.layer.shadowRadius = 8
        pill.layer.shadowOffset = CGSize(width: 0, height: 3)
        addSubview(pill)
        for (i, spec) in specs.enumerated() {
            let item = DockItem(spec.0, spec.1)
            item.activate = { [weak self] in self?.commit(i, stretch: true, haptic: true) }
            addSubview(item)
            items.append(item)
        }
        remark()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private let dockEdge = EdgeLayer()
    private static let pillRest = Glass.dyn(UIColor(white: 1, alpha: 0.92), UIColor(white: 1, alpha: 0.12))
    private static let pillLifted = Glass.dyn(UIColor(white: 1, alpha: 0.70), UIColor(white: 1, alpha: 0.18))

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        layer.borderColor = Glass.stroke.resolvedColor(with: traitCollection).cgColor
        setNeedsLayout()   // the edge hairline resolves its colours in layout
    }

    // MARK: geometry (slot centres overlap by `overlap`, as in MetalTabbar)

    private var step: CGFloat { max(0, (bounds.width - inset * 2 - overlap) / CGFloat(max(items.count, 1))) }
    private var lensSize: CGSize { CGSize(width: step + overlap, height: max(0, bounds.height - inset * 2)) }
    private var firstX: CGFloat { inset + lensSize.width / 2 }
    private var lastX: CGFloat { bounds.width - firstX }
    private func centerX(_ i: Int) -> CGFloat { firstX + CGFloat(i) * step }

    private func nearest(_ x: CGFloat) -> Int {
        guard step > 0, x.isFinite else { return selected }
        return Int(min(max(0, ((x - firstX) / step).rounded()), CGFloat(items.count - 1)))
    }

    /// MetalTabbar `trackingCenter`: the capsule leads the finger a little more the further it travels.
    private func trackingCenter(finger: CGFloat) -> CGFloat {
        let travel = min(1, abs(finger - touchStartX) / 204)
        let grab = (slotStartX - touchStartX) * (0.525 + 1.104 * travel)
        let outset: CGFloat = 4
        return min(lastX + outset, max(firstX - outset, finger + grab))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: bounds.height / 2).cgPath
        layer.borderWidth = 0
        dockEdge.fit(bounds, radius: bounds.height / 2)
        dockEdge.zPosition = 10
        blur.frame = bounds
        blur.layer.cornerRadius = bounds.height / 2
        for (i, item) in items.enumerated() {
            item.bounds = CGRect(origin: .zero, size: CGSize(width: step, height: lensSize.height))
            item.center = CGPoint(x: centerX(i), y: bounds.midY)
        }
        // Only re-place the capsule when the geometry changed, so a running settle/stretch is not cut off.
        guard !items.isEmpty, touch == nil, lensSize != lastLensSize else { return }
        lastLensSize = lensSize
        pill.layer.removeAllAnimations()
        pill.bounds = CGRect(origin: .zero, size: lensSize)
        pill.center = CGPoint(x: centerX(selected), y: bounds.midY)
        pill.layer.cornerRadius = lensSize.height / 2
    }

    // MARK: touches

    /// Every touch goes to the dock itself; the items only draw and carry accessibility.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isUserInteractionEnabled, !isHidden, alpha > 0.01, self.point(inside: point, with: event) else { return nil }
        return self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard touch == nil, let first = touches.first, !items.isEmpty else { return }
        touch = first
        let x = first.location(in: self).x
        let index = nearest(x)
        touchStartX = x
        slotStartX = centerX(index)
        tracking = false
        moved = false
        setHighlighted(index, haptic: false)
        if index == selected { beginTracking() }
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(holdFired), object: nil)
        perform(#selector(holdFired), with: nil, afterDelay: 0.12)
    }

    /// Held 0.12s on another tab: lift the capsule there, so a drag starts from under the finger.
    @objc private func holdFired() {
        guard touch != nil, !tracking else { return }
        beginTracking()
        let target = slotStartX
        UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.76, initialSpringVelocity: 0,
                       options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.pill.center.x = target
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touch, touches.contains(touch) else { return }
        let x = touch.location(in: self).x
        if abs(x - touchStartX) >= 4 { moved = true }
        if !tracking, moved { beginTracking() }
        guard tracking else { return }
        setHighlighted(nearest(x), haptic: true)
        // Follow the finger directly; the spring is only for the release.
        pill.layer.removeAllAnimations()
        pill.center.x = reduceMotion ? centerX(nearest(x)) : trackingCenter(finger: x)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touch, touches.contains(touch) else { return }
        let index = nearest(touch.location(in: self).x)
        // A short press without movement is a tap, even if it crossed the hold threshold.
        let dragged = moved
        endTouch()
        commit(index, stretch: !dragged, haptic: !dragged)
        applyPending()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touch, touches.contains(touch) else { return }
        endTouch()
        settle(to: selected, stretch: false)
        applyPending()
    }

    private var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    private func beginTracking() {
        guard !tracking else { return }
        tracking = true
        setLifted(true)
    }

    private func endTouch() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(holdFired), object: nil)
        touch = nil
        tracking = false
        highlighted = nil
        setLifted(false)
        remark()
    }

    private func applyPending() {
        guard let index = pendingSelect else { return }
        pendingSelect = nil
        select(index, animated: true)
    }

    private func setHighlighted(_ index: Int, haptic: Bool) {
        guard highlighted != index else { return }
        if haptic, highlighted != nil { Haptics.select() }
        highlighted = index
        remark()
    }

    /// Icons under the pressed capsule grow 16% (MetalTabbar content lift); the capsule itself lifts 8%.
    private func setLifted(_ lift: Bool) {
        guard lifted != lift else { return }
        lifted = lift
        let animations = {
            let scale: CGFloat = lift && !self.reduceMotion ? 1.08 : 1
            self.pill.transform = CGAffineTransform(scaleX: scale, y: scale)
            self.pill.backgroundColor = lift ? Self.pillLifted : Self.pillRest
            self.pill.layer.borderWidth = lift ? 1 : 0
            for (i, item) in self.items.enumerated() {
                let grow = lift && !self.reduceMotion && i == self.highlighted
                item.icon.transform = grow ? CGAffineTransform(scaleX: 1.16, y: 1.16) : .identity
            }
        }
        UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0,
                       options: [.beginFromCurrentState, .allowUserInteraction], animations: animations)
    }

    private func remark() {
        let on = highlighted ?? selected
        for (i, item) in items.enumerated() {
            item.mark(i == on, selected: i == selected)
            if lifted && !reduceMotion {
                UIView.animate(withDuration: 0.2, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                    item.icon.transform = i == on ? CGAffineTransform(scaleX: 1.16, y: 1.16) : .identity
                }
            }
        }
    }

    /// User choice: move the capsule, then tell the owner.
    private func commit(_ index: Int, stretch: Bool, haptic: Bool) {
        guard items.indices.contains(index) else { return }
        let changed = index != selected
        selected = index
        remark()
        settle(to: index, stretch: stretch && changed)
        if changed {
            if haptic { Haptics.select() }
            onSelect?(index)
        }
    }

    /// Programmatic selection (e.g. a row that jumps to another tab).
    func select(_ index: Int, animated: Bool) {
        guard items.indices.contains(index), index != selected else { return }
        guard touch == nil else { pendingSelect = index; return }
        selected = index
        remark()
        if animated && window != nil { settle(to: index, stretch: true) } else { setNeedsLayout() }
    }

    /// MetalTabbar tap: spring (response 0.52, damping 0.74) with the capsule ~18pt wider mid-flight.
    private func settle(to index: Int, stretch: Bool) {
        let target = centerX(index)
        guard window != nil, !reduceMotion else {
            pill.center.x = target
            return
        }
        UIView.animate(withDuration: 0.52, delay: 0, usingSpringWithDamping: 0.74, initialSpringVelocity: 0,
                       options: [.beginFromCurrentState, .allowUserInteraction]) {
            self.pill.center.x = target
        }
        guard stretch else { return }
        let rest = lensSize
        UIView.animateKeyframes(withDuration: 0.42, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.45) {
                self.pill.bounds.size = CGSize(width: rest.width + 18, height: rest.height - 2)
                self.pill.layer.cornerRadius = (rest.height - 2) / 2
            }
            UIView.addKeyframe(withRelativeStartTime: 0.45, relativeDuration: 0.55) {
                self.pill.bounds.size = rest
                self.pill.layer.cornerRadius = rest.height / 2
            }
        }
    }
}

// MARK: - MK 设计系统（SwiftUI 版，取自 MntKit 3.2.1 墨蓝扁平风格）
// 扁平卡片 + 渐变发丝描边、无阴影；圆角 24（卡片）/ 18（输入框、小卡）/ 12（图标块）；按钮一律胶囊。
// 颜色跟随系统浅色/深色；强调色沿用 Geranium 自己的 AccentColor。

enum MK {
    static let text = Color(uiColor: Glass.text)
    static let secondary = Color(uiColor: Glass.dyn(Glass.rgb(0x58607E), Glass.rgb(0x9AA3C7)))
    static let tertiary = Color(uiColor: Glass.dyn(Glass.rgb(0x676E8A), Glass.rgb(0x6E7699)))
    static let accent = Color(uiColor: LiquidTheme.accent)
    static let online = Color(uiColor: Glass.dyn(Glass.rgb(0x16724A), Glass.rgb(0x30D158)))
    static let danger = Color(uiColor: Glass.dyn(Glass.rgb(0xB3261E), Glass.rgb(0xFF7D6E)))
    /// 卡片底：浅色不透明白，深色墨蓝 36%。
    static let fillUI = Glass.dyn(Glass.rgb(0xFFFFFF), Glass.rgb(0x141E50, 0.36))
    static let fill = Color(uiColor: fillUI)
    static let pageBaseUI = Glass.dyn(Glass.rgb(0xF3F5FB), UIColor(red: 0.05, green: 0.05, blue: 0.08, alpha: 1))
    static let separator = Color(uiColor: Glass.separator)
    static func wash(_ dark: CGFloat, light: CGFloat) -> Color { Color(uiColor: Glass.wash(dark, light: light)) }

    static let cardRadius: CGFloat = 24
    static let fieldRadius: CGFloat = 18
    static let tileRadius: CGFloat = 12

    /// 全局外观：导航栏、列表背景、开关颜色。
    static func installAppearance() {
        let scrolled = UINavigationBarAppearance()
        scrolled.configureWithTransparentBackground()
        scrolled.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterial)
        let top = UINavigationBarAppearance()
        top.configureWithTransparentBackground()
        for a in [scrolled, top] {
            a.titleTextAttributes = [.foregroundColor: Glass.text]
            a.largeTitleTextAttributes = [.foregroundColor: Glass.text]
        }
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = scrolled
        bar.compactAppearance = scrolled
        bar.scrollEdgeAppearance = top
        bar.tintColor = LiquidTheme.accent
        UITableView.appearance().backgroundColor = .clear
        UISwitch.appearance().onTintColor = LiquidTheme.accent
    }
}

/// 渐变发丝描边（EdgeLayer 的 SwiftUI 版）：顶部稍亮，底部稍淡。
struct MKEdge<S: InsettableShape>: View {
    var shape: S
    var body: some View {
        shape.strokeBorder(LinearGradient(colors: [MK.wash(0.10, light: 0.14), MK.wash(0.04, light: 0.07)],
                                          startPoint: .top, endPoint: .bottom), lineWidth: 1)
    }
}

extension View {
    /// 扁平卡片：卡片底色 + 渐变发丝边，无阴影。`material`：叠在地图上时改用超薄毛玻璃底。
    func mkCard(radius: CGFloat = MK.cardRadius, material: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .circular)
        return self
            .background {
                // 所有卡片 / Cell 都用原版的系统超薄毛玻璃底。
                shape.fill(.ultraThinMaterial)
            }
            .overlay(MKEdge(shape: shape))
            .clipShape(shape)
    }

    /// 页面背景（MntKit Backdrop：雾白 / 近黑斜向渐变 + 靛蓝、青色两团光）。
    func mkPageBackground() -> some View {
        background(MKBackdrop().ignoresSafeArea())
    }

    /// 列表去掉系统底色，露出页面背景。
    @ViewBuilder
    func mkHideListBackground() -> some View {
        if #available(iOS 16.0, *) {
            self.scrollContentBackground(.hidden)
        } else {
            self
        }
    }
}

struct MKBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                LinearGradient(colors: dark
                               ? [Color(red: 0.07, green: 0.07, blue: 0.10), Color(red: 0.05, green: 0.05, blue: 0.08), Color(red: 0.03, green: 0.05, blue: 0.06)]
                               : [Color(uiColor: Glass.rgb(0xF8F9FE)), Color(uiColor: Glass.rgb(0xF1F3FB)), Color(uiColor: Glass.rgb(0xEAF2F3))],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Color(uiColor: .systemIndigo).opacity(dark ? 0.12 : 0.10), .clear],
                               center: UnitPoint(x: 0.85, y: 0.08), startRadius: 0, endRadius: w * 0.7)
                RadialGradient(colors: [Color(uiColor: .systemTeal).opacity(dark ? 0.06 : 0.08), .clear],
                               center: UnitPoint(x: 0.05, y: 0.62), startRadius: 0, endRadius: w * 0.6)
            }
            .frame(width: w, height: h)
        }
    }
}

/// 胶囊按钮（MKDialog 按钮）：强调色淡底 + 同色发丝边；filled 为主按钮，叠超薄毛玻璃、染色更重。按下 97% 微缩，禁用变淡。
struct MKCapsuleButtonStyle: ButtonStyle {
    var tint: Color? = MK.accent
    var filled = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let t = tint ?? MK.text
        return configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(t)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            // 主按钮（filled）也不用实色：系统超薄毛玻璃 + 强调色淡染 + 同色发丝边，和卡片统一。
            .background {
                ZStack {
                    if filled { Capsule().fill(.ultraThinMaterial) }
                    Capsule().fill(tint == nil ? MK.wash(0.08, light: 0.06) : t.opacity(filled ? 0.20 : 0.14))
                }
            }
            .overlay(Capsule().strokeBorder(t.opacity(filled ? 0.5 : 0.4), lineWidth: 1 / UIScreen.main.scale))
            .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
            .scaleEffect(configuration.isPressed && enabled ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// 状态胶囊：圆点 + 文字，绿色 / 灰色 / 红色。
struct MKStatusPill: View {
    enum Kind { case ok, neutral, bad }
    var text: String
    var kind: Kind

    var body: some View {
        let (dot, fg, bg): (Color, Color, Color) = {
            switch kind {
            case .ok: return (.green, MK.online, Color.green.opacity(0.14))
            case .neutral: return (Color(uiColor: .systemGray2), MK.secondary, Color.gray.opacity(0.14))
            case .bad: return (.red, MK.danger, Color.red.opacity(0.13))
            }
        }()
        HStack(spacing: 6) {
            Circle().fill(dot).frame(width: 7, height: 7)
            Text(text).font(.system(size: 12, weight: .semibold)).foregroundColor(fg)
        }
        .padding(.leading, 9).padding(.trailing, 10).padding(.vertical, 4)
        .background(Capsule().fill(bg))
        .fixedSize()
    }
}

/// 图标块：强调色淡底圆角方块 + 彩色 SF Symbol（行图标）。
struct MKTile: View {
    var symbol: String
    var color: Color = MK.accent
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.47, weight: .semibold))
            .foregroundColor(color)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.3, style: .circular).fill(color.opacity(0.16)))
    }
}

/// 分组标题（卡片上方的小字）。
struct MKSectionHeader: View {
    var title: String
    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(MK.secondary)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 分组卡片：一张卡片里放多行，行间用缩进的发丝分隔线。
struct MKGroup<Content: View>: View {
    var header: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 8) {
            if let header { MKSectionHeader(title: header) }
            VStack(spacing: 0) { content }
                .mkCard()
        }
    }
}

/// 卡片里的一行：统一内边距与最小高度。
struct MKRow<Content: View>: View {
    var divider = true
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) { content }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(minHeight: 52)
            if divider {
                Rectangle().fill(MK.separator).frame(height: 1 / UIScreen.main.scale).padding(.leading, 16)
            }
        }
    }
}
