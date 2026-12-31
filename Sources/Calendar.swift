import SwiftUI

struct NoteMonth {
  static let calendar: Calendar = {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    return cal
  }()
  let first: Date
  let offset: Int
  let count: Int
  init(_ date: Date) {
    let cal = Self.calendar
    first = cal.dateInterval(of: .month, for: date)!.start
    offset = (cal.component(.weekday, from: first) + 5) % 7
    count = cal.range(of: .day, in: .month, for: first)!.count
  }
  func move(_ step: Int) -> Date {
    Self.calendar.date(byAdding: .month, value: step, to: first) ?? first
  }
}
struct NoteCalendar: View {
  @ObservedObject var b: Book
  @State var month = Date()
  @State var selected = cn("yyyy-MM-dd")
  @State var notes = Set<String>()
  @State var preview = ""
  func select(_ date: String) {
    selected = date
    preview = String(
      (date == b.day ? b.body : read(b.file(date))).trimmingCharacters(in: .whitespacesAndNewlines)
        .prefix(2000))
  }
  func move(_ step: Int) {
    month = NoteMonth(month).move(step)
    select(cn("yyyy-MM", month) == String(b.day.prefix(7)) ? b.day : cn("yyyy-MM-dd", month))
  }
  var body: some View {
    let m = NoteMonth(month)
    let prefix = cn("yyyy-MM", month) + "-"
    let due = Dictionary(
      grouping: b.ledger.tasks.filter { $0.done == nil && $0.dueDay.hasPrefix(prefix) },
      by: { $0.dueDay })
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text(cn("yyyy 年 M 月", month)).font(.system(size: 17, weight: .semibold, design: .serif))
        Spacer()
        Button("今天") {
          month = Date()
          select(b.day)
        }.foregroundStyle(rust)
        Button {
          move(-1)
        } label: {
          Image(systemName: "chevron.left").frame(width: 24, height: 26)
        }.help("上个月")
        Button {
          move(1)
        } label: {
          Image(systemName: "chevron.right").frame(width: 24, height: 26)
        }.help("下个月")
      }
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4)
      {
        ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) {
          Text($0).font(.caption).foregroundStyle(.secondary)
        }
        ForEach(0..<42, id: \.self) { idx in
          let n = idx - m.offset + 1
          if n > 0 && n <= m.count {
            let day = prefix + String(format: "%02d", n)
            Button {
              select(day)
            } label: {
              VStack(spacing: 2) {
                Text(String(n)).font(
                  .system(size: 13, weight: day == b.day ? .bold : .regular, design: .rounded)
                )
                .foregroundColor(selected == day ? .white : idx % 7 >= 5 ? rust : ink)
                .frame(width: 26, height: 26).background(
                  Circle().fill(selected == day ? ink : Color.clear)
                )
                .overlay(Circle().stroke(day == b.day ? rust : Color.clear, lineWidth: 1.4))
                HStack(spacing: 3) {
                  if notes.contains(day) { Circle().fill(ink) }
                  if due[day] != nil { Circle().fill(rust) }
                }.frame(height: 4)
              }.frame(maxWidth: .infinity).contentShape(Rectangle())
            }.accessibilityLabel(day)
          } else {
            Color.clear.frame(height: 32)
          }
        }
      }
      HStack(spacing: 5) {
        Circle().fill(ink).frame(width: 5, height: 5)
        Text("随记")
        Circle().fill(rust).frame(width: 5, height: 5).padding(.leading, 6)
        Text("待办截止")
        Spacer()
        Text("北京时间")
      }.font(.caption).foregroundStyle(.secondary)
      Divider()
      HStack {
        Text(selected).font(.callout.bold())
        Spacer()
        if notes.contains(selected) {
          Button("打开原文") { NSWorkspace.shared.open(b.file(selected)) }.foregroundStyle(rust)
        }
      }
      ScrollView {
        VStack(alignment: .leading, spacing: 5) {
          ForEach(due[selected] ?? []) { e in
            Text("○ " + e.text + "  " + String((e.due ?? "").dropFirst(10))).foregroundStyle(rust)
          }
          Text(preview.isEmpty ? "这一天还没有随记" : preview).textSelection(.enabled).fixedSize(
            horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: 76)
    }.buttonStyle(.plain).padding(16).frame(width: 320).background(
      Color(red: 1, green: 0.986, blue: 0.949)
    ).foregroundStyle(ink).environment(\.colorScheme, .light)
      .onAppear {
        notes = Set(b.dates())
        select(b.day)
      }
  }
}
