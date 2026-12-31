import AppKit
import SwiftUI

// MARK: - Quiet Morning Ribbon (Low-Interruption Entry)

struct MorningRibbon: View {
  @ObservedObject var b: Book

  var body: some View {
    if b.proactiveBusy {
      HStack(spacing: 7) {
        Circle()
          .fill(PaperPalette.amber)
          .frame(width: 6, height: 6)
        Text(b.proactiveStatus.isEmpty ? "正在后台准备调研与初稿…" : b.proactiveStatus)
          .font(.system(size: 11.5))
          .foregroundStyle(PaperPalette.inkMuted)
          .lineLimit(1)
        Spacer()
        Button("进展") { b.proactiveDrawerOpen = true }
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(rust)
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 7)
      .background(PaperPalette.card, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .stroke(PaperPalette.line, lineWidth: 1)
      )
    } else if b.proactive.shouldShowRibbon {
      HStack(spacing: 8) {
        Circle()
          .fill(rust)
          .frame(width: 6.5, height: 6.5)
        Text(b.proactive.ribbonSummary)
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(ink)
          .lineLimit(1)
        Spacer()
        Button {
          b.proactiveDrawerOpen = true
        } label: {
          HStack(spacing: 2) {
            Text("查看")
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold))
          }
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(rust)
          .padding(.horizontal, 8)
          .padding(.vertical, 3)
          .background(PaperPalette.rustSoft, in: Capsule())
        }
        .buttonStyle(.plain)
        Button {
          b.mutateProactive { $0.dismissRibbon() }
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 9.5, weight: .medium))
            .foregroundStyle(PaperPalette.inkFaint)
            .frame(width: 18, height: 18)
        }
        .buttonStyle(.plain)
        .help("收起提示（有新成果时再提示）")
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 7)
      .background(PaperPalette.cardSolid, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
      .overlay(
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .stroke(rust.opacity(0.22), lineWidth: 1)
      )
    }
  }
}

// MARK: - Proactive Drawer Sheet (成果 · 跟进 · 项目)

struct ProactiveDrawerSheet: View {
  @ObservedObject var b: Book
  @State private var section = 0
  @State private var showMuted = false

  private var visibleJobs: [WorkJob] {
    b.proactive.jobs.filter { $0.status != .dismissed }
  }

  private var activeFollowUps: [FollowUpItem] {
    b.proactive.activeNudges + b.proactive.watchingFollowUps
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      // Header
      HStack(alignment: .center) {
        VStack(alignment: .leading, spacing: 2) {
          Text("主动进展")
            .font(.system(size: 17, weight: .semibold, design: .serif))
          Text(subtitleText)
            .font(.system(size: 11.5))
            .foregroundStyle(PaperPalette.inkMuted)
            .lineLimit(1)
        }
        Spacer()
        PaperSecondaryButton(
          title: b.proactiveBusy ? "准备中…" : "立即准备",
          accent: rust,
          fill: PaperPalette.rustSoft,
          disabled: b.proactiveBusy || b.busy
        ) {
          b.runProactiveCycle(trigger: .manual)
        }
        PaperIconButton(systemName: "xmark", helpText: "关闭") {
          b.proactiveDrawerOpen = false
        }
      }

      PaperSegment(
        items: [
          (0, "成果 \(b.proactive.readyJobs.count)"),
          (1, "跟进 \(activeFollowUps.count)"),
          (2, "项目 \(b.proactive.projects.count)"),
        ],
        selection: $section
      )

      ScrollView {
        VStack(alignment: .leading, spacing: 9) {
          if section == 0 {
            jobsSection
          } else if section == 1 {
            followUpsSection
          } else {
            projectsSection
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 4)
      }
      .frame(height: 330)

      PaperDivider()

      // Footer controls: per-cycle budget + artifacts folder
      HStack(spacing: 8) {
        Text("每轮上限")
          .font(.system(size: 11))
          .foregroundStyle(PaperPalette.inkMuted)
        ForEach([1, 3, 5], id: \.self) { n in
          let active = b.proactive.overnightLimit == n
          Button("\(n) 项") {
            b.mutateProactive { $0.overnightLimit = n }
          }
          .font(.system(size: 11, weight: active ? .semibold : .medium))
          .foregroundStyle(active ? .white : PaperPalette.inkMuted)
          .padding(.horizontal, 7)
          .padding(.vertical, 3.5)
          .background(active ? ink : PaperPalette.well, in: Capsule())
        }
        Spacer()
        PaperSecondaryButton(title: "成果目录") {
          try? fm.createDirectory(at: b.artifactsDir, withIntermediateDirectories: true)
          NSWorkspace.shared.open(b.artifactsDir)
        }
        PaperPrimaryButton(title: "完成") {
          b.proactiveDrawerOpen = false
        }
      }
    }
    .padding(18)
    .frame(width: 470)
    .background(PaperPalette.paper)
    .foregroundStyle(ink)
    .buttonStyle(.plain)
    .tint(rust)
    .environment(\.colorScheme, .light)
    .onAppear { b.refreshLocalFollowUps() }
  }

  private var subtitleText: String {
    if b.proactiveBusy {
      return b.proactiveStatus.isEmpty ? "正在后台准备…" : b.proactiveStatus
    }
    if !b.proactiveStatus.isEmpty {
      return b.proactiveStatus
    }
    if !b.proactive.lastCycleTime.isEmpty {
      return "上次准备 · " + b.proactive.lastCycleTime
    }
    return "夜间与唤醒时安静准备调研简报、任务初稿与跟进"
  }

  @ViewBuilder
  private var jobsSection: some View {
    if visibleJobs.isEmpty {
      PaperEmptyState(
        icon: "doc.text.magnifyingglass",
        title: "暂无调研或初稿成果",
        hint: "写下值得研究的想法或待推进任务，点击上方「立即准备」或等待自动准备"
      )
    } else {
      ForEach(visibleJobs) { job in
        WorkJobCard(b: b, job: job)
      }
    }
  }

  @ViewBuilder
  private var followUpsSection: some View {
    if activeFollowUps.isEmpty {
      PaperEmptyState(
        icon: "bell.slash",
        title: "当前没有需要关注的跟进事项",
        hint: "跨天停滞、临近截止或等待回复的重要事项会温和汇总在这里"
      )
    } else {
      if !b.proactive.activeNudges.isEmpty {
        sectionRule("待关注", count: b.proactive.activeNudges.count, tint: rust)
        ForEach(b.proactive.activeNudges) { item in
          FollowUpCard(b: b, item: item)
        }
      }
      if !b.proactive.watchingFollowUps.isEmpty {
        sectionRule("持续观察中", count: b.proactive.watchingFollowUps.count, tint: PaperPalette.inkMuted)
        ForEach(b.proactive.watchingFollowUps) { item in
          FollowUpCard(b: b, item: item)
        }
      }
    }

    if !b.proactive.mutedTopics.isEmpty {
      VStack(alignment: .leading, spacing: 6) {
        Button {
          withAnimation(.easeOut(duration: 0.15)) { showMuted.toggle() }
        } label: {
          HStack(spacing: 4) {
            Image(systemName: showMuted ? "chevron.down" : "chevron.right")
              .font(.system(size: 9.5, weight: .semibold))
            Text("已静默方向（\(b.proactive.mutedTopics.count)）")
              .font(.system(size: 11, weight: .medium))
          }
          .foregroundStyle(PaperPalette.inkFaint)
        }
        .buttonStyle(.plain)

        if showMuted {
          FlowWrap(items: b.proactive.mutedTopics) { topic in
            HStack(spacing: 4) {
              Text(topic).lineLimit(1)
              Button {
                b.mutateProactive { store in
                  store.mutedTopics.removeAll { $0 == topic }
                }
              } label: {
                Image(systemName: "xmark").font(.system(size: 8.5, weight: .bold))
              }
              .buttonStyle(.plain)
            }
            .font(.system(size: 10.5))
            .foregroundStyle(PaperPalette.inkMuted)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(PaperPalette.well, in: Capsule())
          }
        }
      }
      .padding(.top, 4)
    }
  }

  @ViewBuilder
  private var projectsSection: some View {
    if b.proactive.projects.isEmpty {
      PaperEmptyState(
        icon: "folder.badge.gearshape",
        title: "尚未建立项目档案",
        hint: "持续记录同一项目或主题时，系统会自动串联历史决定、待办与成果"
      )
    } else {
      ForEach(b.proactive.projects) { project in
        ProjectDossierCard(b: b, project: project)
      }
    }
  }

  private func sectionRule(_ title: String, count: Int, tint: Color) -> some View {
    HStack(spacing: 6) {
      Text(title)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(tint)
      Text("\(count)")
        .font(.system(size: 10.5, design: .rounded))
        .foregroundStyle(PaperPalette.inkFaint)
      Rectangle().fill(PaperPalette.lineSoft).frame(height: 1)
    }
    .padding(.top, 2)
  }
}

// MARK: - Work Job Card

private struct WorkJobCard: View {
  @ObservedObject var b: Book
  let job: WorkJob

  private var statusLabel: (String, Color, Color) {
    switch job.status {
    case .ready: return ("已备好", rust, PaperPalette.rustSoft)
    case .reviewed: return ("已阅", PaperPalette.sage, PaperPalette.sageSoft)
    case .running: return ("准备中", PaperPalette.amber, PaperPalette.amberSoft)
    case .queued: return ("待准备", PaperPalette.inkMuted, PaperPalette.well)
    case .failed: return ("暂未完成", PaperPalette.danger, PaperPalette.dangerSoft)
    case .dismissed: return ("已忽略", PaperPalette.inkFaint, PaperPalette.well)
    }
  }

  var body: some View {
    let st = statusLabel
    let isResearch = job.kind == .research
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 6) {
        PaperBadge(
          text: job.kind.rawValue,
          foreground: isResearch ? PaperPalette.slate : PaperPalette.sage,
          background: isResearch ? PaperPalette.slateSoft : PaperPalette.sageSoft
        )
        PaperBadge(text: st.0, foreground: st.1, background: st.2)
        if let proj = b.proactive.project(id: job.projectId) {
          PaperBadge(text: proj.name, foreground: ink, background: PaperPalette.well)
        }
        Spacer()
        Text(String(job.sourceDate.dropFirst(5)).replacingOccurrences(of: "-", with: "/"))
          .font(.system(size: 10.5, design: .rounded))
          .foregroundStyle(PaperPalette.inkFaint)
      }

      Text(job.title)
        .font(.system(size: 13.5, weight: .semibold))
        .foregroundStyle(ink)
        .fixedSize(horizontal: false, vertical: true)

      if let summary = job.summary, !summary.isEmpty {
        Text(summary)
          .font(.system(size: 12.5))
          .foregroundStyle(ink.opacity(0.84))
          .lineSpacing(2.5)
          .fixedSize(horizontal: false, vertical: true)
      } else {
        Text(job.objective)
          .font(.system(size: 12))
          .foregroundStyle(PaperPalette.inkMuted)
          .fixedSize(horizontal: false, vertical: true)
      }

      if let next = job.nextStep, !next.isEmpty {
        HStack(alignment: .top, spacing: 5) {
          Text("下一步")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(rust)
          Text(next)
            .font(.system(size: 11.5))
            .foregroundStyle(PaperPalette.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
      }

      if let err = job.lastError, job.status == .failed {
        Text(err)
          .font(.system(size: 11))
          .foregroundStyle(PaperPalette.danger)
      }

      HStack(spacing: 7) {
        if job.artifactPath != nil {
          PaperSecondaryButton(
            title: isResearch ? "阅读简报" : "打开初稿",
            accent: rust,
            fill: PaperPalette.rustSoft
          ) {
            b.activeArtifactJob = job
          }
        }
        if job.status == .ready {
          PaperSecondaryButton(title: "标为已阅") {
            b.mutateProactive { $0.markJob(job.id, status: .reviewed) }
          }
        }
        if job.status == .failed {
          PaperSecondaryButton(title: "重试") {
            b.mutateProactive { store in
              if let i = store.jobs.firstIndex(where: { $0.id == job.id }) {
                store.jobs[i].status = .queued
                store.jobs[i].attempts = 0
                store.jobs[i].lastError = nil
              }
            }
            b.runProactiveCycle(trigger: .manual)
          }
        }
        Spacer()
        Button("移除") {
          b.mutateProactive { $0.markJob(job.id, status: .dismissed) }
        }
        .font(.system(size: 11))
        .foregroundStyle(PaperPalette.inkFaint)
      }
    }
    .paperCard(radius: 10, padding: 12, solid: true)
  }
}

// MARK: - Follow-Up Card

private struct FollowUpCard: View {
  @ObservedObject var b: Book
  let item: FollowUpItem

  var body: some View {
    let urgent = item.state == .needsNudge
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 6) {
        PaperBadge(
          text: item.triggerReason,
          foreground: urgent ? rust : PaperPalette.inkMuted,
          background: urgent ? PaperPalette.rustSoft : PaperPalette.well
        )
        if let proj = b.proactive.project(id: item.projectId) {
          PaperBadge(text: proj.name, foreground: ink, background: PaperPalette.well)
        }
        if item.state == .snoozed, let until = item.snoozeUntil {
          PaperBadge(
            text: "延后至 " + String(until.dropFirst(5)).replacingOccurrences(of: "-", with: "/"),
            foreground: PaperPalette.amber,
            background: PaperPalette.amberSoft
          )
        }
        Spacer()
        Text("记于 " + String(item.sourceDate.dropFirst(5)).replacingOccurrences(of: "-", with: "/"))
          .font(.system(size: 10.5, design: .rounded))
          .foregroundStyle(PaperPalette.inkFaint)
      }

      Text(item.title)
        .font(.system(size: 13.5, weight: .medium))
        .foregroundStyle(ink)
        .fixedSize(horizontal: false, vertical: true)

      if let note = item.nudgeNote, !note.isEmpty {
        Text(note)
          .font(.system(size: 12))
          .foregroundStyle(urgent ? rust : PaperPalette.inkMuted)
          .fixedSize(horizontal: false, vertical: true)
      }

      HStack(spacing: 7) {
        PaperSecondaryButton(
          title: "已解决",
          accent: PaperPalette.sage,
          fill: PaperPalette.sageSoft
        ) {
          b.mutateProactive { $0.resolveFollowUp(item.id, today: b.day) }
          if let tid = item.linkedTaskId,
            let task = b.ledger.tasks.first(where: { $0.id == tid && $0.done == nil })
          {
            b.complete(task)
          }
        }
        PaperSecondaryButton(title: "延后 3 天") {
          b.mutateProactive { $0.snoozeFollowUp(item.id, days: 3, today: b.day) }
        }
        Spacer()
        Button("不再跟进") {
          b.mutateProactive { $0.muteFollowUp(item.id) }
        }
        .font(.system(size: 11))
        .foregroundStyle(PaperPalette.inkFaint)
      }
    }
    .paperCard(radius: 10, padding: 11, solid: true)
  }
}

// MARK: - Project Dossier Card

struct ProjectDossierCard: View {
  @ObservedObject var b: Book
  let project: ProjectRecord

  var body: some View {
    let activeMemories = b.ledger.notes.filter { $0.projectId == project.id && !$0.isSuperseded }
    let openTasks = b.ledger.tasks.filter { $0.projectId == project.id && $0.done == nil }
    let readyArtifacts = b.proactive.jobs.filter {
      $0.projectId == project.id && ($0.status == .ready || $0.status == .reviewed)
    }

    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 6) {
        Text(project.name)
          .font(.system(size: 14, weight: .semibold, design: .serif))
        Spacer()
        Text("活跃于 " + String(project.lastActiveDate.dropFirst(5)).replacingOccurrences(of: "-", with: "/"))
          .font(.system(size: 10.5, design: .rounded))
          .foregroundStyle(PaperPalette.inkFaint)
      }

      if !project.aliases.isEmpty {
        HStack(spacing: 5) {
          ForEach(project.aliases.prefix(5), id: \.self) { alias in
            Text(alias)
              .font(.system(size: 10))
              .foregroundStyle(PaperPalette.inkMuted)
              .padding(.horizontal, 6)
              .padding(.vertical, 2)
              .background(PaperPalette.well, in: Capsule())
          }
        }
      }

      if !project.brief.isEmpty {
        Text(project.brief)
          .font(.system(size: 12.5))
          .foregroundStyle(ink.opacity(0.86))
          .lineSpacing(2.5)
          .fixedSize(horizontal: false, vertical: true)
      }

      if !project.openQuestions.isEmpty {
        VStack(alignment: .leading, spacing: 3) {
          ForEach(project.openQuestions.prefix(3), id: \.self) { q in
            HStack(alignment: .top, spacing: 5) {
              Text("?").font(.system(size: 11, weight: .bold)).foregroundStyle(rust)
              Text(q)
                .font(.system(size: 11.5))
                .foregroundStyle(PaperPalette.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
      }

      HStack(spacing: 10) {
        Text("记忆 \(activeMemories.count)")
        Text("·")
        Text("待办 \(openTasks.count)")
        if !readyArtifacts.isEmpty {
          Text("·")
          Text("成果 \(readyArtifacts.count)").foregroundStyle(rust)
        }
      }
      .font(.system(size: 11))
      .foregroundStyle(PaperPalette.inkFaint)
    }
    .paperCard(radius: 10, padding: 12, solid: true)
  }
}

// MARK: - Artifact Markdown Reader Sheet

struct ArtifactReaderSheet: View {
  @ObservedObject var b: Book
  let job: WorkJob

  var body: some View {
    let resolved = job.artifactPath.flatMap { ProactiveStore.resolveArtifact($0, root: b.root) }
    let content = resolved.map { read($0) } ?? ""

    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        PaperBadge(
          text: job.kind.rawValue,
          foreground: job.kind == .research ? PaperPalette.slate : PaperPalette.sage,
          background: job.kind == .research ? PaperPalette.slateSoft : PaperPalette.sageSoft
        )
        Text(job.title)
          .font(.system(size: 15, weight: .semibold, design: .serif))
          .lineLimit(1)
        Spacer()
        PaperIconButton(systemName: "xmark", helpText: "关闭") {
          b.activeArtifactJob = nil
        }
      }

      if content.isEmpty {
        PaperEmptyState(icon: "doc.text", title: "未找到成果文件")
          .frame(height: 360)
      } else {
        MarkdownReport(source: content)
          .frame(height: 380)
          .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
          .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .stroke(PaperPalette.line, lineWidth: 1)
          )
      }

      PaperDivider()

      HStack(spacing: 8) {
        if let url = resolved {
          PaperSecondaryButton(title: "在访达中显示") {
            NSWorkspace.shared.activateFileViewerSelecting([url])
          }
          PaperSecondaryButton(title: "复制全文") {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(content, forType: .string)
          }
        }
        Spacer()
        if job.status == .ready {
          PaperSecondaryButton(title: "标为已阅", accent: PaperPalette.sage, fill: PaperPalette.sageSoft) {
            b.mutateProactive { $0.markJob(job.id, status: .reviewed) }
            b.activeArtifactJob = nil
          }
        }
        PaperPrimaryButton(title: "关闭") {
          b.activeArtifactJob = nil
        }
      }
    }
    .padding(18)
    .frame(width: 520)
    .background(PaperPalette.paper)
    .foregroundStyle(ink)
    .buttonStyle(.plain)
    .tint(rust)
    .environment(\.colorScheme, .light)
  }
}

// MARK: - Compact Wrapping Helper

private struct FlowWrap<Item: Hashable, Content: View>: View {
  let items: [Item]
  let content: (Item) -> Content

  var body: some View {
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], alignment: .leading, spacing: 6) {
      ForEach(items, id: \.self) { item in
        content(item)
      }
    }
  }
}
