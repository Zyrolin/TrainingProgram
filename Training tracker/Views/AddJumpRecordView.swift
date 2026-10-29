import Foundation
import SwiftData
import SwiftUI

struct AddJumpRecordView: View {
    
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Query(sort: \JumpRecord.date, order: .reverse) var jumpRecords: [JumpRecord]
    
    @State private var heightInput: String = ""
    @State private var jumpTypeInput: JumpType = .squatJump
    @State private var jumpRecordToEdit: JumpRecord?
    
    var body: some View {
        NavigationStack {
            List {
                Section("Новий замір") {
                    Picker("Тип стрибка", selection: $jumpTypeInput) {
                        ForEach(JumpType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    
                    TextField("Висота (см)", text: $heightInput)
                        .keyboardType(.decimalPad)
                        .textFieldStyle(.roundedBorder)
                    
                    Button("Додати запис") {
                        saveJumpRecord()
                    }
                    .buttonStyle(.borderedProminent)
                }
                
                Section("Історія замірів") {
                    ForEach(jumpRecords) { jumpRecord in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(jumpRecord.date, format: .dateTime.day().month().year())
                                .font(.headline)
                            HStack {
                                Text(jumpRecord.type.rawValue)
                                Spacer()
                                Text("Висота: \(jumpRecord.height, specifier: "%.1f") см")
                            }
                        }
                        
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                            } label: {
                                Label("Видалити", systemImage: "trash")
                            }
                            
                            Button {
                            } label: {
                                Label("Змінити", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                    }
                }
            }
            .navigationTitle("Стрибки")
        }
    }
    private func saveJumpRecord(){
        let height = Double(heightInput) ?? 0.0
        let type = jumpTypeInput
        
        let jumpRecord = JumpRecord(id: UUID(), height: height, type: type)
        
        modelContext.insert(jumpRecord)
        
    }
}

#Preview {
    AddJumpRecordView()
        .modelContainer(for: [WorkoutRecord.self, Exercise.self, JumpRecord.self], inMemory: true)
}
