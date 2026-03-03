import SwiftUI

struct CoralInfoView: View {
    let displayName: String
    let funFact: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(displayName)
                .font(.title)
                .fontWeight(.bold)
                .foregroundStyle(.white)
            Text(funFact)
                .font(.body)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.leading)
        }
        .frame(maxWidth: 400)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }
}
