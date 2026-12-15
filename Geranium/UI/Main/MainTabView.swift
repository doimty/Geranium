//
//  MainTabView.swift
//  Geranium
//
//  底栏：液态玻璃浮动 Dock（移植自 MntKit 3.3.0 的 LiquidGlassView + LiquidDock）。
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
    static let text = dyn(rgb(0x141A33), rgb(0xEEF1FF))
}

enum LiquidTheme {
    /// 选中图标用应用自己的强调色，和地图页按钮一致。
    static let accent = UIColor(named: "AccentColor") ?? .systemPink
}

enum Haptics {
    static func select() { UISelectionFeedbackGenerator().selectionChanged() }
}


// MARK: - liquid glass (3.3.0)
//
// Glass for iOS 15+ in the way Telegram-iOS draws its pre-iOS 26 "legacy" glass
// (GlassBackgroundComponent/LegacyGlassView): a private CABackdropLayer that samples what is behind
// the view, run through a small blur and a strong saturation boost, then a thin tint, a top sheen and a
// bright rim on top. Ported from Doimty's MntKit 3.3.0 (LiquidGlass.swift / LiquidDock); no Telegram code is copied.
//
// The refraction Telegram adds on iOS 17+ (a mesh transform on the backdrop) is left out: Geranium runs on
// iOS 15, and every layer here stays a plain view, so UIView animations carry the glass along.
// Low Power Mode, Reduce Transparency, or a missing CABackdropLayer fall back to a system material.

enum GlassFilters {
    static let backdropClass: AnyClass? = NSClassFromString("CABackdropLayer")
    private static let filterClass: AnyObject? = NSClassFromString("CAFilter")

    /// `CAFilter.filterWithType:`; nil when the class or the type is missing on this system.
    static func make(_ type: String) -> NSObject? {
        guard let cls = filterClass else { return nil }
        let sel = NSSelectorFromString("filterWithType:")
        guard cls.responds(to: sel) else { return nil }
        return cls.perform(sel, with: type as NSString)?.takeUnretainedValue() as? NSObject
    }

    static var available: Bool { backdropClass != nil && make("gaussianBlur") != nil }

    /// System settings that ask for less see-through glass.
    static var prefersSolid: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled || UIAccessibility.isReduceTransparencyEnabled
    }
}

/// A view whose own layer is a CABackdropLayer, so its frame and corners animate with UIKit.
private final class BackdropView: UIView {
    override class var layerClass: AnyClass { GlassFilters.backdropClass ?? CALayer.self }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        // Sample at half resolution: the blur hides it and iOS 15 devices keep their frame rate.
        if layer.responds(to: NSSelectorFromString("setScale:")) { layer.setValue(0.5, forKey: "scale") }
        layer.rasterizationScale = 0.5
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func apply(blur: CGFloat, saturation: CGFloat, brightness: CGFloat) {
        var filters: [NSObject] = []
        if let s = GlassFilters.make("colorSaturate") {
            s.setValue(saturation, forKey: "inputAmount")
            filters.append(s)
        }
        if brightness != 0, let b = GlassFilters.make("colorBrightness") {
            b.setValue(brightness, forKey: "inputAmount")
            filters.append(b)
        }
        if let g = GlassFilters.make("gaussianBlur") {
            g.setValue(blur, forKey: "inputRadius")
            g.setValue(true, forKey: "inputNormalizeEdges")
            filters.append(g)
        }
        layer.filters = filters
    }
}

private final class GradientFill: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    var gradient: CAGradientLayer { layer as! CAGradientLayer }
}

final class LiquidGlassView: UIView {
    enum Style {
        /// Floating bars: the dock and the navigation bar (iPadn tab bar: blur 20, saturation 1.8).
        case bar
        /// The selection lens that slides inside the dock: barely blurred, bright and clear.
        case lens
        /// Dialogs, toasts and other floating panels: frosted enough to read text on.
        case panel
    }

    enum Shape: Equatable {
        case capsule
        case rounded(CGFloat)
    }

    let style: Style
    var shape: Shape { didSet { if shape != oldValue { setNeedsLayout() } } }
    /// A colour wash over the glass (the reload bar's amber); nil for the neutral tint.
    var tint: UIColor? { didSet { restyle() } }
    var showsRim = true { didSet { rim.isHidden = !showsRim } }
    /// Views put here sit above the glass.
    let contentView = UIView()

    private var backdrop: BackdropView?
    private var fallback: UIVisualEffectView?
    private let fill = UIView()
    private let sheen = GradientFill()
    /// The 1 pt edge. A border (not a masked stroke), so it follows the corners while bounds animate.
    private let rim = UIView()

    init(style: Style, shape: Shape = .capsule) {
        self.style = style
        self.shape = shape
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        clipsToBounds = true
        layer.cornerCurve = .continuous
        for v in [fill, sheen, rim, contentView] {
            v.isUserInteractionEnabled = v === contentView
            v.frame = bounds
            v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(v)
        }
        sheen.gradient.startPoint = CGPoint(x: 0.5, y: 0)
        sheen.gradient.endPoint = CGPoint(x: 0.5, y: 1)
        sheen.gradient.locations = [0, 0.55]
        rim.layer.cornerCurve = .continuous
        rim.layer.borderWidth = 1
        for name in [Notification.Name.NSProcessInfoPowerStateDidChange,
                     UIAccessibility.reduceTransparencyStatusDidChangeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: name, object: nil)
        }
        rebuild()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { NotificationCenter.default.removeObserver(self) }

    @objc private func settingsChanged() {
        DispatchQueue.main.async { [weak self] in self?.rebuild() }
    }

    private var usesBackdrop: Bool { GlassFilters.available && !GlassFilters.prefersSolid }

    private func rebuild() {
        backdrop?.removeFromSuperview()
        fallback?.removeFromSuperview()
        backdrop = nil
        fallback = nil
        let base: UIView
        if usesBackdrop {
            let b = BackdropView(frame: bounds)
            switch style {
            case .bar: b.apply(blur: 20, saturation: 1.8, brightness: 0)
            case .lens: b.apply(blur: 2, saturation: 1.5, brightness: 0.02)
            case .panel: b.apply(blur: 24, saturation: 1.6, brightness: 0)
            }
            backdrop = b
            base = b
        } else {
            let material: UIBlurEffect.Style = style == .lens ? .systemUltraThinMaterial : .systemThinMaterial
            let v = UIVisualEffectView(effect: UIBlurEffect(style: material))
            v.isUserInteractionEnabled = false
            fallback = v
            base = v
        }
        base.frame = bounds
        base.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        insertSubview(base, at: 0)
        restyle()
    }

    /// Tint, sheen and rim strengths per style and appearance.
    private func restyle() {
        let dark = traitCollection.userInterfaceStyle == .dark
        let solid = backdrop == nil
        let wash: UIColor
        let shine: CGFloat
        let rimAlpha: CGFloat
        switch style {
        case .bar:
            wash = dark ? UIColor(white: 1, alpha: 0.06) : UIColor(white: 1, alpha: solid ? 0.30 : 0.42)
            shine = dark ? 0.08 : 0.30
            rimAlpha = dark ? 0.16 : 0.75
        case .lens:
            wash = dark ? UIColor(white: 1, alpha: 0.14) : UIColor(white: 1, alpha: 0.62)
            shine = dark ? 0.16 : 0.45
            rimAlpha = dark ? 0.28 : 0.90
        case .panel:
            wash = dark ? Glass.rgb(0x131932, 0.62) : UIColor(white: 1, alpha: 0.62)
            shine = dark ? 0.06 : 0.25
            rimAlpha = dark ? 0.14 : 0.70
        }
        fill.backgroundColor = wash
        if let t = tint?.resolvedColor(with: traitCollection) {
            fill.backgroundColor = t.withAlphaComponent(dark ? 0.16 : 0.12)
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sheen.gradient.colors = [UIColor.white.withAlphaComponent(shine).cgColor, UIColor.white.withAlphaComponent(0).cgColor]
        // The sheen makes the top of the edge read brighter than the bottom (light from above).
        // Light mode: a touch of ink in the rim so the glass edge shows on the pale page.
        rim.layer.borderColor = (dark ? UIColor(white: 1, alpha: rimAlpha)
                                      : Glass.rgb(0xD5DCF2).withAlphaComponent(rimAlpha)).cgColor
        CATransaction.commit()
    }

    private var radius: CGFloat {
        switch shape {
        case .capsule: return bounds.height / 2
        case .rounded(let r): return min(r, bounds.height / 2, bounds.width / 2)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Set inside UIKit's animation blocks when the host animates bounds, so the corner follows.
        let r = radius
        layer.cornerRadius = r
        fallback?.layer.cornerRadius = r
        rim.layer.cornerRadius = r
        rim.layer.borderWidth = 1 / UIScreen.main.scale * (UIScreen.main.scale > 2 ? 2 : 1.5)
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        if previous?.userInterfaceStyle != traitCollection.userInterfaceStyle { restyle() }
    }
}



/// Floating capsule tab bar. The capsule motion follows MetalTabbar by SHTM (MIT,
/// https://github.com/Tangerine-29/MetalTabbar): press the selected tab and drag the lifted capsule
/// across, or hold any tab briefly; on release it snaps to the nearest tab with a spring. A plain tap
/// moves the capsule with a short stretch. 3.3.0: the dock and the capsule are LiquidGlassView (Telegram's
/// pre-iOS 26 glass: backdrop blur + saturation, sheen and rim), the dock after iPadn's glass tab bar.
final class LiquidDock: UIView {
    static let height: CGFloat = 64
    static let bottomGap: CGFloat = 6
    var onSelect: ((Int) -> Void)?
    private(set) var selected = 0
    private let glass = LiquidGlassView(style: .bar)
    /// The selection lens. Its own glass, so it brightens what passes under it.
    private let pill = LiquidGlassView(style: .lens)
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
        backgroundColor = .clear
        layer.cornerCurve = .continuous
        // Floating glass needs a soft lift off the page (iPadn: 12% black, radius 16, 6 down).
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowRadius = 16
        layer.shadowOffset = CGSize(width: 0, height: 6)
        addSubview(glass)
        pill.isUserInteractionEnabled = false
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

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.30 : 0.12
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
        layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.30 : 0.12
        glass.frame = bounds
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
            // Lifted, the lens turns clearer, like glass picked up off the bar.
            self.pill.alpha = lift ? 0.82 : 1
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
                self.pill.layoutIfNeeded()   // the glass sets its capsule corner in layout
            }
            UIView.addKeyframe(withRelativeStartTime: 0.45, relativeDuration: 0.55) {
                self.pill.bounds.size = rest
                self.pill.layoutIfNeeded()
            }
        }
    }
}

