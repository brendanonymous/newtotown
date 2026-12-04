import SwiftUI

struct PilotOverviewView: View {
    @Environment(\.brandTheme) private var theme
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("A familiar face.\nA new friend.")
                    .font(.system(.largeTitle, design: .serif))

                Text(
                    "We’re building a place for men in Scottsdale to find platonic friendship, one real-world plan at a time."
                )
                .foregroundStyle(theme.secondaryInk)

                detail(
                    "Show up as yourself", symbol: "person.crop.rectangle",
                    description:
                        "Share your job, a photo, and what you’d like to do. The pilot will include manual photo review."
                )
                detail(
                    "Find common ground", symbol: "checkmark",
                    description:
                        "Connect or pass. When you both connect, you’ll be able to start a conversation.")
                detail(
                    "Make a plan", symbol: "cup.and.saucer",
                    description:
                        "Coffee, a hike, or a beer in Old Town. Keep it simple, local, and strictly platonic."
                )

            }
            .padding(28)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(theme.ink)
        .brandedBackground()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BrandNavigationLogo() }
    }

    private func detail(_ title: String, symbol: String, description: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(title, systemImage: symbol)
                .font(.headline)
            Text(description)
                .foregroundStyle(theme.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
