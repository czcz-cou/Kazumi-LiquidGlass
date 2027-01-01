import UIKit
import Flutter
import AVKit
import app_links

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
    // Native bridge for Reduce Transparency plus the system color channel,
    // both registered together in didInitializeImplicitFlutterEngine.
    private var accessibilityChannel: FlutterMethodChannel?
    // iOS 27+ NowPlaying framework bridge (iOS 15-26 still use audio_service).
    private var nowPlayingBridge: KazumiNowPlayingBridge?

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

        // Register the persistent UIKit Liquid Glass platform views. Small
        // floating buttons render their glass inside Flutter's scene instead:
        // a platform view per button stalled hybrid composition during route
        // transitions and sheet animations (see liquid_glass.dart).
        registrar.register(
            NativeLiquidGlassTabBarFactory(messenger: messenger),
            withId: "kazumi/native_tab_bar"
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
                guard let myArgs = call.arguments as? [String: Any],
                      let url = myArgs["url"] as? String,
                      let referer = myArgs["referer"] as? String else {
                    result(FlutterError(
                        code: "bad_args",
                        message: "openWithReferer requires string url and referer",
                        details: nil
                    ))
                    return
                }
                guard self?.openVideoWithReferer(url: url, referer: referer) == true else {
                    result(FlutterError(
                        code: "present_failed",
                        message: "Unable to present AVPlayerViewController",
                        details: nil
                    ))
                    return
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
            switch call.method {
            case "play":
                guard let name = call.arguments as? String else {
                    result(nil)
                    return
                }
                KazumiHaptics.play(name)
                result(nil)
            case "prepare":
                KazumiHaptics.prepare()
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
        // Dynamic system colors: resolve UIKit's semantic colors for
        // light/dark and normal/increased contrast so Flutter paints the real
        // system palette instead of hand-copied RGB values (Dart side:
        // lib/utils/system_colors.dart).
        let systemColorsChannel = FlutterMethodChannel(
            name: "com.predidit.kazumi/system_colors",
            binaryMessenger: messenger
        )
        systemColorsChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
            if call.method == "getColors" {
                result(KazumiSystemColors.payload())
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
        // Reduce Transparency: Flutter's MediaQuery does not expose
        // UIAccessibility.isReduceTransparencyEnabled. Registered here next to
        // the system color channel; the observer is added on the main thread
        // (this method runs on the main thread) and pushes every change so the
        // switch applies immediately without restarting the app. Dart side:
        // lib/utils/system_accessibility.dart.
        let accessibilityChannel = FlutterMethodChannel(
            name: "com.predidit.kazumi/accessibility",
            binaryMessenger: messenger
        )
        self.accessibilityChannel = accessibilityChannel
        accessibilityChannel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
            if call.method == "isReduceTransparencyEnabled" {
                result(UIAccessibility.isReduceTransparencyEnabled)
            } else {
                result(FlutterMethodNotImplemented)
            }
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleReduceTransparencyStatusDidChange),
            name: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            object: nil
        )
        // Warm the cached generators as soon as the engine is up so the first
        // tap does not pay the Taptic Engine spin-up delay.
        KazumiHaptics.prepare()
        // Keep a strong reference so the channel handler stays alive.
        nowPlayingBridge = KazumiNowPlayingBridge(messenger: messenger)
    }

    @objc private func handleReduceTransparencyStatusDidChange() {
        DispatchQueue.main.async { [weak self] in
            self?.accessibilityChannel?.invokeMethod(
                "reduceTransparencyChanged",
                arguments: UIAccessibility.isReduceTransparencyEnabled
            )
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // TODO: ADD VLC SUPPORT
    // VLC can be downloaded from iOS App Store, but don't know how to build selectable app lists, while checking if it is installled.
    // VLC supports more video formats than AVPlayer but does not support referer while AVPlayer does
    @discardableResult
    private func openVideoWithReferer(url: String, referer: String) -> Bool {
        guard let videoUrl = URL(string: url), let presenter = topViewController() else {
            return false
        }

        let headers: [String: String] = [
            "Referer": referer,
        ]
        let asset = AVURLAsset(url: videoUrl, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let playerItem = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: playerItem)
        let playerViewController = KazumiExternalPlayerViewController()
        playerViewController.player = player
        playerViewController.videoGravity = AVLayerVideoGravity.resizeAspect
        // UIViewController defaults to a page sheet on iPad; the external player
        // must always open full screen, like AVPlayerViewController expects.
        playerViewController.modalPresentationStyle = .fullScreen

        presenter.present(playerViewController, animated: true) {
            player.play()
        }
        return true
    }

    /// Returns the top-most view controller of the active window scene so a
    /// presented Flutter dialog/sheet never blocks the external player.
    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive })
            ?? scenes.first else {
            return nil
        }
        let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

/// AVPlayerViewController keeps playing audio after it is dismissed unless it
/// is told to stop; stop playback and drop the player when the screen goes away.
private final class KazumiExternalPlayerViewController: AVPlayerViewController {
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || isMovingFromParent {
            player?.pause()
            player = nil
        }
    }
}

// MARK: - Haptics bridge (UIFeedbackGenerator family)

private enum KazumiHaptics {
    // Keep one prepared generator per kind. Creating a fresh generator on every
    // call leaves the Taptic Engine cold, which delays or drops rapid haptics
    // (e.g. selection ticks while scrolling a picker).
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let lightGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let heavyGenerator = UIImpactFeedbackGenerator(style: .heavy)
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    static func prepare() {
        selectionGenerator.prepare()
        lightGenerator.prepare()
        mediumGenerator.prepare()
        heavyGenerator.prepare()
        notificationGenerator.prepare()
    }

    static func play(_ name: String) {
        // Re-arm only the generator that fired (Apple's recommended pattern
        // for consecutive feedback) instead of waking all five every time.
        switch name {
        case "selection":
            selectionGenerator.selectionChanged()
            selectionGenerator.prepare()
        case "light":
            lightGenerator.impactOccurred()
            lightGenerator.prepare()
        case "medium":
            mediumGenerator.impactOccurred()
            mediumGenerator.prepare()
        case "heavy":
            heavyGenerator.impactOccurred()
            heavyGenerator.prepare()
        case "success":
            notificationGenerator.notificationOccurred(.success)
            notificationGenerator.prepare()
        case "warning":
            notificationGenerator.notificationOccurred(.warning)
            notificationGenerator.prepare()
        case "error":
            notificationGenerator.notificationOccurred(.error)
            notificationGenerator.prepare()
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
        // Leave standardAppearance untouched so UIKit renders its authentic
        // floating Liquid Glass capsule, refraction and drag lens. Dart only
        // creates this native tab bar on iOS 26+; on older systems the Flutter
        // Liquid Glass fallback is used instead, and we deliberately avoid
        // installing a legacy opaque UITabBarAppearance fallback here.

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

    deinit {
        channel.setMethodCallHandler(nil)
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

// MARK: - 2. Native iOS 26/27 UIGlassEffect Backdrop Surface Platform View

private final class NativeGlassBackdropUIView: UIView {
    private let effectView = UIVisualEffectView()
    private var isMounted = false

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

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        effectView.frame = bounds
        updateFallbackMask()
        if !isMounted {
            installEffect()
        }
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            isMounted = false
            effectView.effect = UIVisualEffect()
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            setNeedsLayout()
        }
    }

    private func installEffect() {
        isMounted = true
        effectView.effect = UIVisualEffect()
        applyEffect()
    }

    func applyEffect() {
        effectView.overrideUserInterfaceStyle = isDarkMode ? .dark : .light
        guard isMounted else { return }

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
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

        // Fallback on iOS < 26. Dart gates native glass views to iOS 26+, so
        // this is a safety net only; it still honours the four independent
        // corner radii requested by the Flutter side (e.g. a bottom sheet with
        // rounded top corners and square bottom corners).
        effectView.effect = UIBlurEffect(style: isDarkMode ? .systemChromeMaterialDark : .systemChromeMaterialLight)
        effectView.layer.cornerCurve = .continuous
        if isCapsule {
            effectView.layer.mask = nil
            effectView.layer.cornerRadius = min(bounds.width, bounds.height) / 2
            effectView.clipsToBounds = true
            return
        }
        let radii = [topLeftRadius, topRightRadius, bottomLeftRadius, bottomRightRadius]
        let uniform = radii.allSatisfy { abs($0 - radii[0]) < 0.01 }
        if uniform {
            effectView.layer.mask = nil
            effectView.layer.cornerRadius = radii[0]
            effectView.clipsToBounds = true
        } else {
            effectView.layer.cornerRadius = 0
            effectView.clipsToBounds = false
            let maskLayer = CAShapeLayer()
            maskLayer.frame = effectView.bounds
            maskLayer.path = kazumiRoundedRectPath(
                in: effectView.bounds,
                topLeft: topLeftRadius,
                topRight: topRightRadius,
                bottomLeft: bottomLeftRadius,
                bottomRight: bottomRightRadius
            )
            effectView.layer.mask = maskLayer
        }
    }

    /// Recomputes the iOS < 26 corner mask after a bounds change.
    fileprivate func updateFallbackMask() {
        guard let maskLayer = effectView.layer.mask as? CAShapeLayer else { return }
        maskLayer.frame = effectView.bounds
        maskLayer.path = kazumiRoundedRectPath(
            in: effectView.bounds,
            topLeft: topLeftRadius,
            topRight: topRightRadius,
            bottomLeft: bottomLeftRadius,
            bottomRight: bottomRightRadius
        )
    }
}

/// Rounded rectangle path with independent corner radii (works on every iOS
/// version, unlike `CALayer.cornerRadius` which only supports uniform corners).
private func kazumiRoundedRectPath(
    in rect: CGRect,
    topLeft: CGFloat,
    topRight: CGFloat,
    bottomLeft: CGFloat,
    bottomRight: CGFloat
) -> CGPath {
    let maxRadius = max(0, min(rect.width, rect.height) / 2)
    let tl = max(0, min(topLeft, maxRadius))
    let tr = max(0, min(topRight, maxRadius))
    let bl = max(0, min(bottomLeft, maxRadius))
    let br = max(0, min(bottomRight, maxRadius))
    let path = CGMutablePath()
    path.move(to: CGPoint(x: rect.minX, y: rect.minY + tl))
    path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY),
                tangent2End: CGPoint(x: rect.minX + tl, y: rect.minY), radius: tl)
    path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
    path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY),
                tangent2End: CGPoint(x: rect.maxX, y: rect.minY + tr), radius: tr)
    path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
    path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY),
                tangent2End: CGPoint(x: rect.maxX - br, y: rect.maxY), radius: br)
    path.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
    path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY),
                tangent2End: CGPoint(x: rect.minX, y: rect.maxY - bl), radius: bl)
    path.closeSubpath()
    return path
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

    deinit {
        channel.setMethodCallHandler(nil)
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

/// Resolves UIKit's dynamic semantic colors for the four appearance/contrast
/// states Flutter's theme needs. Kept in sync with the token names in
/// lib/utils/system_colors.dart.
private enum KazumiSystemColors {
    private static let tokens: [(String, UIColor)] = [
        ("label", UIColor.label),
        ("secondaryLabel", UIColor.secondaryLabel),
        ("tertiaryLabel", UIColor.tertiaryLabel),
        ("quaternaryLabel", UIColor.quaternaryLabel),
        ("placeholderText", UIColor.placeholderText),
        ("separator", UIColor.separator),
        ("opaqueSeparator", UIColor.opaqueSeparator),
        ("link", UIColor.link),
        ("systemBackground", UIColor.systemBackground),
        ("secondarySystemBackground", UIColor.secondarySystemBackground),
        ("tertiarySystemBackground", UIColor.tertiarySystemBackground),
        ("systemGroupedBackground", UIColor.systemGroupedBackground),
        ("secondarySystemGroupedBackground", UIColor.secondarySystemGroupedBackground),
        ("tertiarySystemGroupedBackground", UIColor.tertiarySystemGroupedBackground),
        ("systemFill", UIColor.systemFill),
        ("secondarySystemFill", UIColor.secondarySystemFill),
        ("tertiarySystemFill", UIColor.tertiarySystemFill),
        ("quaternarySystemFill", UIColor.quaternarySystemFill),
        ("systemRed", UIColor.systemRed),
        ("systemOrange", UIColor.systemOrange),
        ("systemYellow", UIColor.systemYellow),
        ("systemGreen", UIColor.systemGreen),
        ("systemMint", UIColor.systemMint),
        ("systemTeal", UIColor.systemTeal),
        ("systemCyan", UIColor.systemCyan),
        ("systemBlue", UIColor.systemBlue),
        ("systemIndigo", UIColor.systemIndigo),
        ("systemPurple", UIColor.systemPurple),
        ("systemPink", UIColor.systemPink),
        ("systemBrown", UIColor.systemBrown),
        ("systemGray", UIColor.systemGray),
        ("systemGray2", UIColor.systemGray2),
        ("systemGray3", UIColor.systemGray3),
        ("systemGray4", UIColor.systemGray4),
        ("systemGray5", UIColor.systemGray5),
        ("systemGray6", UIColor.systemGray6),
    ]

    static func payload() -> [String: [String: Int]] {
        let states: [(String, UIUserInterfaceStyle, UIAccessibilityContrast)] = [
            ("light", .light, .normal),
            ("dark", .dark, .normal),
            ("lightHighContrast", .light, .high),
            ("darkHighContrast", .dark, .high),
        ]
        var result: [String: [String: Int]] = [:]
        for (name, style, contrast) in states {
            let traits = UITraitCollection(traitsFrom: [
                UITraitCollection(userInterfaceStyle: style),
                UITraitCollection(accessibilityContrast: contrast),
            ])
            var colors: [String: Int] = [:]
            for (key, color) in tokens {
                colors[key] = argb(color.resolvedColor(with: traits))
            }
            result[name] = colors
        }
        return result
    }

    private static func argb(_ color: UIColor) -> Int {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            return 0
        }
        func channel(_ value: CGFloat) -> Int {
            Int((min(max(value, 0), 1) * 255).rounded())
        }
        return (channel(a) << 24) | (channel(r) << 16) | (channel(g) << 8) | channel(b)
    }
}
