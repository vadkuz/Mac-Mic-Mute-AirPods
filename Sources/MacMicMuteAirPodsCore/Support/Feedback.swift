import AppKit

public enum Feedback {
    public static func playMute() {
        play("Tink")
    }

    public static func playUnmute() {
        play("Pop")
    }

    private static func play(_ name: String) {
        guard let sound = NSSound(named: NSSound.Name(name)) else {
            NSSound.beep()
            return
        }
        sound.stop()
        sound.play()
    }
}
