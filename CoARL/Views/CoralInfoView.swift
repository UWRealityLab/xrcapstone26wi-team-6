import SwiftUI

struct CoralInfoView: View {
    let infoText: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(infoText)
                .font(.title)
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: 400)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }
}
