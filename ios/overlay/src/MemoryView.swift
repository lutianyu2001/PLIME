// The memory each keyboard uses, its peak and iOS's limit, from what common/MemoryStats.swift writes.
import FcitxIpc
import SwiftUI
import SwiftUtil

private func megabytes(_ bytes: UInt64) -> String {
  "\(Int((Double(bytes) / 1_048_576).rounded())) MB"
}

struct MemoryView: View {
  private struct Row: Identifiable {
    let id: String
    let name: String
    let summary: MemorySummary?
  }

  @State private var rows = [Row]()

  private func load() {
    rows = listKeyboardInfo().map {
      Row(id: $0.id, name: $0.displayName, summary: MemorySummary.read($0.id))
    }
  }

  var body: some View {
    List(rows) { row in
      Section(header: Text(verbatim: row.name)) {
        if let summary = row.summary {
          LabeledContent("Current", value: megabytes(summary.current))
          LabeledContent("Peak", value: megabytes(summary.peak))
          LabeledContent("Limit", value: summary.limit.map(megabytes) ?? "–")
        } else {
          Text("No data")
        }
      }
    }
    .navigationTitle(NSLocalizedString("Memory", comment: ""))
    .refreshable { load() }
    .onAppear { load() }
  }
}
