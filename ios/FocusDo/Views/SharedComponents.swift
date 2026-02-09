import SwiftUI

// MARK: - Option Row (label + horizontal button row)

struct OptionRow<Content: View>: View {
    let label: String
    let content: Content

    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.gray)
                .frame(width: 70, alignment: .leading)
            content
        }
    }
}

// MARK: - Option Button (selectable pill)

struct OptionButton: View {
    let label: String
    let selected: Bool
    var selectedColor: Color = .white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption)
                .fontWeight(selected ? .bold : .regular)
                .foregroundColor(selected ? .black : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(selected ? selectedColor : Color.white.opacity(0.1))
                .cornerRadius(10)
        }
    }
}

// MARK: - Async Button (loading state button)

struct AsyncButton: View {
    let title: String
    let isLoading: Bool
    let disabled: Bool
    let action: () -> Void

    init(_ title: String, isLoading: Bool = false, disabled: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.isLoading = isLoading
        self.disabled = disabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    HStack(spacing: 10) {
                        ProgressView().tint(.black)
                        Text(title)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.black)
                    }
                } else {
                    Text(title)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.black)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(disabled ? Color.gray : Color.white)
            .cornerRadius(16)
        }
        .disabled(disabled || isLoading)
    }
}

// MARK: - Styled Text Field

struct StyledField: View {
    let placeholder: String
    @Binding var text: String
    var font: Font = .title3

    var body: some View {
        TextField(placeholder, text: $text)
            .font(font)
            .foregroundColor(.white)
            .padding(14)
            .background(Color.white.opacity(0.1))
            .cornerRadius(12)
    }
}
