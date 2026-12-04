import AppKit
import QuartzCore

final class PanelAnimator {
    private static let openDuration: TimeInterval = 0.165
    private static let closeDuration: TimeInterval = 0.10
    private static let openTiming = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
    private static let closeTiming = CAMediaTimingFunction(name: .easeIn)

    private var generation: UInt64 = 0
    private var isAnimatingIn = false

    func cancelPending(on panel: NSPanel, layer: CALayer?) {
        generation &+= 1
        isAnimatingIn = false
        layer?.removeAllAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.transform = CATransform3DIdentity
        CATransaction.commit()
        panel.ignoresMouseEvents = false
        panel.alphaValue = 1
    }

    func snapOpenIfAnimating(on panel: NSPanel, layer: CALayer?) {
        guard isAnimatingIn else { return }
        cancelPending(on: panel, layer: layer)
    }

    func prepareForOpen(_ panel: NSPanel, layer: CALayer?, enabled: Bool, reduceMotion: Bool) {
        cancelPending(on: panel, layer: layer)
        guard enabled else { return }

        panel.alphaValue = 0
        if !reduceMotion, let layer {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.transform = Self.centeredTransform(scale: 0.96, bounds: layer.bounds)
            CATransaction.commit()
        }
    }

    func animateIn(
        _ panel: NSPanel,
        targetFrame: NSRect,
        layer: CALayer?,
        enabled: Bool,
        reduceMotion: Bool
    ) {
        guard enabled else {
            panel.alphaValue = 1
            return
        }

        let token = generation
        isAnimatingIn = true
        CATransaction.flush()

        // Defer by one runloop tick so WindowServer commits the initial alpha=0 state
        // instead of coalescing makeKeyAndOrderFront + alpha=1 into a single instant frame.
        DispatchQueue.main.async { [weak self, weak panel, weak layer] in
            guard let self, let panel, self.generation == token else { return }

            if !reduceMotion, let layer {
                let from = Self.centeredTransform(scale: 0.96, bounds: layer.bounds)
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                layer.transform = CATransform3DIdentity
                CATransaction.commit()

                let anim = CABasicAnimation(keyPath: "transform")
                anim.fromValue = NSValue(caTransform3D: from)
                anim.toValue = NSValue(caTransform3D: CATransform3DIdentity)
                anim.duration = Self.openDuration
                anim.timingFunction = Self.openTiming
                layer.add(anim, forKey: "halo.panel.in")
            }

            NSAnimationContext.runAnimationGroup { context in
                context.duration = reduceMotion ? 0.13 : Self.openDuration
                context.timingFunction = Self.openTiming
                panel.animator().alphaValue = 1
                if !reduceMotion {
                    panel.animator().setFrame(targetFrame, display: false)
                }
            } completionHandler: { [weak self, weak panel] in
                guard let self, self.generation == token else { return }
                self.isAnimatingIn = false
                panel?.alphaValue = 1
            }
        }
    }

    func animateOut(
        _ panel: NSPanel,
        layer: CALayer?,
        enabled: Bool,
        reduceMotion: Bool,
        completion: @escaping () -> Void
    ) {
        generation &+= 1
        isAnimatingIn = false
        let token = generation
        layer?.removeAllAnimations()

        guard enabled else {
            completion()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer?.transform = CATransform3DIdentity
            CATransaction.commit()
            panel.ignoresMouseEvents = false
            panel.alphaValue = 1
            return
        }

        panel.ignoresMouseEvents = true

        if !reduceMotion, let layer {
            let to = Self.centeredTransform(scale: 0.975, bounds: layer.bounds)
            let anim = CABasicAnimation(keyPath: "transform")
            anim.fromValue = NSValue(caTransform3D: CATransform3DIdentity)
            anim.toValue = NSValue(caTransform3D: to)
            anim.duration = Self.closeDuration
            anim.timingFunction = Self.closeTiming
            anim.fillMode = .forwards
            anim.isRemovedOnCompletion = false
            layer.add(anim, forKey: "halo.panel.out")
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = reduceMotion ? 0.08 : Self.closeDuration
            context.timingFunction = Self.closeTiming
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self, weak panel, weak layer] in
            guard let self, self.generation == token else { return }
            completion()
            layer?.removeAllAnimations()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer?.transform = CATransform3DIdentity
            CATransaction.commit()
            panel?.ignoresMouseEvents = false
            panel?.alphaValue = 1
        }
    }

    private static func centeredTransform(scale: CGFloat, bounds: CGRect) -> CATransform3D {
        let cx = bounds.midX
        let cy = bounds.midY
        var t = CATransform3DIdentity
        t = CATransform3DTranslate(t, cx, cy, 0)
        t = CATransform3DScale(t, scale, scale, 1)
        t = CATransform3DTranslate(t, -cx, -cy, 0)
        return t
    }
}
