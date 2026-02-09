import SwiftUI

struct TaskFormFields: View {
    @Binding var title: String
    @Binding var notes: String
    @Binding var priority: Int
    @Binding var deadline: Date?
    @Binding var deadlineChoice: String
    @Binding var showDatePicker: Bool
    @Binding var recurrence: String

    var titlePlaceholder: String = "What needs doing?"

    var body: some View {
        VStack(spacing: 16) {
            StyledField(placeholder: titlePlaceholder, text: $title)

            StyledField(placeholder: "Notes (optional)", text: $notes, font: .subheadline)

            // Priority
            OptionRow("Priority") {
                ForEach([
                    (1, "Urgent", Color.red),
                    (2, "High", Color.orange),
                    (3, "Medium", Color.white.opacity(0.6)),
                    (4, "Low", Color.gray)
                ], id: \.0) { p, label, color in
                    OptionButton(label: label, selected: priority == p, selectedColor: color) {
                        priority = p
                    }
                }
            }

            // Recurrence
            OptionRow("Repeat") {
                ForEach(["", "daily", "weekly", "monthly"], id: \.self) { option in
                    OptionButton(label: option.isEmpty ? "None" : option.capitalized, selected: recurrence == option) {
                        recurrence = option
                    }
                }
            }

            // Deadline
            OptionRow("Deadline") {
                ForEach(["", "today", "tomorrow", "pick"], id: \.self) { option in
                    OptionButton(label: Self.deadlineLabel(option), selected: deadlineChoice == option) {
                        deadlineChoice = option
                        if option == "today" {
                            deadline = Date()
                            showDatePicker = false
                        } else if option == "tomorrow" {
                            deadline = Calendar.current.date(byAdding: .day, value: 1, to: Date())
                            showDatePicker = false
                        } else if option == "pick" {
                            showDatePicker = true
                            deadline = deadline ?? Date()
                        } else {
                            deadline = nil
                            showDatePicker = false
                        }
                    }
                }
            }

            if showDatePicker {
                DatePicker("Due", selection: Binding(
                    get: { deadline ?? Date() },
                    set: { deadline = $0 }
                ), in: Date()..., displayedComponents: [.date])
                .datePickerStyle(.compact)
                .colorScheme(.dark)
            }
        }
    }

    static func deadlineLabel(_ option: String) -> String {
        switch option {
        case "today": return "Today"
        case "tomorrow": return "Tomorrow"
        case "pick": return "Pick"
        default: return "None"
        }
    }
}
