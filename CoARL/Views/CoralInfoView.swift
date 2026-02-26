import SwiftUI

struct CoralInfoView: View {
    let modelName: String

    var body: some View {
        VStack(spacing: 8) {
            Text(modelName)
                .font(.extraLargeTitle)
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }
}
