import SwiftUI
import AppKit
import CoreImage.CIFilterBuiltins

/// QR-код сопряжения HomeKit. Для HAA: код 021-82-017, Setup ID «JOSE»
/// (тот же код, что в официальной инструкции HAA).
enum HomeKitQR {
    static let haaPayload = "X-HM://0013ZOARLJOSE"
}

struct QRCodeView: View {
    let text: String
    var size: CGFloat = 170

    var body: some View {
        if let img = QRCodeView.make(text) {
            Image(nsImage: img)
                .interpolation(.none)
                .resizable()
                .frame(width: size, height: size)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
        }
    }

    static func make(_ s: String) -> NSImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(s.utf8)
        f.correctionLevel = "M"
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)) else { return nil }
        let rep = NSCIImageRep(ciImage: out)
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return img
    }
}
