import AVFAudio
import UIKit

@MainActor
final class DishServingFeedback {
    static let shared = DishServingFeedback()
    private var player: AVAudioPlayer?

    func prepare() {
        guard player == nil else { return }
        guard let url = Bundle.main.url(forResource: "dish-landing", withExtension: "wav") else {
            assertionFailure("Missing dish-landing.wav")
            return
        }
        do {
            // Ambient audio respects silent mode and mixes with the user's music.
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = 0.55
            player?.prepareToPlay()
        } catch {
            print("Unable to prepare dish landing sound: \(error)")
        }
    }

    func play() {
        prepare()
        player?.currentTime = 0
        player?.play()
    }

    static func animate(on plate: UIView, photo: UIView, reduceMotion: Bool) {
        let halo = UIView(frame: plate.bounds.insetBy(dx: -3, dy: -3))
        halo.isUserInteractionEnabled = false
        halo.accessibilityElementsHidden = true
        halo.layer.cornerRadius = halo.bounds.width / 2
        halo.layer.borderWidth = 2
        halo.layer.borderColor = UIColor.systemOrange.withAlphaComponent(0.5).cgColor
        halo.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.08)
        plate.insertSubview(halo, at: 0)
        UIView.animate(withDuration: reduceMotion ? 0.25 : 0.55, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            halo.alpha = 0
            if !reduceMotion { halo.transform = CGAffineTransform(scaleX: 1.65, y: 1.65) }
        } completion: { _ in halo.removeFromSuperview() }
        guard !reduceMotion else { return }
        let bounce = CAKeyframeAnimation(keyPath: "transform.scale")
        bounce.values = [1, 0.94, 1.055, 1]
        bounce.keyTimes = [0, 0.2, 0.55, 1]
        bounce.duration = 0.42
        bounce.calculationMode = .cubic
        photo.layer.add(bounce, forKey: "dish.landing")
    }
}
