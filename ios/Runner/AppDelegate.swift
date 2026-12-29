import UIKit
import Flutter
import AVKit
import app_links

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // Unclaimed URLs make Flutter replay launch callbacks to legacy plugins,
        // registering flutter_foreground_task's background task twice.
        AppLinks.shared.urlHandledCallBack = { url in
            url.scheme?.lowercased() == "kazumi"
        }
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

        let registrar = engineBridge.applicationRegistrar
        let messenger = registrar.messenger()

        // Register real iOS 26/27 UIKit Liquid Glass platform views.
        registrar.register(
            NativeLiquidGlassTabBarFactory(messenger: messenger),
            withId: "kazumi/native_tab_bar"
        )
        registrar.register(
            NativeLiquidGlassButtonFactory(messenger: messenger),
            withId: "kazumi/native_glass_button"
        )
        registrar.register(
            NativeLiquidGlassSurfaceFactory(messenger: messenger),
            withId: "kazumi/native_glass_surface"
        )

        let channel = FlutterMethodChannel(
            name: "com.predidit.kazumi/intent",
            binaryMessenger: messenger
        )
        channel.setMethodCallHandler { [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) in
            if call.method == "openWithReferer" {
                guard let args = call.arguments else { return }
                if let myArgs = args as? [String: Any],
                   let url = myArgs["url"] as? String,
                   let referer = myArgs["referer"] as? String {
                    self?.openVideoWithReferer(url: url, referer: referer)
                }
                result(nil)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }

        let storageChannel = FlutterMethodChannel(
            name: "com.predidit.kazumi/storage",
            binaryMessenger: messenger
        )
        storageChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
            if call.method == "getAvailableStorage" {
                do {
                    let attrs = try FileManager.default.attributesOfFileSystem(
                        forPath: NSHomeDirectory()
                    )
                    if let freeSize = attrs[.systemFreeSize] as? Int64 {
                        result(freeSize)
                    } else {
                        result(-1)
                    }
                } catch {
                    result(-1)
                }
            } else {
                result(FlutterMethodNotImplemented)
            }
        }

        // Native haptics: UISelectionFeedbackGenerator / UIImpactFeedbackGenerator /
        // UINotificationFeedbackGenerator, so commit, success and error feel like
        // a system app (Dart side: lib/utils/haptics.dart).
        let hapticsChannel = FlutterMethodChannel(
            name: "com.predidit.kazumi/haptics",
            binaryMessenger: messenger
        )
        hapticsChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
            guard call.method == "play", let name = call.arguments as? String else {
                result(FlutterMethodNotImplemented)
                return
            }
            KazumiHaptics.play(name)
            result(nil)
        }
    }

    // TODO: ADD VLC SUPPORT
    // VLC can be downloaded from iOS App Store, but don't know how to build selectable app lists, while checking if it is installled.
    // VLC supports more video formats than AVPlayer but does not support referer while AVPlayer does
    private func openVideoWithReferer(url: String, referer: String) {
        guard let videoUrl = URL(string: url) else { return }

        let headers: [String: String] = [
            "Referer": referer,
        ]
        let asset = AVURLAsset(url: videoUrl, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let playerItem = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: playerItem)
        let playerViewController = AVPlayerViewController()
        playerViewController.player = player
        playerViewController.videoGravity = AVLayerVideoGravity.resizeAspect

        // Use UIScene API instead of deprecated keyWindow
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            return
        }

        rootViewController.present(playerViewController, animated: true) {
            playerViewController.player?.play()
        }
    }
}

// MARK: - Haptics bridge (UIFeedbackGenerator family)

private enum KazumiHaptics {
    static func play(_ name: String) {
        switch name {
        case "selection":
            UISelectionFeedbackGenerator().selectionChanged()
        case "light":
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case "medium":
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case "heavy":
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case "success":
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "warning":
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case "error":
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        default:
            break
        }
    }
}

// MARK: - Shared Helpers for Native Liquid Glass Platform Views

private func kazumiColorFromARGB(_ argb: Int) -> UIColor {
    let a = CGFloat((argb >> 24) & 0xFF) / 255.0
    let r = CGFloat((argb >> 16) & 0xFF) / 255.0
    let g = CGFloat((argb >> 8) & 0xFF) / 255.0
    let b = CGFloat(argb & 0xFF) / 255.0
    return UIColor(red: r, green: g, blue: b, alpha: a)
}

private func kazumiIsUIGlassAvailable() -> Bool {
    #if compiler(>=6.2)
    if #available(iOS 26.0, *) {
        guard let cls = NSClassFromString("UIGlassEffect") as? NSObject.Type else {
            return false
        }
        return cls.responds(to: Selector(("effectWithStyle:")))
    }
    #endif
    return false
}

// MARK: - 1. Native iOS 26/27 Liquid Glass UITabBar Platform View

private final class PassthroughTabBarContainerView: UIView {
    weak var tabBar: UITabBar?

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let bar = tabBar, !bar.isHidden, bar.alpha > 0.01 else {
            return nil
        }
        let converted = convert(point, to: bar)
        return bar.hitTest(converted, with: event)
    }
}

private final class NativeLiquidGlassTabBarFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        return NativeLiquidGlassTabBarPlatformView(
            frame: frame,
            viewId: viewId,
            args: args,
            messenger: messenger
        )
    }
}

private final class NativeLiquidGlassTabBarPlatformView: NSObject, FlutterPlatformView, UITabBarDelegate {
    private let channel: FlutterMethodChannel
    private let container: PassthroughTabBarContainerView
    private let bar: UITabBar

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.channel = FlutterMethodChannel(
            name: "kazumi/native_tab_bar_\(viewId)",
            binaryMessenger: messenger
        )
        self.container = PassthroughTabBarContainerView(frame: frame)
        self.bar = UITabBar(frame: .zero)

        var labels: [String] = []
        var symbols: [String] = []
        var selectedIndex: Int = 0
        var isDark: Bool = false
        var tint: UIColor?

        if let dict = args as? [String: Any] {
            labels = (dict["labels"] as? [String]) ?? []
            symbols = (dict["sfSymbols"] as? [String]) ?? []
            if let v = dict["selectedIndex"] as? NSNumber { selectedIndex = v.intValue }
            if let v = dict["isDark"] as? NSNumber { isDark = v.boolValue }
            if let n = dict["tint"] as? NSNumber { tint = kazumiColorFromARGB(n.intValue) }
        }

        super.init()

        container.backgroundColor = .clear
        container.isOpaque = false
        container.clipsToBounds = false
        container.overrideUserInterfaceStyle = isDark ? .dark : .light
        container.tabBar = bar

        bar.delegate = self
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.clipsToBounds = false
        if let tint = tint {
            bar.tintColor = tint
        }
        // On iOS 26+, leave standardAppearance untouched so UIKit renders the
        // authentic floating Liquid Glass capsule, refraction, and drag lens.
        if #unavailable(iOS 26.0) {
            let appearance = UITabBarAppearance()
            appearance.configureWithDefaultBackground()
            bar.standardAppearance = appearance
            if #available(iOS 15.0, *) {
                bar.scrollEdgeAppearance = appearance
            }
        }

        bar.items = Self.buildItems(labels: labels, symbols: symbols)
        if let items = bar.items, selectedIndex >= 0, selectedIndex < items.count {
            bar.selectedItem = items[selectedIndex]
        }

        container.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            bar.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            bar.topAnchor.constraint(greaterThanOrEqualTo: container.topAnchor),
        ])

        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { result(nil); return }
            switch call.method {
            case "getIntrinsicSize":
                let targetWidth = self.container.bounds.width > 0
                    ? self.container.bounds.width
                    : (self.container.window?.bounds.width ?? 393.0)
                let size = self.bar.sizeThatFits(
                    CGSize(width: targetWidth, height: CGFloat.greatestFiniteMagnitude)
                )
                result([
                    "width": Double(size.width),
                    "height": Double(size.height),
                ])
            case "setSelectedIndex":
                if let dict = call.arguments as? [String: Any],
                   let idx = (dict["index"] as? NSNumber)?.intValue,
                   let items = self.bar.items,
                   idx >= 0, idx < items.count {
                    self.bar.selectedItem = items[idx]
                }
                result(nil)
            case "setStyle":
                if let dict = call.arguments as? [String: Any] {
                    if let isDark = (dict["isDark"] as? NSNumber)?.boolValue {
                        self.container.overrideUserInterfaceStyle = isDark ? .dark : .light
                    }
                    if let n = dict["tint"] as? NSNumber {
                        self.bar.tintColor = kazumiColorFromARGB(n.intValue)
                    }
                }
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView {
        return container
    }

    func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
        guard let items = tabBar.items, let index = items.firstIndex(of: item) else { return }
        channel.invokeMethod("valueChanged", arguments: ["index": index])
    }

    private static func buildItems(labels: [String], symbols: [String]) -> [UITabBarItem] {
        let count = max(labels.count, symbols.count)
        var items: [UITabBarItem] = []
        items.reserveCapacity(count)
        for i in 0..<count {
            let title = i < labels.count ? labels[i] : nil
            let image: UIImage? = i < symbols.count ? UIImage(systemName: symbols[i]) : nil
            items.append(UITabBarItem(title: title, image: image, tag: i))
        }
        return items
    }
}

// MARK: - 2. Native iOS 26/27 Liquid Glass UIButton Platform View

private final class NativeLiquidGlassButtonFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        return NativeLiquidGlassButtonPlatformView(
            frame: frame,
            viewId: viewId,
            args: args,
            messenger: messenger
        )
    }
}

private final class NativeLiquidGlassButtonPlatformView: NSObject, FlutterPlatformView {
    private let channel: FlutterMethodChannel
    private let container: UIView
    private let button: UIButton

    private var titleText: String?
    private var iconName: String?
    private var iconSize: CGFloat = 17.0
    private var buttonStyle: String = "glass"
    private var tintColor: UIColor?
    private var isDark: Bool = false
    private var isEnabled: Bool = true

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.channel = FlutterMethodChannel(
            name: "kazumi/native_glass_button_\(viewId)",
            binaryMessenger: messenger
        )
        self.container = UIView(frame: frame)
        self.button = UIButton(type: .system)

        super.init()

        if let dict = args as? [String: Any] {
            parseProps(dict)
        }

        container.backgroundColor = .clear
        container.isOpaque = false
        container.clipsToBounds = false
        container.overrideUserInterfaceStyle = isDark ? .dark : .light

        button.translatesAutoresizingMaskIntoConstraints = false
        button.clipsToBounds = false
        button.addTarget(self, action: #selector(handleTap), for: .touchUpInside)

        container.addSubview(button)
        NSLayoutConstraint.activate([
            button.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            button.topAnchor.constraint(equalTo: container.topAnchor),
            button.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])

        applyConfiguration()

        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { result(nil); return }
            switch call.method {
            case "setProps":
                if let dict = call.arguments as? [String: Any] {
                    self.parseProps(dict)
                    self.container.overrideUserInterfaceStyle = self.isDark ? .dark : .light
                    self.applyConfiguration()
                }
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView {
        return container
    }

    @objc private func handleTap() {
        guard isEnabled else { return }
        channel.invokeMethod("pressed", arguments: nil)
    }

    private func parseProps(_ dict: [String: Any]) {
        if dict.keys.contains("title") {
            titleText = dict["title"] as? String
        }
        if dict.keys.contains("iconName") {
            iconName = dict["iconName"] as? String
        }
        if let n = dict["iconSize"] as? NSNumber {
            iconSize = CGFloat(truncating: n)
        }
        if let s = dict["style"] as? String {
            buttonStyle = s
        }
        if let n = dict["tint"] as? NSNumber {
            tintColor = kazumiColorFromARGB(n.intValue)
        } else if dict.keys.contains("tint") {
            tintColor = nil
        }
        if let v = dict["isDark"] as? NSNumber {
            isDark = v.boolValue
        }
        if let v = dict["enabled"] as? NSNumber {
            isEnabled = v.boolValue
        }
    }

    private func applyConfiguration() {
        button.isEnabled = isEnabled
        if #available(iOS 15.0, *) {
            var cfg: UIButton.Configuration
            switch buttonStyle {
            case "prominentGlass":
                #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    cfg = .prominentGlass()
                    button.tintColor = tintColor
                } else {
                    cfg = .filled()
                    if let tint = tintColor {
                        cfg.baseBackgroundColor = tint
                    }
                }
                #else
                cfg = .filled()
                if let tint = tintColor {
                    cfg.baseBackgroundColor = tint
                }
                #endif
            case "clearGlass":
                #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    cfg = .clearGlass()
                } else {
                    cfg = .tinted()
                }
                #else
                cfg = .tinted()
                #endif
                button.tintColor = tintColor
            default:
                #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    cfg = .glass()
                } else {
                    cfg = .tinted()
                }
                #else
                cfg = .tinted()
                #endif
                button.tintColor = tintColor
                if let tint = tintColor {
                    cfg.baseForegroundColor = tint
                }
            }

            cfg.cornerStyle = .capsule
            if let name = iconName, !name.isEmpty {
                let symCfg = UIImage.SymbolConfiguration(pointSize: iconSize, weight: .semibold)
                cfg.image = UIImage(systemName: name, withConfiguration: symCfg)
            } else {
                cfg.image = nil
            }

            if let text = titleText, !text.isEmpty {
                cfg.title = text
                cfg.imagePadding = 6
                cfg.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
                cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                    var out = incoming
                    out.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
                    return out
                }
            } else {
                cfg.title = nil
                cfg.contentInsets = .zero
            }
            button.configuration = cfg
        } else {
            button.setTitle(titleText, for: .normal)
            if let name = iconName, !name.isEmpty {
                button.setImage(UIImage(systemName: name), for: .normal)
            }
            if let tint = tintColor {
                button.tintColor = tint
            }
        }
    }
}

// MARK: - 3. Native iOS 26/27 UIGlassEffect Backdrop Surface Platform View

private final class WeakGlassDisplayLinkProxy: NSObject {
    private weak var target: NativeGlassBackdropUIView?

    init(_ target: NativeGlassBackdropUIView) {
        self.target = target
    }

    @objc func tick() {
        target?.onVisibilityTick()
    }
}

private final class NativeGlassBackdropUIView: UIView {
    private let effectView = UIVisualEffectView()
    private var isMounted = false
    private var visibilityLink: CADisplayLink?

    var styleName: String = "regular"
    var isInteractiveGlass: Bool = false
    var glassTintColor: UIColor?
    var isDarkMode: Bool = false
    var isCapsule: Bool = false
    var topLeftRadius: CGFloat = 24
    var topRightRadius: CGFloat = 24
    var bottomLeftRadius: CGFloat = 24
    var bottomRightRadius: CGFloat = 24

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = false
        effectView.isUserInteractionEnabled = false
        effectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        effectView.frame = bounds
        addSubview(effectView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        visibilityLink?.invalidate()
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        return nil
    }

    private var isEffectRenderable: Bool {
        guard window != nil else { return false }
        var opacity: CGFloat = 1.0
        var cursor: UIView? = self
        while let current = cursor {
            if current.isHidden { return false }
            opacity *= current.alpha
            cursor = current.superview
        }
        return opacity > 0.02
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        effectView.frame = bounds
        guard !isMounted else { return }
        if isEffectRenderable {
            installEffect()
        } else {
            startWaitingForVisibility()
        }
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            effectView.effect = UIVisualEffect()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            isMounted = false
            stopWaitingForVisibility()
        } else {
            setNeedsLayout()
        }
    }

    fileprivate func onVisibilityTick() {
        if isEffectRenderable {
            setNeedsLayout()
        }
    }

    private func startWaitingForVisibility() {
        guard visibilityLink == nil else { return }
        let link = CADisplayLink(
            target: WeakGlassDisplayLinkProxy(self),
            selector: #selector(WeakGlassDisplayLinkProxy.tick)
        )
        link.add(to: .main, forMode: .common)
        visibilityLink = link
    }

    private func stopWaitingForVisibility() {
        visibilityLink?.invalidate()
        visibilityLink = nil
    }

    private func installEffect() {
        isMounted = true
        stopWaitingForVisibility()
        effectView.effect = UIVisualEffect()
        applyEffect()
    }

    func applyEffect() {
        effectView.overrideUserInterfaceStyle = isDarkMode ? .dark : .light
        guard isMounted else { return }

        #if compiler(>=6.2)
        if #available(iOS 26.0, *), kazumiIsUIGlassAvailable() {
            let uiStyle: UIGlassEffect.Style = (styleName == "clear") ? .clear : .regular
            let glass = UIGlassEffect(style: uiStyle)
            glass.isInteractive = isInteractiveGlass
            glass.tintColor = glassTintColor
            effectView.effect = glass
            if isCapsule {
                effectView.cornerConfiguration = .capsule()
            } else {
                effectView.cornerConfiguration = .corners(
                    topLeftRadius: .fixed(topLeftRadius),
                    topRightRadius: .fixed(topRightRadius),
                    bottomLeftRadius: .fixed(bottomLeftRadius),
                    bottomRightRadius: .fixed(bottomRightRadius)
                )
            }
            return
        }
        #endif

        // Fallback on iOS < 26
        effectView.effect = UIBlurEffect(style: isDarkMode ? .systemChromeMaterialDark : .systemChromeMaterialLight)
        effectView.layer.cornerRadius = isCapsule ? bounds.height / 2 : topLeftRadius
        effectView.layer.cornerCurve = .continuous
        effectView.clipsToBounds = true
    }
}

private final class NativeLiquidGlassSurfaceFactory: NSObject, FlutterPlatformViewFactory {
    private let messenger: FlutterBinaryMessenger

    init(messenger: FlutterBinaryMessenger) {
        self.messenger = messenger
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        return NativeLiquidGlassSurfacePlatformView(
            frame: frame,
            viewId: viewId,
            args: args,
            messenger: messenger
        )
    }
}

private final class NativeLiquidGlassSurfacePlatformView: NSObject, FlutterPlatformView {
    private let channel: FlutterMethodChannel
    private let glassView: NativeGlassBackdropUIView

    init(frame: CGRect, viewId: Int64, args: Any?, messenger: FlutterBinaryMessenger) {
        self.channel = FlutterMethodChannel(
            name: "kazumi/native_glass_surface_\(viewId)",
            binaryMessenger: messenger
        )
        self.glassView = NativeGlassBackdropUIView(frame: frame)

        super.init()

        if let dict = args as? [String: Any] {
            applyProps(dict)
        }

        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { result(nil); return }
            switch call.method {
            case "setProps":
                if let dict = call.arguments as? [String: Any] {
                    self.applyProps(dict)
                    self.glassView.applyEffect()
                }
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    func view() -> UIView {
        return glassView
    }

    private func applyProps(_ dict: [String: Any]) {
        if let s = dict["style"] as? String {
            glassView.styleName = s
        }
        if let v = dict["interactive"] as? NSNumber {
            glassView.isInteractiveGlass = v.boolValue
        }
        if let n = dict["tint"] as? NSNumber {
            glassView.glassTintColor = kazumiColorFromARGB(n.intValue)
        } else if dict.keys.contains("tint") {
            glassView.glassTintColor = nil
        }
        if let v = dict["isDark"] as? NSNumber {
            glassView.isDarkMode = v.boolValue
        }
        if let v = dict["capsule"] as? NSNumber {
            glassView.isCapsule = v.boolValue
        }
        if let n = dict["topLeftRadius"] as? NSNumber {
            glassView.topLeftRadius = CGFloat(truncating: n)
        }
        if let n = dict["topRightRadius"] as? NSNumber {
            glassView.topRightRadius = CGFloat(truncating: n)
        }
        if let n = dict["bottomLeftRadius"] as? NSNumber {
            glassView.bottomLeftRadius = CGFloat(truncating: n)
        }
        if let n = dict["bottomRightRadius"] as? NSNumber {
            glassView.bottomRightRadius = CGFloat(truncating: n)
        }
    }
}
