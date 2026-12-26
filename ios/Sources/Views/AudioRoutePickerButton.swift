import AVKit
import SwiftUI
import UIKit

/// The system audio-route picker: built-in speaker, wired/Bluetooth
/// headphones and AirPlay destinations, with the current route ticked.
struct AudioRoutePickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.backgroundColor = .clear
        picker.prioritizesVideoDevices = false
        picker.tintColor = UIColor(white: 0.86, alpha: 1)
        picker.activeTintColor = UIColor(red: 0.79, green: 0.64, blue: 1.0, alpha: 1)
        picker.accessibilityLabel = "Audio output"
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
