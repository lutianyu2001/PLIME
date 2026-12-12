// The memory this process uses and what iOS leaves it, read while it runs and written to a file in the App Group, which
// the main app shows on its Memory page (src/MemoryView.swift). A keyboard can write there only with full access.
// Without an App Group the keyboard's file is in its own directory, and the app gets the summary when it syncs.
//
// memory/<name>.tsv (app, or the keyboard's name) has a header and one row a reading; a process that iOS killed is
// one whose rows stop without another event and are followed by another pid's:
//   time       ISO 8601, UTC
//   pid        the process
//   event      sample (every 2 s), or what happened: start, deploy-start, deploy-success, deploy-failure, warning, ...
//   footprint  bytes, TASK_VM_INFO's phys_footprint, what iOS judges the process by
//   peak       bytes, the highest footprint of this process so far (the kernel's own record, so between readings too)
//   available  bytes, os_proc_available_memory(): what is left before iOS kills the process; footprint + available is
//              the limit. 0 where there is none (the simulator).
import Foundation
import os

public struct MemoryReading {
  public let footprint: UInt64
  public let peak: UInt64
  public let available: UInt64
  public var limit: UInt64? { available == 0 ? nil : footprint + available }

  public static func now() -> MemoryReading? {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(
      MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
      $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    guard result == KERN_SUCCESS else { return nil }
    return MemoryReading(
      footprint: info.phys_footprint,
      peak: max(info.phys_footprint, UInt64(max(0, info.ledger_phys_footprint_peak))),
      available: UInt64(os_proc_available_memory()))
  }
}

private let memoryDirectory = appGroup.appendingPathComponent("memory")

public final class MemoryRecorder: @unchecked Sendable {
  public static let shared = MemoryRecorder()
  private static let interval = 2
  private static let maxFileSize: UInt64 = 1 << 20

  private let queue = DispatchQueue(label: "memory-stats", qos: .utility)
  private var file: FileHandle?
  private var timer: DispatchSourceTimer?
  private let formatter = ISO8601DateFormatter()

  public func start(_ name: String) {
    queue.sync {
      guard file == nil else { return }
      mkdirP(memoryDirectory.path)
      let url = memoryDirectory.appendingPathComponent("\(name).tsv")
      let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? UInt64
      if size == nil || size! > Self.maxFileSize {
        try? "time\tpid\tevent\tfootprint\tpeak\tavailable\n".write(
          to: url, atomically: true, encoding: .utf8)
      }
      guard let file = try? FileHandle(forWritingTo: url) else { return }
      _ = try? file.seekToEnd()
      self.file = file
      write("start")
      let timer = DispatchSource.makeTimerSource(queue: queue)
      timer.schedule(
        deadline: .now() + .seconds(Self.interval), repeating: .seconds(Self.interval))
      timer.setEventHandler { [weak self] in self?.write("sample") }
      timer.resume()
      self.timer = timer
    }
  }

  // Waits for the row to be written, so that it is there even when the next step gets the process killed.
  public func record(_ event: String) {
    queue.sync { write(event) }
  }

  private func write(_ event: String) {
    guard let file, let reading = MemoryReading.now() else { return }
    let row =
      "\(formatter.string(from: Date()))\t\(getpid())\t\(event)\t\(reading.footprint)\t\(reading.peak)\t\(reading.available)\n"
    try? file.write(contentsOf: Data(row.utf8))
  }
}

public struct MemorySummary {
  public let current: UInt64
  public let peak: UInt64
  public let limit: UInt64?

  public init(current: UInt64, peak: UInt64, limit: UInt64?) {
    self.current = current
    self.peak = peak
    self.limit = limit
  }

  // The last reading of the keyboard, and the highest peak of every process in its file.
  public static func read(_ name: String) -> MemorySummary? {
    let url = memoryDirectory.appendingPathComponent("\(name).tsv")
    guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
    let rows = text.split(separator: "\n").dropFirst().compactMap { line -> MemoryReading? in
      let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
      guard fields.count == 6, let footprint = UInt64(fields[3]), let peak = UInt64(fields[4]),
        let available = UInt64(fields[5])
      else { return nil }
      return MemoryReading(footprint: footprint, peak: peak, available: available)
    }
    guard let last = rows.last else { return nil }
    return MemorySummary(
      current: last.footprint, peak: rows.map(\.peak).max()!, limit: last.limit)
  }

  // For the app without an App Group, from what the keyboard sends while its configuration is synced.
  public func write(_ name: String) {
    mkdirP(memoryDirectory.path)
    let available = limit.map { $0 > current ? $0 - current : 0 } ?? 0
    let row = "\t0\tsync\t\(current)\t\(peak)\t\(available)\n"
    try? "time\tpid\tevent\tfootprint\tpeak\tavailable\n\(row)".write(
      to: memoryDirectory.appendingPathComponent("\(name).tsv"), atomically: true, encoding: .utf8)
  }
}
