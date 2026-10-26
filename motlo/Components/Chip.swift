import SwiftUI

struct Chip: View {
    let title: Text
    /// The chosen one: inverted.
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            title
                .lineLimit(1)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? Color(.systemBackground) : .primary)
                .padding(.horizontal, 13)
                .frame(height: 34)
                .background(isSelected ? Color.primary : Color.surface, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
