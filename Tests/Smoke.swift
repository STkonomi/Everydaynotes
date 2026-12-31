import Foundation

@main @MainActor struct Test {
  static func main() throws {
    try checkAdapters()
    let leap = NoteMonth(parseDue("2024-02-29")!)
    precondition(leap.count == 29 && leap.offset == 3)
    let dec = NoteMonth(parseDue("2026-12-31")!)
    precondition(dec.offset == 1 && cn("yyyy-MM-dd", dec.move(1)) == "2027-01-01")
    precondition(NoteMonth(dec.move(1)).move(-1) == dec.first)
    let u = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: u) }
    let md = MarkdownReport.page("| A | B |\n|---|---|\n| **one** | two |")
    precondition(md.contains("<table>") && md.contains("<strong>one</strong>"))
    var layout = Layout()
    layout.area = 3
    layout.start = 0.2
    layout.end = 0.7
    precondition(abs(layout.region(500, 110).1 - 250) < 0.1)
    let b = Book(u)
    b.ai.mode = .local
    b.process(true)
    precondition(!b.busy && b.settingsOpen)
    b.settingsOpen = false
    b.refresh()
    precondition(b.lastWeather == .distantPast)
    b.lastWeather = .distantFuture
    let d = "2024-01-01"
    let x = Extract(
      report: "ok",
      tasks: [
        Action(
          title: "寄合同", quote: "a", due: "2027-01-01 17:00", when: "a", match: "",
          plan: ["准备", "交付"])
      ], memories: [Fact(text: "广州飞行计划原定七月", quote: "a", kind: "项目")])
    b.change { l in
      l.merge(x, d, "a")
      l.merge(x, d, "a")
      for i in 1...40 { l.insert("项目记录" + String(i), "2025-01-01", false) }
    }
    precondition(b.ledger.tasks.count == 1 && b.ledger.recall("飞行计划", b.day).contains("七月"))
    let c = Book(u)
    precondition(
      c.ledger.tasks[0].label("2026-12-31").hasPrefix("明天") && c.ledger.tasks[0].plan?.count == 2)
    precondition(parseDue("2027-02-29") == nil && parseDue("2027-04-31 06:00") == nil)
    var copy = c.ledger
    copy.tasks[0].locked = true
    copy.tasks[0].due = "2030-12-01"
    copy.merge(x, d, "a")
    precondition(copy.tasks[0].due == "2030-12-01")
    print("Dates, manual overrides, Markdown and crop OK")
    precondition(c.ledger.tasks.count == 1 && c.ledger.notes.count == 41)
    var pushed = 0
    c.notify = { _, _ in pushed += 1 }
    let date = ISO8601DateFormatter().date(from: c.day + "T01:00:00Z")!
    c.brief(date)
    c.brief(date)
    precondition(pushed == 1 && c.ledger.briefs[0].text.contains("跨天 1"))
    c.complete(c.ledger.tasks[0])
    c.change { $0.merge(x, d, "b") }
    c.brief(date.addingTimeInterval(9 * 3600))
    precondition(
      pushed == 2 && c.ledger.briefs[0].text.contains("待办 0") && c.ledger.tasks.count == 1)
    let e = Book(u)
    precondition(e.ledger.tasks.first?.done == c.day)
    e.day = cn("yyyy-MM-dd", date.addingTimeInterval(86400))
    e.notify = { _, _ in pushed += 1 }
    e.brief(date.addingTimeInterval(86400))
    precondition(pushed == 2)
    print("Recall, persistence, deduplication, morning/evening, completion, silent next day OK")
  }
}
