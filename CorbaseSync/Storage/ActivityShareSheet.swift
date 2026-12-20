import SwiftUI
import UIKit

struct ActivityShareSheet: UIViewControllerRepresentable {
    let fileURL: URL
    let onComplete: (Bool, String?) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        vc.completionWithItemsHandler = { activityType, completed, _, _ in
            let label = activityType?.rawValue
                .components(separatedBy: ".")
                .last
            onComplete(completed, label)
        }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
