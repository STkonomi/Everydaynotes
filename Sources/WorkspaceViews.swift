import AppKit
import SwiftUI

// MARK: - Quick Settings Popover (replaces native ··· menu)

struct QuickSettingsPopover: View {
  @ObservedObject var b: Book
  @Binding var isPresented: Bool

  var body: some View {
    let bg = b.photos.settings
    VStack(alignment: .leading, spacing: 12) {
      // AI Assistant card
      Button {
        isPresented = false
        b.settingsOpen = true
      } label: {
        HStack(spacing: 9) {
          Circle()
            .fill(statusColor)
            .frame(width: 8, height: 8)
          VStack(alignment: .leading, spacing: 1) {
            Text(b.ai.label)
              .font(.system(size: 13, weight: .semibold))
            Text(b.ai.mode == .local ? "纯本地 · 点击连接模型" : (b.issue.isEmpty ? (b.health.isEmpty ? "点击调整配置" : b.health) : "连接异常 · 点击检查"))
              .font(.system(size: 11))
              .foregroundStyle(b.issue.isEmpty ? PaperPalette.inkMuted : PaperPalette.danger)
              .lineLimit(1)
          }
          Spacer()
          Image(systemName: "chevron.right")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(PaperPalette.inkFaint)
        }
        .paperCard(radius: 10, padding: 10, solid: true)
      }
      .buttonStyle(.plain)

      // Toggles section
      VStack(spacing: 8) {
        HStack {
          Label("停笔自动整理", systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90")
            .font(.system(size: 12.5))
          Spacer()
          Toggle(
            "",
            isOn: Binding(
              get: { b.auto },
              set: { on in
                if !on {
                  b.auto = false
                } else {
                  isPresented = false
                  b.settingsOpen = true
                }
              }
            )
          )
          .labelsHidden()
          .toggleStyle(.switch)
          .controlSize(.small)
          .disabled(b.ai.mode == .local)
        }
        PaperDivider()
        HStack {
          Label("夜间与唤醒主动准备", systemImage: "moon.stars")
            .font(.system(size: 12.5))
          Spacer()
          Toggle("", isOn: $b.proactiveEnabled)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
            .disabled(b.ai.mode == .local)
        }
        PaperDivider()
        HStack {
          Label("早晚汇报 · 09 / 18 时", systemImage: "bell")
            .font(.system(size: 12.5))
          Spacer()
          Toggle("", isOn: $b.alerts)
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }
      }
      .paperCard(radius: 10, padding: 11, solid: true)

      // Proactive hub shortcut
      let pendingReady = b.proactive.readyJobs.count + b.proactive.activeNudges.count
      Button {
        isPresented = false
        b.proactiveDrawerOpen = true
      } label: {
        HStack(spacing: 8) {
          Image(systemName: "tray.full")
            .font(.system(size: 12.5))
            .foregroundStyle(pendingReady > 0 ? rust : PaperPalette.inkMuted)
          Text("主动进展 · 调研 / 初稿 / 跟进")
            .font(.system(size: 12, weight: .medium))
          Spacer()
          if pendingReady > 0 {
            PaperBadge(text: "\(pendingReady)", foreground: rust, background: PaperPalette.rustSoft)
          }
          Image(systemName: "chevron.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(PaperPalette.inkFaint)
        }
        .paperCard(radius: 10, padding: 10, solid: true)
      }
      .buttonStyle(.plain)

      // Background section
      VStack(alignment: .leading, spacing: 8) {
        HStack {
          Text("纸面背景")
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(PaperPalette.inkMuted)
          Spacer()
          if b.photo != nil {
            Button("调整取景") {
              isPresented = false
              DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { b.adjust() }
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(rust)
          }
        }
        HStack(spacing: 6) {
          bgChoice("山景", active: bg.mode == "default") { b.setMode("default") }
          bgChoice("单图", active: bg.mode == "fixed") {
            if bg.fixed != nil { b.setMode("fixed") } else {
              isPresented = false
              b.choosePhotos(false)
            }
          }
          bgChoice(
            bg.album.isEmpty ? "轮换" : "轮换(\(bg.album.count))",
            active: bg.mode == "daily"
          ) {
            if !bg.album.isEmpty { b.setMode("daily") } else {
              isPresented = false
              b.choosePhotos(true)
            }
          }
        }
        HStack(spacing: 6) {
          PaperSecondaryButton(title: bg.fixed == nil ? "选单图…" : "换单图…") {
            isPresented = false
            b.choosePhotos(false)
          }
          PaperSecondaryButton(title: bg.album.isEmpty ? "导入轮换…" : "添加轮换…") {
            isPresented = false
            b.choosePhotos(true, !bg.album.isEmpty)
          }
          if !bg.album.isEmpty {
            PaperSecondaryButton(title: "重选") {
              isPresented = false
              b.choosePhotos(true, false)
            }
          }
        }
      }
      .disabled(b.loadingPhoto)
      .paperCard(radius: 10, padding: 11, solid: true)

      // Quick actions
      HStack(spacing: 7) {
        quickAction("归档目录", icon: "folder") {
          isPresented = false
          NSWorkspace.shared.open(b.root)
        }
        quickAction("整理文件", icon: "doc.text") {
          isPresented = false
          NSWorkspace.shared.open(b.reports)
        }
        quickAction("立即汇报", icon: "text.badge.checkmark") {
          isPresented = false
          b.brief(Date(), manual: true)
        }
      }

      PaperDivider()

      HStack {
        Text("\(b.hotkey) 显隐 · Esc 收起 · ⌘P 置顶")
          .font(.system(size: 10.5))
          .foregroundStyle(PaperPalette.inkFaint)
          .lineLimit(1)
        Spacer()
        Button("隐藏") {
          isPresented = false
          NSApp.keyWindow?.orderOut(nil)
        }
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(PaperPalette.inkMuted)
        Text("·").foregroundStyle(PaperPalette.inkFaint)
        Button("退出") { NSApp.terminate(nil) }
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(PaperPalette.danger)
      }
    }
    .paperPopover(width: 286, padding: 14)
  }

  private var statusColor: Color {
    if !b.issue.isEmpty { return PaperPalette.danger }
    if b.busy { return PaperPalette.amber }
    if b.ai.mode == .local { return PaperPalette.inkFaint }
    return b.health.contains("成功") || b.health.contains("通过") || b.health.contains("已登录")
      ? PaperPalette.sage : PaperPalette.inkMuted
  }

  private func bgChoice(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(title)
        .font(.system(size: 11.5, weight: active ? .semibold : .medium))
        .foregroundStyle(active ? .white : ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5.5)
        .background(
          active ? ink : PaperPalette.well,
          in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
    }
    .buttonStyle(.plain)
  }

  private func quickAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      VStack(spacing: 4) {
        Image(systemName: icon)
          .font(.system(size: 12.5))
          .foregroundStyle(ink.opacity(0.8))
        Text(title)
          .font(.system(size: 10.5, weight: .medium))
          .foregroundStyle(PaperPalette.inkMuted)
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, 7)
      .background(PaperPalette.cardSolid, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .stroke(PaperPalette.line, lineWidth: 1)
      )
    }
    .buttonStyle(.plain)
  }
}

// MARK: - Compact Deadline Formatting

private func shortDueLabel(_ e: Entry, today: String) -> (text: String, urgent: Bool, empty: Bool) {
  if let due = e.due {
    let dayPart = String(due.prefix(10))
    let timePart = due.count > 10 ? " " + String(due.dropFirst(11)) : ""
    let tomorrow = parseDue(today).map { cn("yyyy-MM-dd", $0.addingTimeInterval(86400)) }
    let shortDate = String(dayPart.dropFirst(5)).replacingOccurrences(of: "-", with: "/")
    if e.late(today) {
      let label = dayPart == today ? "逾期" + timePart : "逾期 · " + shortDate + timePart
      return (label, true, false)
    }
    if dayPart == today { return ("今天" + timePart, true, false) }
    if dayPart == tomorrow { return ("明天" + timePart, false, false) }
    return (shortDate + timePart, false, false)
  }
  if let hint = e.hint, !hint.isEmpty {
    return (hint, false, false)
  }
  return ("设期限", false, true)
}

private func shortDayHeading(_ rawLabel: String, completed: Bool) -> String {
  if completed {
    let d = rawLabel.replacingOccurrences(of: "完成于 ", with: "")
    return d.count == 10 ? "完成于 " + String(d.dropFirst(5)).replacingOccurrences(of: "-", with: "/") : rawLabel
  }
  if rawLabel == "未定截止日" { return "未定日期" }
  let parts = rawLabel.split(separator: " ").map(String.init)
  if parts.count == 2, parts[1].count == 10 {
    let md = String(parts[1].dropFirst(5)).replacingOccurrences(of: "-", with: "/")
    return parts[0] + " · " + md
  }
  if parts.count == 1, parts[0].count == 10 {
    return String(parts[0].dropFirst(5)).replacingOccurrences(of: "-", with: "/")
  }
  return rawLabel.trimmingCharacters(in: .whitespaces)
}

// MARK: - Tasks View (待办)

struct TasksView: View {
  @ObservedObject var b: Book
  @State private var query = ""
  @State private var searching = false
  @State private var newText = ""
  @State private var completed = false
  @State private var pendingDelete: Entry?

  var openCount: Int { b.ledger.tasks.filter { $0.done == nil }.count }
  var doneCount: Int { b.ledger.tasks.filter { $0.done != nil }.count }

  var items: [Entry] {
    b.ledger.tasks
      .filter { ($0.done != nil) == completed }
      .filter { e in
        query.isEmpty
          || [e.date, e.text, e.deadline, e.quote ?? ""].joined()
            .localizedCaseInsensitiveContains(query)
      }
  }

  var grouped: [(String, [Entry])] {
    let groups = Dictionary(grouping: items) { e in
      completed ? (e.done ?? "") : (e.dueDay.isEmpty ? "9999-99-99" : e.dueDay)
    }
    return groups.keys.sorted(by: { completed ? $0 > $1 : $0 < $1 }).map { key in
      let rows = groups[key]!.sorted { $0.sortKey < $1.sortKey }
      let raw = completed ? "完成于 " + key : rows[0].label(b.day)
      return (shortDayHeading(raw, completed: completed), rows)
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      // Top control bar: mode pills + search toggle
      HStack(spacing: 8) {
        PaperSegment(
          items: [(false, "待办 \(openCount)"), (true, "已完成 \(doneCount)")],
          selection: $completed
        )
        .frame(width: 176)
        Spacer()
        PaperIconButton(
          systemName: "magnifyingglass",
          active: searching || !query.isEmpty,
          helpText: "搜索待办"
        ) {
          withAnimation(.easeOut(duration: 0.16)) {
            searching.toggle()
            if !searching { query = "" }
          }
        }
      }

      if searching {
        PaperField(placeholder: "搜索待办或日期…", text: $query, icon: "magnifyingglass")
      }

      // Quick add bar (when viewing active tasks)
      if !completed {
        HStack(spacing: 8) {
          Image(systemName: "plus")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(rust)
          TextField("记一件待办，回车添加…", text: $newText)
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .onSubmit(add)
          if !newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Button("添加", action: add)
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(rust)
              .padding(.horizontal, 8)
              .padding(.vertical, 3)
              .background(PaperPalette.rustSoft, in: Capsule())
          }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8.5)
        .background(PaperPalette.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 10, style: .continuous)
            .stroke(PaperPalette.line, lineWidth: 1)
        )
      }

      // Task list
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 12) {
          if items.isEmpty {
            PaperEmptyState(
              icon: completed ? "checkmark.circle" : "checklist",
              title: query.isEmpty ? (completed ? "还没有已完成的事项" : "暂无待办") : "没有匹配项",
              hint: query.isEmpty && !completed ? "在上方输入，或写完随记后整理提取" : nil
            )
          }
          ForEach(grouped, id: \.0) { heading, rows in
            VStack(alignment: .leading, spacing: 7) {
              HStack(spacing: 6) {
                Text(heading)
                  .font(.system(size: 11.5, weight: .semibold))
                  .foregroundStyle(
                    heading.hasPrefix("已逾期") || heading.hasPrefix("今天")
                      ? rust : PaperPalette.inkMuted
                  )
                Text("\(rows.count)")
                  .font(.system(size: 10.5, weight: .medium, design: .rounded))
                  .foregroundStyle(PaperPalette.inkFaint)
                Rectangle()
                  .fill(PaperPalette.lineSoft)
                  .frame(height: 1)
              }
              .padding(.top, 2)

              ForEach(rows) { e in
                TaskCardRow(b: b, e: e) { pendingDelete = e }
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .alert(item: $pendingDelete) { e in
      Alert(
        title: Text("移除这条待办？"),
        message: Text("原始随记不会被修改。"),
        primaryButton: .destructive(Text("移除")) { b.remove(e, true) },
        secondaryButton: .cancel(Text("取消"))
      )
    }
  }

  private func add() {
    let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    if b.change({ $0.insert(trimmed, b.day, true, true) }) {
      newText = ""
      completed = false
      query = ""
      if b.auto { b.tick() }
    }
  }
}

private struct TaskCardRow: View {
  @ObservedObject var b: Book
  let e: Entry
  let onDelete: () -> Void

  @State private var editDue = false
  @State private var showSteps = false
  @State private var showQuote = false
  @State private var hovering = false

  var isDone: Bool { e.done != nil }

  func setDue(_ value: String?) {
    b.change { l in
      if let i = l.tasks.firstIndex(where: { $0.id == e.id }) {
        l.tasks[i].due = value
        l.tasks[i].hint = nil
        l.tasks[i].locked = true
      }
    }
    editDue = false
  }

  var body: some View {
    let dueInfo = shortDueLabel(e, today: b.day)
    VStack(alignment: .leading, spacing: 7) {
      HStack(alignment: .top, spacing: 9) {
        Button {
          b.complete(e)
        } label: {
          Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 16, weight: .regular))
            .foregroundStyle(isDone ? PaperPalette.sage : (dueInfo.urgent ? rust : ink.opacity(0.36)))
            .padding(.top, 1)
        }
        .buttonStyle(.plain)
        .help(isDone ? "标记为未完成" : "完成")

        VStack(alignment: .leading, spacing: 6) {
          Text(e.text)
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(isDone ? PaperPalette.inkMuted : ink)
            .strikethrough(isDone, color: PaperPalette.inkFaint)
            .lineSpacing(2.5)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)

          // Compact metadata chips row
          HStack(spacing: 6) {
            Button {
              editDue = true
            } label: {
              HStack(spacing: 3.5) {
                Image(systemName: "calendar")
                  .font(.system(size: 9.5))
                Text(dueInfo.text)
                  .font(.system(size: 10.5, weight: dueInfo.urgent ? .semibold : .medium))
              }
              .foregroundStyle(
                isDone
                  ? PaperPalette.inkFaint
                  : (dueInfo.urgent
                    ? rust : (dueInfo.empty ? PaperPalette.inkFaint : PaperPalette.inkMuted))
              )
              .padding(.horizontal, 7)
              .padding(.vertical, 3)
              .background(
                !isDone && dueInfo.urgent ? PaperPalette.rustSoft : PaperPalette.well,
                in: Capsule()
              )
            }
            .buttonStyle(.plain)
            .popover(isPresented: $editDue) { DueEditor(initial: e.due, set: setDue) }

            if let prep = b.proactive.readyArtifact(forTask: e.id) {
              Button {
                b.activeArtifactJob = prep
              } label: {
                HStack(spacing: 3) {
                  Image(systemName: "doc.text.fill")
                    .font(.system(size: 9))
                  Text("初稿已备")
                    .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundStyle(PaperPalette.sage)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(PaperPalette.sageSoft, in: Capsule())
              }
              .buttonStyle(.plain)
            }

            if let steps = e.plan, !steps.isEmpty {
              Button {
                withAnimation(.easeOut(duration: 0.15)) { showSteps.toggle() }
              } label: {
                HStack(spacing: 3) {
                  Image(systemName: showSteps ? "chevron.down" : "list.number")
                    .font(.system(size: 9.5))
                  Text("步骤 \(steps.count)")
                    .font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(showSteps ? ink : PaperPalette.inkMuted)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(showSteps ? PaperPalette.wellStrong : PaperPalette.well, in: Capsule())
              }
              .buttonStyle(.plain)
            } else if e.plan == nil && !isDone && e.quote == nil && b.ai.mode != .local {
              Button {
                b.planTask(e)
              } label: {
                HStack(spacing: 3) {
                  Image(systemName: "list.bullet.indent")
                    .font(.system(size: 9.5))
                  Text("拆步骤")
                    .font(.system(size: 10.5, weight: .medium))
                }
                .foregroundStyle(PaperPalette.inkMuted)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(PaperPalette.well, in: Capsule())
              }
              .buttonStyle(.plain)
              .disabled(b.busy)
            }

            if e.quote != nil {
              Button {
                withAnimation(.easeOut(duration: 0.15)) { showQuote.toggle() }
              } label: {
                Image(systemName: "text.quote")
                  .font(.system(size: 10))
                  .foregroundStyle(showQuote ? rust : PaperPalette.inkFaint)
                  .padding(.horizontal, 6)
                  .padding(.vertical, 3)
                  .background(showQuote ? PaperPalette.rustSoft : Color.clear, in: Capsule())
              }
              .buttonStyle(.plain)
              .help("查看原句")
            }

            Spacer(minLength: 0)

            Text(String(e.date.dropFirst(5)).replacingOccurrences(of: "-", with: "/"))
              .font(.system(size: 10, design: .rounded))
              .foregroundStyle(PaperPalette.inkFaint)
          }
        }

        Button(action: onDelete) {
          Image(systemName: "xmark")
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(PaperPalette.inkFaint)
            .frame(width: 20, height: 20)
        }
        .buttonStyle(.plain)
        .opacity(hovering ? 0.9 : 0.32)
        .help("移除")
      }

      if showSteps, let steps = e.plan, !steps.isEmpty {
        VStack(alignment: .leading, spacing: 5) {
          ForEach(steps.indices, id: \.self) { i in
            HStack(alignment: .top, spacing: 7) {
              Text("\(i + 1)")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(rust)
                .frame(width: 15, height: 15)
                .background(PaperPalette.rustSoft, in: Circle())
                .padding(.top, 1.5)
              Text(steps[i])
                .font(.system(size: 12))
                .foregroundStyle(ink.opacity(0.86))
                .lineSpacing(2)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .padding(.leading, 25)
        .padding(.top, 2)
      }

      if showQuote, let quote = e.quote {
        Text("「\(quote)」")
          .font(.system(size: 11.5))
          .foregroundStyle(PaperPalette.inkMuted)
          .lineSpacing(2)
          .textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 9)
          .padding(.vertical, 6)
          .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
          .padding(.leading, 25)
      }
    }
    .paperCard(radius: 10, padding: 10)
    .onHover { hovering = $0 }
  }
}

// MARK: - Memories View (记忆 · 卡片索引)

struct MemoriesView: View {
  @ObservedObject var b: Book
  @State private var query = ""
  @State private var searching = false
  @State private var selectedKind = "全部"
  @State private var groupByProject = false
  @State private var showHistory = false
  @State private var newText = ""
  @State private var newKind = "项目"
  @State private var pendingDelete: Entry?

  private let kinds = ["项目", "决定", "偏好", "经验", "想法"]

  var activeNotes: [Entry] {
    b.ledger.notes.filter { !$0.isSuperseded }
  }

  var supersededNotes: [Entry] {
    b.ledger.notes.filter { $0.isSuperseded }
  }

  var items: [Entry] {
    activeNotes.filter { e in
      let kindMatch = selectedKind == "全部" || (e.kind ?? "记录") == selectedKind
      let queryMatch =
        query.isEmpty
        || [e.date, e.text, e.kind ?? "", e.quote ?? "", b.proactive.project(id: e.projectId)?.name ?? ""].joined()
          .localizedCaseInsensitiveContains(query)
      return kindMatch && queryMatch
    }
  }

  var filterChips: [String] {
    let existing = Set(activeNotes.compactMap { $0.kind })
    return ["全部"] + kinds.filter { existing.contains($0) || selectedKind == $0 }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      // Quick add with category pill
      HStack(spacing: 7) {
        Menu {
          ForEach(kinds, id: \.self) { k in
            Button(k) { newKind = k }
          }
        } label: {
          let pair = PaperPalette.kindColor(newKind)
          HStack(spacing: 3) {
            Text(newKind)
            Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .semibold))
          }
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(pair.0)
          .padding(.horizontal, 8)
          .padding(.vertical, 4)
          .background(pair.1, in: Capsule())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()

        TextField("记一条值得留存的信息…", text: $newText)
          .textFieldStyle(.plain)
          .font(.system(size: 13))
          .onSubmit(add)

        if !newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          Button("记下", action: add)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(rust)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(PaperPalette.rustSoft, in: Capsule())
        }
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 8)
      .background(PaperPalette.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .stroke(PaperPalette.line, lineWidth: 1)
      )

      // Category filter strip + project mode + search toggle
      HStack(spacing: 6) {
        if !b.proactive.projects.isEmpty {
          PaperSegment(
            items: [(false, "卡片"), (true, "项目")],
            selection: $groupByProject
          )
          .frame(width: 96)
        }
        if !groupByProject {
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
              ForEach(filterChips, id: \.self) { chip in
                let active = selectedKind == chip
                let count =
                  chip == "全部"
                  ? activeNotes.count
                  : activeNotes.filter { ($0.kind ?? "记录") == chip }.count
                Button {
                  selectedKind = chip
                } label: {
                  Text(chip == "全部" ? "全部 \(count)" : "\(chip) \(count)")
                    .font(.system(size: 11, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? .white : PaperPalette.inkMuted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(active ? ink : PaperPalette.well, in: Capsule())
                }
                .buttonStyle(.plain)
              }
            }
          }
        } else {
          Spacer()
        }
        PaperIconButton(
          systemName: "magnifyingglass",
          active: searching || !query.isEmpty,
          size: 24,
          iconSize: 11.5,
          helpText: "搜索记忆"
        ) {
          withAnimation(.easeOut(duration: 0.16)) {
            searching.toggle()
            if !searching { query = "" }
          }
        }
      }

      if searching {
        PaperField(placeholder: "搜索关键词、项目或日期…", text: $query, icon: "magnifyingglass")
      }

      ScrollView {
        LazyVStack(alignment: .leading, spacing: 8) {
          if groupByProject && !b.proactive.projects.isEmpty {
            ForEach(b.proactive.projects) { proj in
              VStack(alignment: .leading, spacing: 6) {
                ProjectDossierCard(b: b, project: proj)
                let projNotes = items.filter { $0.projectId == proj.id }
                ForEach(projNotes) { e in
                  MemoryCardRow(e: e, projectName: nil) { pendingDelete = e }
                }
              }
            }
            let ungrouped = items.filter { $0.projectId == nil }
            if !ungrouped.isEmpty {
              Text("未归属项目")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(PaperPalette.inkMuted)
                .padding(.top, 4)
              ForEach(ungrouped) { e in
                MemoryCardRow(e: e, projectName: nil) { pendingDelete = e }
              }
            }
          } else {
            if items.isEmpty {
              PaperEmptyState(
                icon: "bookmark",
                title: query.isEmpty ? "还没有留存记忆" : "没有找到匹配记忆",
                hint: query.isEmpty ? "项目背景、偏好与决定会沉淀在这里" : nil
              )
            }
            ForEach(items) { e in
              MemoryCardRow(e: e, projectName: b.proactive.project(id: e.projectId)?.name) {
                pendingDelete = e
              }
            }
          }

          if !supersededNotes.isEmpty {
            Button {
              withAnimation(.easeOut(duration: 0.15)) { showHistory.toggle() }
            } label: {
              HStack(spacing: 5) {
                Image(systemName: showHistory ? "chevron.down" : "chevron.right")
                  .font(.system(size: 9.5, weight: .semibold))
                Text("已更新的历史决定（\(supersededNotes.count)）")
                  .font(.system(size: 11, weight: .medium))
              }
              .foregroundStyle(PaperPalette.inkFaint)
              .padding(.top, 6)
            }
            .buttonStyle(.plain)

            if showHistory {
              ForEach(supersededNotes) { old in
                HStack(alignment: .top, spacing: 7) {
                  Text(String(old.date.dropFirst(5)).replacingOccurrences(of: "-", with: "/"))
                    .font(.system(size: 10.5, design: .rounded))
                    .foregroundStyle(PaperPalette.inkFaint)
                  Text(old.text)
                    .font(.system(size: 12))
                    .foregroundStyle(PaperPalette.inkMuted)
                    .strikethrough(true, color: PaperPalette.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .alert(item: $pendingDelete) { e in
      Alert(
        title: Text("移除这条记忆？"),
        message: Text("原始随记会完整保留。"),
        primaryButton: .destructive(Text("移除")) { b.remove(e, false) },
        secondaryButton: .cancel(Text("取消"))
      )
    }
  }

  private func add() {
    let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    if b.change({ $0.insert(trimmed, b.day, false, true, kind: newKind) }) {
      newText = ""
      query = ""
      if selectedKind != "全部" && selectedKind != newKind { selectedKind = "全部" }
    }
  }
}

private struct MemoryCardRow: View {
  let e: Entry
  var projectName: String? = nil
  let onDelete: () -> Void
  @State private var showQuote = false
  @State private var hovering = false

  var body: some View {
    let label = e.kind ?? "记录"
    let colors = PaperPalette.kindColor(e.kind)

    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 6) {
        PaperBadge(text: label, foreground: colors.0, background: colors.1)
        if let projectName {
          PaperBadge(text: projectName, foreground: ink, background: PaperPalette.well)
        }
        Text(String(e.date.dropFirst(5)).replacingOccurrences(of: "-", with: "/"))
          .font(.system(size: 10.5, design: .rounded))
          .foregroundStyle(PaperPalette.inkFaint)
        Spacer()
        if e.quote != nil {
          Button {
            withAnimation(.easeOut(duration: 0.15)) { showQuote.toggle() }
          } label: {
            Image(systemName: "text.quote")
              .font(.system(size: 10.5))
              .foregroundStyle(showQuote ? rust : PaperPalette.inkFaint)
              .padding(4)
          }
          .buttonStyle(.plain)
          .help("查看原句")
        }
        Button(action: onDelete) {
          Image(systemName: "xmark")
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(PaperPalette.inkFaint)
            .frame(width: 20, height: 20)
        }
        .buttonStyle(.plain)
        .opacity(hovering ? 0.9 : 0.3)
        .help("移除")
      }

      Text(e.text)
        .font(.system(size: 13.5))
        .foregroundStyle(ink)
        .lineSpacing(3)
        .textSelection(.enabled)
        .fixedSize(horizontal: false, vertical: true)

      if showQuote, let quote = e.quote {
        Text("「\(quote)」")
          .font(.system(size: 11.5))
          .foregroundStyle(PaperPalette.inkMuted)
          .lineSpacing(2)
          .textSelection(.enabled)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 9)
          .padding(.vertical, 6)
          .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
      }
    }
    .paperCard(radius: 10, padding: 11)
    .onHover { hovering = $0 }
  }
}

// MARK: - Brief Parsing & Briefs View (汇报 · 日报摘要)

struct ParsedBrief: Equatable {
  struct PendingRow: Equatable {
    let deadline: String
    let title: String
  }

  let badge: String
  let doneCount: Int
  let openCount: Int
  let carryOverCount: Int
  let doneItems: [String]
  let openItems: [PendingRow]
  let memoryItems: [String]
  let extraLines: [String]

  static func parse(_ raw: String) -> ParsedBrief {
    let lines = raw.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
    var badge = "汇报"
    var doneCount = 0
    var openCount = 0
    var carryOverCount = 0
    var doneItems = [String]()
    var openItems = [PendingRow]()
    var memoryItems = [String]()
    var extraLines = [String]()

    enum Section { case header, done, open, memory }
    var section = Section.header

    for (idx, line) in lines.enumerated() where !line.isEmpty {
      if idx == 0 {
        if line.hasPrefix("即时汇报 ") {
          badge = "即时 " + String(line.dropFirst(5).prefix(5))
        } else {
          badge = line
        }
        continue
      }
      if section == .header && line.contains("已完成") && line.contains("待办") {
        let nums = line.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        if nums.count >= 3 {
          doneCount = nums[0]
          openCount = nums[1]
          carryOverCount = nums[2]
        }
        continue
      }
      if line == "今日完成" {
        section = .done
        continue
      }
      if line.hasPrefix("待跟进") {
        section = .open
        continue
      }
      if line == "今日新记忆" {
        section = .memory
        continue
      }
      switch section {
      case .done:
        doneItems.append(line.hasPrefix("✓ ") ? String(line.dropFirst(2)) : line)
      case .open:
        let body = line.hasPrefix("○ ") ? String(line.dropFirst(2)) : line
        if let split = body.range(of: "  ", options: .backwards) {
          let left = String(body[..<split.lowerBound]).replacingOccurrences(of: "DDL  ", with: "")
            .replacingOccurrences(of: "DDL ", with: "")
            .trimmingCharacters(in: .whitespaces)
          let right = String(body[split.upperBound...]).trimmingCharacters(in: .whitespaces)
          openItems.append(PendingRow(deadline: left, title: right))
        } else {
          openItems.append(PendingRow(deadline: "", title: body))
        }
      case .memory:
        memoryItems.append(line.hasPrefix("· ") ? String(line.dropFirst(2)) : line)
      case .header:
        extraLines.append(line)
      }
    }

    return ParsedBrief(
      badge: badge,
      doneCount: doneCount,
      openCount: openCount,
      carryOverCount: carryOverCount,
      doneItems: doneItems,
      openItems: openItems,
      memoryItems: memoryItems,
      extraLines: extraLines
    )
  }
}

struct BriefsView: View {
  @ObservedObject var b: Book
  @State private var expandedIDs = Set<String>()

  var todayDone: [Entry] { b.ledger.tasks.filter { $0.done == b.day } }
  var todayOpen: [Entry] { b.ledger.tasks.filter { $0.done == nil }.sorted { $0.sortKey < $1.sortKey } }
  var carryOverCount: Int { todayOpen.filter { $0.date < b.day }.count }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        // Live today pulse card
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            Text("今日概览")
              .font(.system(size: 13.5, weight: .semibold, design: .serif))
            Spacer()
            PaperSecondaryButton(
              title: "存为快照",
              accent: rust,
              fill: PaperPalette.rustSoft
            ) {
              b.brief(Date(), manual: true)
            }
          }

          HStack(spacing: 8) {
            metricTile("已完成", value: todayDone.count, accent: PaperPalette.sage)
            metricTile("待跟进", value: todayOpen.count, accent: ink)
            metricTile("跨天事项", value: carryOverCount, accent: carryOverCount > 0 ? rust : PaperPalette.inkMuted)
          }

          if !todayOpen.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
              ForEach(todayOpen.prefix(3)) { e in
                let info = shortDueLabel(e, today: b.day)
                HStack(spacing: 6) {
                  Circle()
                    .fill(info.urgent ? rust : PaperPalette.inkFaint)
                    .frame(width: 5, height: 5)
                  Text(e.text)
                    .font(.system(size: 12))
                    .foregroundStyle(ink.opacity(0.9))
                    .lineLimit(1)
                  Spacer(minLength: 4)
                  if !info.empty {
                    Text(info.text)
                      .font(.system(size: 10.5, weight: info.urgent ? .semibold : .regular))
                      .foregroundStyle(info.urgent ? rust : PaperPalette.inkMuted)
                  }
                }
              }
              if todayOpen.count > 3 {
                Button("查看全部 \(todayOpen.count) 项待办 →") { b.tab = 1 }
                  .font(.system(size: 11, weight: .medium))
                  .foregroundStyle(rust)
                  .padding(.top, 2)
              }
            }
            .padding(.top, 2)
          }
        }
        .paperCard(radius: 11, padding: 12)

        // Proactive overnight deliverables & ongoing follow-ups summary card
        let readyJobs = b.proactive.readyJobs
        let nudges = b.proactive.activeNudges
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Text("主动准备与跟进")
              .font(.system(size: 13.5, weight: .semibold, design: .serif))
            Spacer()
            Button(b.proactiveBusy ? "准备中…" : "立即准备") {
              b.runProactiveCycle(trigger: .manual)
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(PaperPalette.inkMuted)
            .disabled(b.proactiveBusy || b.busy)
            Text("·").foregroundStyle(PaperPalette.inkFaint)
            Button("展开 ›") { b.proactiveDrawerOpen = true }
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(rust)
          }

          if readyJobs.isEmpty && nudges.isEmpty {
            Text(
              b.proactive.queuedJobs.isEmpty
                ? "写下想法或复杂任务后，会在静置与次日唤醒时自动准备调研与初稿。"
                : "队列中有 \(b.proactive.queuedJobs.count) 项待准备，空闲或下次唤醒时自动处理。"
            )
            .font(.system(size: 11.5))
            .foregroundStyle(PaperPalette.inkFaint)
          } else {
            ForEach(readyJobs.prefix(2)) { job in
              Button {
                b.activeArtifactJob = job
              } label: {
                HStack(spacing: 6) {
                  PaperBadge(
                    text: job.kind.rawValue,
                    foreground: job.kind == .research ? PaperPalette.slate : PaperPalette.sage,
                    background: job.kind == .research ? PaperPalette.slateSoft : PaperPalette.sageSoft
                  )
                  Text(job.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                  Spacer(minLength: 4)
                  Text("查看")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(rust)
                }
              }
              .buttonStyle(.plain)
            }
            ForEach(nudges.prefix(2)) { fu in
              HStack(spacing: 6) {
                PaperBadge(text: fu.triggerReason, foreground: rust, background: PaperPalette.rustSoft)
                Text(fu.title)
                  .font(.system(size: 12))
                  .foregroundStyle(ink.opacity(0.9))
                  .lineLimit(1)
                Spacer()
              }
            }
          }
        }
        .paperCard(radius: 11, padding: 12)

        // Saved historical snapshots
        HStack(spacing: 6) {
          Text("历史快照")
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(PaperPalette.inkMuted)
          if !b.ledger.briefs.isEmpty {
            Text("\(b.ledger.briefs.count)")
              .font(.system(size: 10.5, design: .rounded))
              .foregroundStyle(PaperPalette.inkFaint)
          }
          Rectangle().fill(PaperPalette.lineSoft).frame(height: 1)
          Text(b.alerts ? "09 / 18 时自动" : "自动汇报已关")
            .font(.system(size: 10.5))
            .foregroundStyle(PaperPalette.inkFaint)
        }
        .padding(.top, 2)

        if b.ledger.briefs.isEmpty {
          PaperEmptyState(
            icon: "doc.plaintext",
            title: "暂无历史快照",
            hint: "点上方「存为快照」可随时留档"
          )
        } else {
          ForEach(Array(b.ledger.briefs.enumerated()), id: \.element.id) { index, entry in
            let parsed = ParsedBrief.parse(entry.text)
            let isExpanded = expandedIDs.contains(entry.id) || (expandedIDs.isEmpty && index == 0)
            BriefSnapshotCard(
              entry: entry,
              parsed: parsed,
              expanded: isExpanded
            ) {
              if expandedIDs.isEmpty && index == 0 {
                // Explicitly collapse the default-open first item by inserting a sentinel
                expandedIDs.insert("__none__")
              } else if expandedIDs.contains(entry.id) {
                expandedIDs.remove(entry.id)
              } else {
                expandedIDs.insert(entry.id)
              }
            }
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.bottom, 4)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func metricTile(_ label: String, value: Int, accent: Color) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("\(value)")
        .font(.system(size: 20, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(accent)
      Text(label)
        .font(.system(size: 10.5))
        .foregroundStyle(PaperPalette.inkMuted)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 10)
    .padding(.vertical, 8)
    .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
  }
}

private struct BriefSnapshotCard: View {
  let entry: Entry
  let parsed: ParsedBrief
  let expanded: Bool
  let toggle: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Button(action: toggle) {
        HStack(spacing: 7) {
          PaperBadge(
            text: parsed.badge,
            foreground: parsed.badge == "晚报" ? rust : ink,
            background: parsed.badge == "晚报" ? PaperPalette.rustSoft : PaperPalette.well
          )
          Text(String(entry.date.dropFirst(5)).replacingOccurrences(of: "-", with: "/"))
            .font(.system(size: 11, design: .rounded))
            .foregroundStyle(PaperPalette.inkMuted)
          Spacer()
          HStack(spacing: 8) {
            Text("✓ \(parsed.doneCount)")
              .foregroundStyle(PaperPalette.sage)
            Text("○ \(parsed.openCount)")
              .foregroundStyle(PaperPalette.inkMuted)
            if parsed.carryOverCount > 0 {
              Text("跨 \(parsed.carryOverCount)")
                .foregroundStyle(rust)
            }
          }
          .font(.system(size: 11, weight: .medium, design: .rounded))
          Image(systemName: expanded ? "chevron.up" : "chevron.down")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(PaperPalette.inkFaint)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      if expanded {
        PaperDivider()
        if !parsed.doneItems.isEmpty {
          briefSection("已完成", tint: PaperPalette.sage) {
            ForEach(Array(parsed.doneItems.enumerated()), id: \.offset) { _, line in
              HStack(alignment: .top, spacing: 6) {
                Image(systemName: "checkmark")
                  .font(.system(size: 9.5, weight: .bold))
                  .foregroundStyle(PaperPalette.sage)
                  .padding(.top, 3)
                Text(line)
                  .font(.system(size: 12))
                  .foregroundStyle(ink.opacity(0.88))
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
          }
        }
        if !parsed.openItems.isEmpty {
          briefSection("待跟进", tint: rust) {
            ForEach(Array(parsed.openItems.enumerated()), id: \.offset) { _, row in
              HStack(alignment: .top, spacing: 6) {
                Circle()
                  .fill(rust.opacity(0.75))
                  .frame(width: 4.5, height: 4.5)
                  .padding(.top, 6)
                Text(row.title)
                  .font(.system(size: 12))
                  .foregroundStyle(ink.opacity(0.9))
                  .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if !row.deadline.isEmpty && row.deadline != "未定" {
                  Text(row.deadline)
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(PaperPalette.inkMuted)
                }
              }
            }
          }
        }
        if !parsed.memoryItems.isEmpty {
          briefSection("新记下", tint: PaperPalette.slate) {
            ForEach(Array(parsed.memoryItems.enumerated()), id: \.offset) { _, line in
              HStack(alignment: .top, spacing: 6) {
                Circle()
                  .fill(PaperPalette.slate.opacity(0.7))
                  .frame(width: 4.5, height: 4.5)
                  .padding(.top, 6)
                Text(line)
                  .font(.system(size: 12))
                  .foregroundStyle(ink.opacity(0.88))
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
          }
        }
        if parsed.doneItems.isEmpty && parsed.openItems.isEmpty && parsed.memoryItems.isEmpty {
          Text(parsed.extraLines.isEmpty ? "当日无变动事项" : parsed.extraLines.joined(separator: "\n"))
            .font(.system(size: 12))
            .foregroundStyle(PaperPalette.inkFaint)
        }
      }
    }
    .paperCard(radius: 10, padding: 11)
  }

  private func briefSection<Content: View>(
    _ title: String, tint: Color, @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(title)
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(tint)
      content()
    }
  }
}
