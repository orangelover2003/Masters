import SwiftUI
import SceneKit

/// Hosts the living world behind every screen.
struct WorldView: UIViewRepresentable {
    let world: WorldScene
    var onHit: (WorldScene.Hit) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WorldSCNView {
        let view = WorldSCNView(frame: .zero)
        view.scene = world.scene
        view.pointOfView = world.cameraNode
        view.antialiasingMode = .multisampling4X
        view.rendersContinuously = true
        view.isPlaying = true
        view.preferredFramesPerSecond = 60
        view.backgroundColor = UIColor(red: 0.03, green: 0.06, blue: 0.16, alpha: 1)
        view.allowsCameraControl = false
        view.isAccessibilityElement = false
        let w = world
        view.onLayout = { size in
            MainActor.assumeIsolated { w.viewSize = size }
        }
        world.view = view
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: WorldSCNView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject {
        var parent: WorldView
        init(_ parent: WorldView) { self.parent = parent }

        @MainActor @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view else { return }
            let point = gesture.location(in: view)
            if let hit = parent.world.hit(at: point) { parent.onHit(hit) }
        }
    }
}

final class WorldSCNView: SCNView {
    var onLayout: ((CGSize) -> Void)?
    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?(bounds.size)
    }
}
