// Blueprint.swift
// A universal SwiftUI debugging overlay for layout introspection.
// Supports iOS 17+ and macOS 14+. Single-file, zero dependencies.

import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - BlueprintState

/// Observable state object that manages which debug layers are visible.
@Observable
final class BlueprintState {
    /// Layer 1: Red outlines and position labels.
    var layer1On: Bool = true
    /// Layer 2: Yellow padding visualization.
    var layer2On: Bool = true
    /// Layer 3: Blue alignment info and guide lines.
    var layer3On: Bool = true
    /// Layer 4: Magenta dimension lines with labels.
    var layer4On: Bool = true
    /// Layer 5: Green gap/spacing visualization.
    var layer5On: Bool = true
    /// Whether text labels are rendered on each layer.
    var labelsOn: Bool = true
    /// Master toggle for the entire overlay.
    var isActive: Bool = false

    /// Saved layer state for toggle-all (backtick) feature.
    var savedLayerState: [Bool]? = nil

    /// Collected view hierarchy metadata from introspection.
    var introspectedViews: [IntrospectedViewInfo] = []
    /// The root view's frame in global coordinates, used to convert introspected frames.
    var rootFrame: CGRect = .zero

    func toggleLayer(_ n: Int) {
        switch n {
        case 1: layer1On.toggle()
        case 2: layer2On.toggle()
        case 3: layer3On.toggle()
        case 4: layer4On.toggle()
        case 5: layer5On.toggle()
        default: break
        }
    }

    func toggleLabels() {
        labelsOn.toggle()
    }

    /// Toggle all layers on/off. First call saves current state and turns all off;
    /// second call restores the saved state.
    func toggleAll() {
        if let saved = savedLayerState {
            // Restore from saved state.
            layer1On = saved[0]
            layer2On = saved[1]
            layer3On = saved[2]
            layer4On = saved[3]
            layer5On = saved[4]
            labelsOn = saved[5]
            savedLayerState = nil
        } else {
            // Save current state and turn everything off.
            savedLayerState = [layer1On, layer2On, layer3On, layer4On, layer5On, labelsOn]
            layer1On = false
            layer2On = false
            layer3On = false
            layer4On = false
            layer5On = false
            labelsOn = false
        }
    }

    func activate() {
        isActive = true
    }

    func deactivate() {
        isActive = false
    }
}

// MARK: - Introspected View Info

/// Metadata extracted from a single UIKit/AppKit view in the hierarchy.
struct IntrospectedViewInfo: Identifiable {
    let id = UUID()
    /// Frame in the coordinate space of the root overlay.
    var frame: CGRect
    /// Human-readable class name of the backing view.
    var className: String
    /// Estimated content insets (padding heuristic).
    var contentInsets: EdgeInsets
    /// Best-guess layout container type (VStack, HStack, etc.).
    var containerType: String?
    /// Best-guess alignment description.
    var alignment: String?
    /// Depth in the view tree (0 = root).
    var depth: Int
    /// Detected spacing (gap) between this view and the next sibling, if any.
    var spacing: CGFloat? = nil
}

// MARK: - View Extension

extension View {
    /// Attaches the Blueprint debugging overlay to this view.
    /// Toggle with Escape (macOS) or shake gesture (iOS).
    func blueprint() -> some View {
        modifier(BlueprintModifier())
    }
}

// MARK: - BlueprintModifier

struct BlueprintModifier: ViewModifier {
    @State private var state = BlueprintState()
    @State private var rootSize: CGSize = .zero

    func body(content: Content) -> some View {
        content
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear {
                            rootSize = geo.size
                            state.rootFrame = geo.frame(in: .global)
                        }
                        .onChange(of: geo.size) { _, newSize in
                            rootSize = newSize
                            state.rootFrame = geo.frame(in: .global)
                        }
                }
            )
            .overlay {
                if state.isActive {
                    ZStack {
                        // Introspection bridge — collects UIKit/AppKit frames.
                        ViewHierarchyIntrospector(state: state)
                            .frame(width: 0, height: 0)
                            .allowsHitTesting(false)

                        // The actual debug overlay.
                        BlueprintOverlay(state: state, rootSize: rootSize)
                            .allowsHitTesting(false)

                        // HUD showing layer state.
                        BlueprintHUD(state: state)
                            .allowsHitTesting(false)

                        #if os(iOS)
                        // Floating control strip at the bottom (hit-testable).
                        BlueprintControlStrip(state: state)
                        #endif
                    }
                }
            }
            #if os(macOS)
            .onKeyPress(.escape) {
                state.deactivate()
                return .handled
            }
            .onKeyPress(characters: .init("1")) {
                if state.isActive { state.toggleLayer(1) }
                else { state.activate() }
                return .handled
            }
            .onKeyPress(characters: .init("2")) {
                if state.isActive { state.toggleLayer(2) }
                else { state.activate() }
                return .handled
            }
            .onKeyPress(characters: .init("3")) {
                if state.isActive { state.toggleLayer(3) }
                else { state.activate() }
                return .handled
            }
            .onKeyPress(characters: .init("4")) {
                if state.isActive { state.toggleLayer(4) }
                else { state.activate() }
                return .handled
            }
            .onKeyPress(characters: .init("5")) {
                if state.isActive { state.toggleLayer(5) }
                else { state.activate() }
                return .handled
            }
            .onKeyPress(characters: .init("0")) {
                if state.isActive { state.toggleLabels() }
                return .handled
            }
            .onKeyPress(characters: .init("`")) {
                if state.isActive { state.toggleAll() }
                return .handled
            }
            #endif
            #if os(iOS)
            .onShake {
                if state.isActive { state.deactivate() }
                else { state.activate() }
            }
            #endif
            .environment(state)
    }
}

// MARK: - BlueprintOverlay

/// The main overlay view that renders color-coded annotations over every detected element.
struct BlueprintOverlay: View {
    let state: BlueprintState
    let rootSize: CGSize

    var body: some View {
        Canvas { context, size in
            let views = state.introspectedViews
            for info in views {
                let rect = info.frame

                // Clamp to overlay bounds to avoid drawing outside.
                guard rect.width > 0, rect.height > 0 else { continue }
                guard rect.maxX > 0, rect.maxY > 0 else { continue }
                guard rect.minX < size.width, rect.minY < size.height else { continue }

                // Layer 1 — Red: Outlines + Position
                if state.layer1On {
                    drawOutlineAndPosition(context: &context, rect: rect)
                }

                // Layer 2 — Yellow: Padding
                if state.layer2On {
                    drawPadding(context: &context, rect: rect, insets: info.contentInsets)
                }

                // Layer 3 — Blue: Alignment
                if state.layer3On {
                    drawAlignment(context: &context, rect: rect, info: info, canvasSize: size)
                }

                // Layer 4 — Magenta: Dimensions
                if state.layer4On {
                    drawDimensions(context: &context, rect: rect)
                }
            }

            // Layer 5 — Green: Gaps (drawn after per-view layers so it can group siblings)
            if state.layer5On {
                drawGaps(context: &context, views: views, canvasSize: size)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    // MARK: Layer 1 — Red Outlines + Position

    private func drawOutlineAndPosition(context: inout GraphicsContext, rect: CGRect) {
        let redColor = Color.red
        // Border
        let borderPath = Path(rect)
        context.stroke(borderPath, with: .color(redColor), lineWidth: 1)

        guard state.labelsOn else { return }
        // Position label at top-left
        let label = String(format: "(%.0f, %.0f)", rect.origin.x, rect.origin.y)
        let text = Text(label)
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundColor(.white)
        let resolved = context.resolve(text)
        let textSize = resolved.measure(in: CGSize(width: 200, height: 20))

        let bgRect = CGRect(
            x: rect.minX,
            y: rect.minY - textSize.height - 2,
            width: textSize.width + 6,
            height: textSize.height + 2
        )
        context.fill(Path(bgRect), with: .color(redColor.opacity(0.85)))
        context.draw(resolved, at: CGPoint(x: bgRect.midX, y: bgRect.midY), anchor: .center)
    }

    // MARK: Layer 2 — Yellow Padding

    private func drawPadding(context: inout GraphicsContext, rect: CGRect, insets: EdgeInsets) {
        let yellowFill = Color.yellow.opacity(0.18)
        let yellowBorder = Color.yellow.opacity(0.6)

        // Top padding
        if insets.top > 1 {
            let r = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: insets.top)
            context.fill(Path(r), with: .color(yellowFill))
            context.stroke(Path(r), with: .color(yellowBorder), lineWidth: 0.5)
            if state.labelsOn {
                drawSmallLabel(context: &context, text: "p-top: \(Int(insets.top))", at: CGPoint(x: r.midX, y: r.midY), color: .yellow)
            }
        }
        // Bottom padding
        if insets.bottom > 1 {
            let r = CGRect(x: rect.minX, y: rect.maxY - insets.bottom, width: rect.width, height: insets.bottom)
            context.fill(Path(r), with: .color(yellowFill))
            context.stroke(Path(r), with: .color(yellowBorder), lineWidth: 0.5)
            if state.labelsOn {
                drawSmallLabel(context: &context, text: "p-bottom: \(Int(insets.bottom))", at: CGPoint(x: r.midX, y: r.midY), color: .yellow)
            }
        }
        // Leading padding
        if insets.leading > 1 {
            let r = CGRect(x: rect.minX, y: rect.minY, width: insets.leading, height: rect.height)
            context.fill(Path(r), with: .color(yellowFill))
            context.stroke(Path(r), with: .color(yellowBorder), lineWidth: 0.5)
            if state.labelsOn {
                drawSmallLabel(context: &context, text: "p-left: \(Int(insets.leading))", at: CGPoint(x: r.midX, y: r.midY), color: .yellow)
            }
        }
        // Trailing padding
        if insets.trailing > 1 {
            let r = CGRect(x: rect.maxX - insets.trailing, y: rect.minY, width: insets.trailing, height: rect.height)
            context.fill(Path(r), with: .color(yellowFill))
            context.stroke(Path(r), with: .color(yellowBorder), lineWidth: 0.5)
            if state.labelsOn {
                drawSmallLabel(context: &context, text: "p-right: \(Int(insets.trailing))", at: CGPoint(x: r.midX, y: r.midY), color: .yellow)
            }
        }
    }

    // MARK: Layer 3 — Blue Alignment

    private func drawAlignment(context: inout GraphicsContext, rect: CGRect, info: IntrospectedViewInfo, canvasSize: CGSize) {
        let blueColor = Color.blue

        // Container type label
        if state.labelsOn, let container = info.containerType {
            let alignStr = info.alignment.map { " (\($0))" } ?? ""
            let label = "\(container)\(alignStr)"
            drawSmallLabel(context: &context, text: label, at: CGPoint(x: rect.midX, y: rect.maxY + 8), color: blueColor)
        }

        // Dotted center guide lines (only for views that appear centered).
        let parentCenter = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
        let threshold: CGFloat = 4
        if abs(rect.midX - parentCenter.x) < threshold {
            // Vertical center line
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            context.stroke(
                path,
                with: .color(blueColor.opacity(0.5)),
                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
            )
        }
        if abs(rect.midY - parentCenter.y) < threshold {
            // Horizontal center line
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            context.stroke(
                path,
                with: .color(blueColor.opacity(0.5)),
                style: StrokeStyle(lineWidth: 1, dash: [4, 3])
            )
        }
    }

    // MARK: Layer 4 — Magenta Dimensions

    private func drawDimensions(context: inout GraphicsContext, rect: CGRect) {
        let magenta = Color(red: 0.85, green: 0.15, blue: 0.85)
        let capLen: CGFloat = 4
        let lineOffset: CGFloat = 12

        // --- Width dimension line (above the element) ---
        let wy = rect.minY - lineOffset
        // Main horizontal line
        var widthLine = Path()
        widthLine.move(to: CGPoint(x: rect.minX, y: wy))
        widthLine.addLine(to: CGPoint(x: rect.maxX, y: wy))
        context.stroke(widthLine, with: .color(magenta), lineWidth: 1)
        // Left end cap
        var leftCap = Path()
        leftCap.move(to: CGPoint(x: rect.minX, y: wy - capLen))
        leftCap.addLine(to: CGPoint(x: rect.minX, y: wy + capLen))
        context.stroke(leftCap, with: .color(magenta), lineWidth: 1)
        // Right end cap
        var rightCap = Path()
        rightCap.move(to: CGPoint(x: rect.maxX, y: wy - capLen))
        rightCap.addLine(to: CGPoint(x: rect.maxX, y: wy + capLen))
        context.stroke(rightCap, with: .color(magenta), lineWidth: 1)
        // Width label centered ABOVE the line
        if state.labelsOn {
            let wLabel = String(format: "%.0f", rect.width)
            let wText = Text(wLabel)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
            let resolved = context.resolve(wText)
            let textSize = resolved.measure(in: CGSize(width: 120, height: 20))
            let bgRect = CGRect(
                x: rect.midX - textSize.width / 2 - 3,
                y: wy - textSize.height - 4,
                width: textSize.width + 6,
                height: textSize.height + 2
            )
            context.fill(Path(bgRect), with: .color(magenta.opacity(0.85)))
            context.draw(resolved, at: CGPoint(x: bgRect.midX, y: bgRect.midY), anchor: .center)
        }

        // --- Height dimension line (right of the element) ---
        let hx = rect.maxX + lineOffset
        // Main vertical line
        var heightLine = Path()
        heightLine.move(to: CGPoint(x: hx, y: rect.minY))
        heightLine.addLine(to: CGPoint(x: hx, y: rect.maxY))
        context.stroke(heightLine, with: .color(magenta), lineWidth: 1)
        // Top end cap
        var topCap = Path()
        topCap.move(to: CGPoint(x: hx - capLen, y: rect.minY))
        topCap.addLine(to: CGPoint(x: hx + capLen, y: rect.minY))
        context.stroke(topCap, with: .color(magenta), lineWidth: 1)
        // Bottom end cap
        var bottomCap = Path()
        bottomCap.move(to: CGPoint(x: hx - capLen, y: rect.maxY))
        bottomCap.addLine(to: CGPoint(x: hx + capLen, y: rect.maxY))
        context.stroke(bottomCap, with: .color(magenta), lineWidth: 1)
        // Height label to the right of the line, centered vertically
        if state.labelsOn {
            let hLabel = String(format: "%.0f", rect.height)
            let hText = Text(hLabel)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
            let resolved = context.resolve(hText)
            let textSize = resolved.measure(in: CGSize(width: 120, height: 20))
            let bgRect = CGRect(
                x: hx + 4,
                y: rect.midY - textSize.height / 2 - 1,
                width: textSize.width + 6,
                height: textSize.height + 2
            )
            context.fill(Path(bgRect), with: .color(magenta.opacity(0.85)))
            context.draw(resolved, at: CGPoint(x: bgRect.midX, y: bgRect.midY), anchor: .center)
        }
    }

    // MARK: Layer 5 — Green Gaps

    private func drawGaps(context: inout GraphicsContext, views: [IntrospectedViewInfo], canvasSize: CGSize) {
        let greenColor = Color(red: 0, green: 0.8, blue: 0.4) // #00cc66

        // Group views by depth. Within each depth group, look for adjacent siblings
        // that share a similar parent frame (i.e., their frames are contained within
        // the same parent-level view).
        let grouped = Dictionary(grouping: views, by: { $0.depth })

        for (depth, siblings) in grouped {
            guard siblings.count >= 2 else { continue }

            // Find parent views (one depth level up) to group siblings by parent.
            let parents = grouped[depth - 1] ?? []

            // For each parent, find which children are contained within it.
            for parent in parents {
                let children = siblings.filter { child in
                    parent.frame.contains(CGPoint(x: child.frame.midX, y: child.frame.midY))
                }
                guard children.count >= 2 else { continue }

                // Sort children by their position to find gaps.
                // Detect if they are arranged more horizontally or vertically.
                let isHorizontal: Bool = {
                    let xs = children.map { $0.frame.minX }
                    let ys = children.map { $0.frame.minY }
                    let xSpread = (xs.max() ?? 0) - (xs.min() ?? 0)
                    let ySpread = (ys.max() ?? 0) - (ys.min() ?? 0)
                    return xSpread > ySpread
                }()

                let sorted: [IntrospectedViewInfo]
                if isHorizontal {
                    sorted = children.sorted { $0.frame.minX < $1.frame.minX }
                } else {
                    sorted = children.sorted { $0.frame.minY < $1.frame.minY }
                }

                for i in 0 ..< sorted.count - 1 {
                    let current = sorted[i]
                    let next = sorted[i + 1]

                    let gapRect: CGRect
                    let gapValue: CGFloat

                    if isHorizontal {
                        let gapX = current.frame.maxX
                        let gapWidth = next.frame.minX - current.frame.maxX
                        guard gapWidth > 0.5 else { continue }
                        let gapMinY = max(current.frame.minY, next.frame.minY)
                        let gapMaxY = min(current.frame.maxY, next.frame.maxY)
                        guard gapMaxY > gapMinY else { continue }
                        gapRect = CGRect(x: gapX, y: gapMinY, width: gapWidth, height: gapMaxY - gapMinY)
                        gapValue = gapWidth
                    } else {
                        let gapY = current.frame.maxY
                        let gapHeight = next.frame.minY - current.frame.maxY
                        guard gapHeight > 0.5 else { continue }
                        let gapMinX = max(current.frame.minX, next.frame.minX)
                        let gapMaxX = min(current.frame.maxX, next.frame.maxX)
                        guard gapMaxX > gapMinX else { continue }
                        gapRect = CGRect(x: gapMinX, y: gapY, width: gapMaxX - gapMinX, height: gapHeight)
                        gapValue = gapHeight
                    }

                    // Draw translucent green fill.
                    context.fill(Path(gapRect), with: .color(greenColor.opacity(0.2)))
                    context.stroke(Path(gapRect), with: .color(greenColor.opacity(0.5)), lineWidth: 0.5)

                    // Draw gap label.
                    if state.labelsOn {
                        let label = String(format: "gap:%.0f", gapValue)
                        drawSmallLabel(context: &context, text: label, at: CGPoint(x: gapRect.midX, y: gapRect.midY), color: greenColor)
                    }
                }
            }
        }
    }

    // MARK: Shared Label Helper

    private func drawSmallLabel(context: inout GraphicsContext, text: String, at point: CGPoint, color: Color) {
        let resolved = context.resolve(
            Text(text)
                .font(.system(size: 8, weight: .medium, design: .monospaced))
                .foregroundColor(.white)
        )
        let size = resolved.measure(in: CGSize(width: 200, height: 20))
        let bg = CGRect(
            x: point.x - size.width / 2 - 3,
            y: point.y - size.height / 2 - 1,
            width: size.width + 6,
            height: size.height + 2
        )
        context.fill(Path(bg), with: .color(color.opacity(0.8)))
        context.draw(resolved, at: CGPoint(x: bg.midX, y: bg.midY), anchor: .center)
    }
}

// MARK: - BlueprintHUD

/// A small heads-up display at the bottom-left showing which layers are active.
struct BlueprintHUD: View {
    let state: BlueprintState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            HStack(spacing: 0) {
                hudContent
                Spacer()
            }
        }
        .allowsHitTesting(false)
    }

    private var hudContent: some View {
        HStack(spacing: 4) {
            hudPip("1", color: .red, on: state.layer1On)
            hudPip("2", color: .yellow, on: state.layer2On)
            hudPip("3", color: .blue, on: state.layer3On)
            hudPip("4", color: .magenta, on: state.layer4On)
            hudPip("5", color: .green, on: state.layer5On)
            hudPip("L", color: .white, on: state.labelsOn)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.black.opacity(0.75))
        )
        .padding(8)
    }

    private func hudPip(_ label: String, color: Color, on: Bool) -> some View {
        Text(label)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(on ? color : color.opacity(0.25))
            .frame(width: 16, height: 16)
    }
}

// MARK: - iOS Control Strip

#if os(iOS)
/// A floating pill at the bottom of the screen with tappable layer toggles.
struct BlueprintControlStrip: View {
    let state: BlueprintState

    var body: some View {
        VStack {
            Spacer()
            HStack(spacing: 0) {
                Spacer()
                HStack(spacing: 2) {
                    controlButton("1", color: .red, on: state.layer1On) { state.toggleLayer(1) }
                    controlButton("2", color: .yellow, on: state.layer2On) { state.toggleLayer(2) }
                    controlButton("3", color: .blue, on: state.layer3On) { state.toggleLayer(3) }
                    controlButton("4", color: .magenta, on: state.layer4On) { state.toggleLayer(4) }
                    controlButton("5", color: .green, on: state.layer5On) { state.toggleLayer(5) }
                    Divider()
                        .frame(height: 20)
                        .background(Color.white.opacity(0.3))
                        .padding(.horizontal, 4)
                    controlButton("0", color: .white, on: state.labelsOn) { state.toggleLabels() }
                    controlButton("A", color: .white, on: state.savedLayerState == nil) { state.toggleAll() }
                    controlButton("X", color: .gray, on: true) { state.deactivate() }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                )
                Spacer()
            }
            .padding(.bottom, 24)
        }
    }

    private func controlButton(_ label: String, color: Color, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(on ? color : color.opacity(0.3))
                .frame(width: 32, height: 32)
                .background(
                    Circle()
                        .fill(on ? color.opacity(0.15) : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }
}
#endif

// MARK: - View Hierarchy Introspection

#if canImport(UIKit)

/// UIKit-based introspection bridge. Walks the UIView hierarchy and extracts layout metadata.
struct ViewHierarchyIntrospector: UIViewRepresentable {
    let state: BlueprintState

    func makeUIView(context: Context) -> IntrospectionAnchorView {
        let view = IntrospectionAnchorView()
        view.state = state
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: IntrospectionAnchorView, context: Context) {
        uiView.state = state
        // Schedule introspection after the current layout pass.
        DispatchQueue.main.async {
            uiView.performIntrospection()
        }
    }

    class IntrospectionAnchorView: UIView {
        var state: BlueprintState?

        func performIntrospection() {
            guard let state, state.isActive else { return }
            guard let root = findHostingViewRoot() else {
                // Graceful fallback — report only the root frame.
                state.introspectedViews = [
                    IntrospectedViewInfo(
                        frame: CGRect(origin: .zero, size: state.rootFrame.size),
                        className: "RootView",
                        contentInsets: .init(),
                        depth: 0
                    )
                ]
                return
            }

            var collected: [IntrospectedViewInfo] = []
            let rootOrigin = root.convert(CGPoint.zero, to: root)
            walkHierarchy(view: root, rootView: root, depth: 0, collected: &collected)
            state.introspectedViews = collected
        }

        /// Walks up the hierarchy to find the hosting view controller's root content view.
        private func findHostingViewRoot() -> UIView? {
            var candidate: UIView? = self
            while let v = candidate {
                // The hosting controller's content view is typically the first subview of the
                // UIHostingController's view, which has a class name containing "HostingView".
                let name = String(describing: type(of: v))
                if name.contains("HostingView") || name.contains("_UIHostingView") {
                    return v
                }
                candidate = v.superview
            }
            // Fallback: walk up to the window's rootViewController's view.
            return self.window?.rootViewController?.view
        }

        private func walkHierarchy(view: UIView, rootView: UIView, depth: Int, collected: inout [IntrospectedViewInfo]) {
            // Skip invisible views and very small views.
            guard !view.isHidden, view.alpha > 0.01 else { return }
            guard view.bounds.width > 1, view.bounds.height > 1 else { return }

            // Convert frame to root-relative coordinates, then adjust for the blueprint overlay's
            // coordinate space (which matches the modifier's content).
            let frameInRoot = view.convert(view.bounds, to: rootView)
            let adjustedFrame = CGRect(
                x: frameInRoot.origin.x - state!.rootFrame.origin.x + rootView.convert(CGPoint.zero, to: nil).x - state!.rootFrame.origin.x,
                y: frameInRoot.origin.y,
                width: frameInRoot.width,
                height: frameInRoot.height
            )

            // Use simple frame-in-root directly — the overlay shares the same coordinate space
            // as the content view being modified.
            let overlayFrame = frameInRoot

            // Estimate content insets by comparing view bounds to the union of direct subview frames.
            let contentInsets = estimateInsets(for: view)

            // Guess the container type from the class name.
            let className = String(describing: type(of: view))
            let (containerType, alignment) = classifyContainer(className)

            // Skip views that are clearly system infrastructure.
            let skipPrefixes = ["_UINavigationBar", "UIStatusBar", "UITransitionView", "UIDropShadowView"]
            if skipPrefixes.contains(where: { className.hasPrefix($0) }) { return }

            // Limit depth to avoid noise.
            guard depth < 12 else { return }

            collected.append(IntrospectedViewInfo(
                frame: overlayFrame,
                className: className,
                contentInsets: contentInsets,
                containerType: containerType,
                alignment: alignment,
                depth: depth
            ))

            // Calculate spacing between consecutive visible subviews.
            let visibleSubviews = view.subviews.filter { !$0.isHidden && $0.alpha > 0.01 && $0.bounds.width > 1 && $0.bounds.height > 1 }
            let startIndex = collected.count
            for subview in view.subviews {
                walkHierarchy(view: subview, rootView: rootView, depth: depth + 1, collected: &collected)
            }
            // After walking, patch spacing for the direct children we just added.
            if visibleSubviews.count >= 2 {
                // Determine layout axis from the visible subviews.
                let frames = visibleSubviews.map { $0.convert($0.bounds, to: rootView) }
                let xSpread = (frames.map(\.minX).max() ?? 0) - (frames.map(\.minX).min() ?? 0)
                let ySpread = (frames.map(\.minY).max() ?? 0) - (frames.map(\.minY).min() ?? 0)
                let isHorizontal = xSpread > ySpread

                let sortedFrames: [(Int, CGRect)] = visibleSubviews.enumerated().map { (idx, sv) in
                    (idx, sv.convert(sv.bounds, to: rootView))
                }.sorted { a, b in
                    isHorizontal ? a.1.minX < b.1.minX : a.1.minY < b.1.minY
                }

                for i in 0 ..< sortedFrames.count - 1 {
                    let gap: CGFloat
                    if isHorizontal {
                        gap = sortedFrames[i + 1].1.minX - sortedFrames[i].1.maxX
                    } else {
                        gap = sortedFrames[i + 1].1.minY - sortedFrames[i].1.maxY
                    }
                    if gap > 0.5 {
                        // Find the collected entry matching this subview's frame.
                        let targetFrame = sortedFrames[i].1
                        if let matchIdx = collected[startIndex...].firstIndex(where: { $0.depth == depth + 1 && $0.frame.origin.x == targetFrame.origin.x && $0.frame.origin.y == targetFrame.origin.y }) {
                            collected[matchIdx].spacing = gap
                        }
                    }
                }
            }
        }

        private func estimateInsets(for view: UIView) -> EdgeInsets {
            guard !view.subviews.isEmpty else { return EdgeInsets() }
            let bounds = view.bounds
            var childUnion: CGRect = .null
            for sub in view.subviews where !sub.isHidden && sub.alpha > 0.01 {
                childUnion = childUnion.union(sub.frame)
            }
            guard !childUnion.isNull, childUnion.width > 1, childUnion.height > 1 else {
                return EdgeInsets()
            }
            return EdgeInsets(
                top: max(0, childUnion.minY - bounds.minY),
                leading: max(0, childUnion.minX - bounds.minX),
                bottom: max(0, bounds.maxY - childUnion.maxY),
                trailing: max(0, bounds.maxX - childUnion.maxX)
            )
        }

        private func classifyContainer(_ className: String) -> (String?, String?) {
            let lower = className.lowercased()
            if lower.contains("vstack") || lower.contains("_vstacklayout") {
                return ("VStack", "center")
            } else if lower.contains("hstack") || lower.contains("_hstacklayout") {
                return ("HStack", "center")
            } else if lower.contains("zstack") || lower.contains("_zstacklayout") {
                return ("ZStack", "center")
            } else if lower.contains("lazyvgrid") {
                return ("LazyVGrid", nil)
            } else if lower.contains("lazyhgrid") {
                return ("LazyHGrid", nil)
            } else if lower.contains("lazyvstack") {
                return ("LazyVStack", nil)
            } else if lower.contains("lazyhstack") {
                return ("LazyHStack", nil)
            } else if lower.contains("list") && lower.contains("cell") {
                return ("List.Cell", nil)
            } else if lower.contains("scrollview") {
                return ("ScrollView", nil)
            }
            return (nil, nil)
        }
    }
}

#elseif canImport(AppKit)

/// AppKit-based introspection bridge. Walks the NSView hierarchy and extracts layout metadata.
struct ViewHierarchyIntrospector: NSViewRepresentable {
    let state: BlueprintState

    func makeNSView(context: Context) -> IntrospectionAnchorView {
        let view = IntrospectionAnchorView()
        view.state = state
        return view
    }

    func updateNSView(_ nsView: IntrospectionAnchorView, context: Context) {
        nsView.state = state
        DispatchQueue.main.async {
            nsView.performIntrospection()
        }
    }

    class IntrospectionAnchorView: NSView {
        var state: BlueprintState?

        override var isFlipped: Bool { true }

        func performIntrospection() {
            guard let state, state.isActive else { return }
            guard let root = findHostingViewRoot() else {
                state.introspectedViews = [
                    IntrospectedViewInfo(
                        frame: CGRect(origin: .zero, size: state.rootFrame.size),
                        className: "RootView",
                        contentInsets: .init(),
                        depth: 0
                    )
                ]
                return
            }

            var collected: [IntrospectedViewInfo] = []
            walkHierarchy(view: root, rootView: root, depth: 0, collected: &collected)
            state.introspectedViews = collected
        }

        private func findHostingViewRoot() -> NSView? {
            var candidate: NSView? = self
            while let v = candidate {
                let name = String(describing: type(of: v))
                if name.contains("HostingView") || name.contains("_NSHostingView") {
                    return v
                }
                candidate = v.superview
            }
            return self.window?.contentView
        }

        private func walkHierarchy(view: NSView, rootView: NSView, depth: Int, collected: inout [IntrospectedViewInfo]) {
            guard !view.isHidden else { return }
            guard view.bounds.width > 1, view.bounds.height > 1 else { return }
            guard depth < 12 else { return }

            // AppKit uses flipped coordinates when isFlipped is true on the root.
            // Convert to the root view's coordinate space.
            let frameInRoot: CGRect
            if rootView.isFlipped {
                frameInRoot = view.convert(view.bounds, to: rootView)
            } else {
                // Convert and flip Y since SwiftUI overlays expect top-left origin.
                let raw = view.convert(view.bounds, to: rootView)
                frameInRoot = CGRect(
                    x: raw.origin.x,
                    y: rootView.bounds.height - raw.origin.y - raw.height,
                    width: raw.width,
                    height: raw.height
                )
            }

            let contentInsets = estimateInsets(for: view)
            let className = String(describing: type(of: view))
            let (containerType, alignment) = classifyContainer(className)

            let skipPrefixes = ["NSTitlebarContainerView", "NSThemeFrame", "NSTitlebarView", "_NSToolbarView"]
            if skipPrefixes.contains(where: { className.hasPrefix($0) }) { return }

            collected.append(IntrospectedViewInfo(
                frame: frameInRoot,
                className: className,
                contentInsets: contentInsets,
                containerType: containerType,
                alignment: alignment,
                depth: depth
            ))

            // Calculate spacing between consecutive visible subviews.
            let visibleSubviews = view.subviews.filter { !$0.isHidden && $0.bounds.width > 1 && $0.bounds.height > 1 }
            let startIndex = collected.count
            for subview in view.subviews {
                walkHierarchy(view: subview, rootView: rootView, depth: depth + 1, collected: &collected)
            }
            // After walking, patch spacing for the direct children we just added.
            if visibleSubviews.count >= 2 {
                let frames: [CGRect] = visibleSubviews.map { sv in
                    if rootView.isFlipped {
                        return sv.convert(sv.bounds, to: rootView)
                    } else {
                        let raw = sv.convert(sv.bounds, to: rootView)
                        return CGRect(
                            x: raw.origin.x,
                            y: rootView.bounds.height - raw.origin.y - raw.height,
                            width: raw.width,
                            height: raw.height
                        )
                    }
                }
                let xSpread = (frames.map(\.minX).max() ?? 0) - (frames.map(\.minX).min() ?? 0)
                let ySpread = (frames.map(\.minY).max() ?? 0) - (frames.map(\.minY).min() ?? 0)
                let isHorizontal = xSpread > ySpread

                let sortedFrames: [(Int, CGRect)] = frames.enumerated().map { ($0.offset, $0.element) }
                    .sorted { a, b in
                        isHorizontal ? a.1.minX < b.1.minX : a.1.minY < b.1.minY
                    }

                for i in 0 ..< sortedFrames.count - 1 {
                    let gap: CGFloat
                    if isHorizontal {
                        gap = sortedFrames[i + 1].1.minX - sortedFrames[i].1.maxX
                    } else {
                        gap = sortedFrames[i + 1].1.minY - sortedFrames[i].1.maxY
                    }
                    if gap > 0.5 {
                        let targetFrame = sortedFrames[i].1
                        if let matchIdx = collected[startIndex...].firstIndex(where: { $0.depth == depth + 1 && $0.frame.origin.x == targetFrame.origin.x && $0.frame.origin.y == targetFrame.origin.y }) {
                            collected[matchIdx].spacing = gap
                        }
                    }
                }
            }
        }

        private func estimateInsets(for view: NSView) -> EdgeInsets {
            guard !view.subviews.isEmpty else { return EdgeInsets() }
            let bounds = view.bounds
            var childUnion: CGRect = .null
            for sub in view.subviews where !sub.isHidden {
                childUnion = childUnion.union(sub.frame)
            }
            guard !childUnion.isNull, childUnion.width > 1, childUnion.height > 1 else {
                return EdgeInsets()
            }
            // Account for possible flipped vs unflipped coordinate mismatch.
            if view.isFlipped {
                return EdgeInsets(
                    top: max(0, childUnion.minY - bounds.minY),
                    leading: max(0, childUnion.minX - bounds.minX),
                    bottom: max(0, bounds.maxY - childUnion.maxY),
                    trailing: max(0, bounds.maxX - childUnion.maxX)
                )
            } else {
                return EdgeInsets(
                    top: max(0, bounds.maxY - childUnion.maxY),
                    leading: max(0, childUnion.minX - bounds.minX),
                    bottom: max(0, childUnion.minY - bounds.minY),
                    trailing: max(0, bounds.maxX - childUnion.maxX)
                )
            }
        }

        private func classifyContainer(_ className: String) -> (String?, String?) {
            let lower = className.lowercased()
            if lower.contains("vstack") || lower.contains("_vstacklayout") {
                return ("VStack", "center")
            } else if lower.contains("hstack") || lower.contains("_hstacklayout") {
                return ("HStack", "center")
            } else if lower.contains("zstack") || lower.contains("_zstacklayout") {
                return ("ZStack", "center")
            } else if lower.contains("lazyvgrid") {
                return ("LazyVGrid", nil)
            } else if lower.contains("lazyhgrid") {
                return ("LazyHGrid", nil)
            } else if lower.contains("scrollview") {
                return ("ScrollView", nil)
            }
            return (nil, nil)
        }
    }
}

#endif

// MARK: - Shake Gesture Support (iOS)

#if os(iOS)

/// A custom UIWindow subclass isn't feasible from SwiftUI alone, so we use a ViewModifier
/// that embeds a hidden UIKit responder to catch motion events.
struct ShakeDetector: UIViewControllerRepresentable {
    let onShake: () -> Void

    func makeUIViewController(context: Context) -> ShakeDetectingViewController {
        let vc = ShakeDetectingViewController()
        vc.onShake = onShake
        return vc
    }

    func updateUIViewController(_ uiViewController: ShakeDetectingViewController, context: Context) {
        uiViewController.onShake = onShake
    }

    class ShakeDetectingViewController: UIViewController {
        var onShake: (() -> Void)?

        override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
            if motion == .motionShake {
                onShake?()
            }
        }

        override var canBecomeFirstResponder: Bool { true }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becomeFirstResponder()
        }
    }
}

extension View {
    /// Adds a shake gesture handler on iOS.
    func onShake(perform action: @escaping () -> Void) -> some View {
        self.background(
            ShakeDetector(onShake: action)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        )
    }
}

#endif

// MARK: - Environment Key

extension EnvironmentValues {
    @Entry var blueprintState: BlueprintState? = nil
}

extension View {
    func environment(_ state: BlueprintState) -> some View {
        self.environment(\.blueprintState, state)
    }
}

// MARK: - Magenta Color Convenience

extension Color {
    /// A vivid magenta matching the web blueprint tool's dimension color.
    static let magenta = Color(red: 0.85, green: 0.15, blue: 0.85)
}

// MARK: - Preview

#if DEBUG
#Preview("Blueprint Demo") {
    VStack(spacing: 20) {
        Text("Hello, Blueprint!")
            .font(.largeTitle)
            .padding()
            .background(Color.green.opacity(0.2))
            .cornerRadius(12)

        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.4))
                .frame(width: 80, height: 80)

            VStack(alignment: .leading, spacing: 8) {
                Text("Title")
                    .font(.headline)
                Text("Subtitle text here")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding()
            .background(Color.blue.opacity(0.1))
            .cornerRadius(8)
        }

        Button("Sample Button") {}
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 32)
    }
    .padding(24)
    .blueprint()
}
#endif
