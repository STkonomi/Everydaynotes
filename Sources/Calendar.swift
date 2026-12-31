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
  @State var previewImages = [NoteImageRef]()

  func select(_ date: String) {
    selected = date
    let raw = date == b.day ? b.body : read(b.file(date))
    previewImages = NoteAssets.extract(from: raw, root: b.root)
    let cleaned = NoteAssets.plainPreview(raw).text
    preview = String(cleaned.prefix(1200))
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
      by: { $0.dueDay }
    )

    VStack(alignment: .leading, spacing: 11) {
      HStack(spacing: 6) {
        Text(cn("yyyy 年 M 月", month))
          .font(.system(size: 16, weight: .semibold, design: .serif))
        Spacer()
        Button("今天") {
          month = Date()
          select(b.day)
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(rust)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(PaperPalette.rustSoft, in: Capsule())
        PaperIconButton(systemName: "chevron.left", size: 24, iconSize: 11, helpText: "上个月") {
          move(-1)
        }
        PaperIconButton(systemName: "chevron.right", size: 24, iconSize: 11, helpText: "下个月") {
          move(1)
        }
      }

      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 4) {
        ForEach(Array(["一", "二", "三", "四", "五", "六", "日"].enumerated()), id: \.offset) { idx, label in
          Text(label)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(idx >= 5 ? rust.opacity(0.75) : PaperPalette.inkFaint)
            .padding(.bottom, 2)
        }
        ForEach(0..<42, id: \.self) { idx in
          let n = idx - m.offset + 1
          if n > 0 && n <= m.count {
            let day = prefix + String(format: "%02d", n)
            let isSelected = selected == day
            let isToday = day == b.day
            Button {
              select(day)
            } label: {
              VStack(spacing: 2) {
                Text(String(n))
                  .font(.system(size: 12.5, weight: isToday || isSelected ? .semibold : .regular, design: .rounded))
                  .foregroundStyle(
                    isSelected ? .white : (idx % 7 >= 5 ? rust : ink)
                  )
                  .frame(width: 26, height: 26)
                  .background(
                    Circle().fill(isSelected ? ink : (isToday ? PaperPalette.rustSoft : Color.clear))
                  )
                  .overlay(
                    Circle().stroke(isToday && !isSelected ? rust.opacity(0.6) : Color.clear, lineWidth: 1.2)
                  )
                HStack(spacing: 3) {
                  if notes.contains(day) { Circle().fill(PaperPalette.sage) }
                  if due[day] != nil { Circle().fill(rust) }
                }
                .frame(height: 4)
              }
              .frame(maxWidth: .infinity)
              .contentShape(Rectangle())
            }
            .accessibilityLabel(day)
          } else {
            Color.clear.frame(height: 32)
          }
        }
      }

      HStack(spacing: 8) {
        HStack(spacing: 4) {
          Circle().fill(PaperPalette.sage).frame(width: 5, height: 5)
          Text("随记")
        }
        HStack(spacing: 4) {
          Circle().fill(rust).frame(width: 5, height: 5)
          Text("待办截止")
        }
        Spacer()
        Text("北京时间")
      }
      .font(.system(size: 10.5))
      .foregroundStyle(PaperPalette.inkFaint)

      VStack(alignment: .leading, spacing: 7) {
        HStack(spacing: 6) {
          Text(selected)
            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
          if !previewImages.isEmpty {
            PaperBadge(
              text: "\(previewImages.count) 图",
              foreground: PaperPalette.sage,
              background: PaperPalette.sageSoft,
              icon: "photo"
            )
          }
          Spacer()
          if notes.contains(selected) {
            Button("打开原文") { NSWorkspace.shared.open(b.file(selected)) }
              .font(.system(size: 11.5, weight: .medium))
              .foregroundStyle(rust)
          }
        }

        ScrollView {
          VStack(alignment: .leading, spacing: 6) {
            if let tasks = due[selected], !tasks.isEmpty {
              ForEach(tasks) { e in
                HStack(spacing: 5) {
                  Circle().fill(rust).frame(width: 5, height: 5)
                  Text(e.text)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(rust)
                    .lineLimit(1)
                  Spacer(minLength: 4)
                  let time = String((e.due ?? "").dropFirst(10)).trimmingCharacters(in: .whitespaces)
                  if !time.isEmpty {
                    Text(time)
                      .font(.system(size: 10.5, design: .monospaced))
                      .foregroundStyle(rust.opacity(0.8))
                  }
                }
              }
            }
            if !previewImages.isEmpty {
              HStack(spacing: 5) {
                ForEach(previewImages.prefix(4)) { ref in
                  if let img = NoteAssets.thumbnail(for: ref.url, maxPixel: 120) {
                    Image(nsImage: img)
                      .resizable()
                      .scaledToFill()
                      .frame(width: 44, height: 34)
                      .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                      .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                          .stroke(PaperPalette.line, lineWidth: 0.8)
                      )
                  }
                }
                if previewImages.count > 4 {
                  Text("+\(previewImages.count - 4)")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(PaperPalette.inkMuted)
                }
              }
            }
            if preview.isEmpty && previewImages.isEmpty {
              Text("这一天还没有记录")
                .font(.system(size: 12))
                .foregroundStyle(PaperPalette.inkFaint)
            } else if !preview.isEmpty {
              Text(preview)
                .font(.system(size: 12))
                .foregroundStyle(ink.opacity(0.88))
                .lineSpacing(3)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 82)
      }
      .paperCard(radius: 10, padding: 10, solid: true)
    }
    .paperPopover(width: 326, padding: 16)
    .onAppear {
      notes = Set(b.dates())
      select(b.day)
    }
  }
}
