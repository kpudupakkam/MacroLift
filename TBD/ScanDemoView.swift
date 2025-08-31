import SwiftUI

struct ScanDemoView: View {
    @State private var isShowingScanner = false
    @State private var scannedCode: String?

    var body: some View {
        VStack(spacing: 24) {
            Button("Scan Barcode") {
                isShowingScanner = true
            }
            .font(.title2)
            .padding()
            .background(Color.blue.opacity(0.2))
            .cornerRadius(10)

            if let code = scannedCode {
                Text("Scanned Code: \(code)")
                    .font(.headline)
            }
        }
        .sheet(isPresented: $isShowingScanner) {
            BarcodeScannerView { code in
                scannedCode = code
                isShowingScanner = false
            }
        }
    }
}
