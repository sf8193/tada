import SwiftUI

struct EmailView: View {
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Email")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 20)

                Spacer()

                VStack(spacing: 16) {
                    Image(systemName: "envelope")
                        .font(.system(size: 40))
                        .foregroundColor(.gray.opacity(0.5))

                    Text("Gmail integration\ncoming soon")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)

                    Text("Auto-scan your inbox and\ncreate tasks from emails")
                        .font(.caption)
                        .foregroundColor(.gray.opacity(0.6))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)

                Spacer()
            }
        }
    }
}
