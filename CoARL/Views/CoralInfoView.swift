import SwiftUI

struct CoralInfoView: View {
    let displayName: String
    let funFact: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(displayName)
                .font(.system(size: 50, weight: .bold))
                .fontWeight(.bold)
                .foregroundStyle(.white)
            Text(funFact)
                .font(.system(size: 30))
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
        }
        .frame(maxWidth: 500, maxHeight: 300)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(.ultraThinMaterial)
        .cornerRadius(12)
    }
}
