import UIKit

/// Bir karede hayvanın duruşu (Android Pose.java)
final class Pose {
    var eye = 0, mouth = 0
    var look: CGFloat = 0, t: CGFloat = 0, tilt: CGFloat = 0, face: CGFloat = 0, walk: CGFloat = -1
    var lie = false, head = false, shadow = true
    init() {}
}
