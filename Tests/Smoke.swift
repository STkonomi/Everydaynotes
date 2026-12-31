import AppKit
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

    // Test manual memory kind tagging
    var tagged = Ledger()
    tagged.insert("展板主色定为深青", "2026-12-31", false, true, kind: "决定")
    precondition(tagged.notes.first?.kind == "决定")

    // Test structured brief parsing
    let sampleBrief = "晚报\n" + c.ledger.summary(c.day)
    let parsed = ParsedBrief.parse(sampleBrief)
    precondition(
      parsed.badge == "晚报" && parsed.doneCount == 1 && parsed.openCount == 0
        && parsed.doneItems.first == "寄合同")

    // Test note image asset import, safe resolution, preview stripping, alt update and removal
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: 8, pixelsHigh: 8, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let png = rep.representation(using: .png, properties: [:])!
    let rel1 = try NoteAssets.importData(png, day: "2026-12-31", root: u)
    let rel2 = try NoteAssets.importData(png, day: "2026-12-31", root: u)
    precondition(rel1 == rel2 && rel1.hasPrefix("assets/2026-12-31-") && rel1.hasSuffix(".png"))
    precondition(NoteAssets.resolve(rel1, root: u) != nil)
    precondition(NoteAssets.resolve("../etc/passwd", root: u) == nil)
    precondition(NoteAssets.resolve("assets/../secret.png", root: u) == nil)
    precondition(NoteAssets.resolve("assets/nonexistent.png", root: u) == nil)

    let noteMD = "今天看了展厅现场\n\n![现场图](\(rel1))\n\n准备下周确认报价"
    let refs = NoteAssets.extract(from: noteMD, root: u)
    precondition(refs.count == 1 && refs[0].alt == "现场图" && refs[0].relativePath == rel1)
    let preview = NoteAssets.plainPreview(noteMD)
    precondition(preview.imageCount == 1 && !preview.text.contains("assets/") && preview.text.contains("展厅现场"))
    let renamed = NoteAssets.updateAlt(refs[0], newAlt: "展厅[南侧]\n照片", in: noteMD)
    precondition(renamed.contains("![展厅南侧 照片](\(rel1))"))
    let removed = NoteAssets.remove(NoteAssets.extract(from: renamed, root: u)[0], from: renamed)
    precondition(!removed.contains(rel1) && removed.contains("准备下周确认报价"))
    print("Note image assets, Markdown round-trip, path security and brief parser OK")

    // Test Phase 3: Proactive triage, project memory superseding, artifact generation & follow-up state machine
    let pRoot = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: pRoot) }
    let pb = Book(pRoot)
    pb.day = "2026-12-30"
    pb.change { l in
      l.insert("展板决定统一用蓝色背景", "2026-12-28", false, true, kind: "决定")
      l.insert("交春季视觉展完整方案", "2026-12-30", true, true)
      l.tasks[0].due = "2027-01-01 17:00"
      l.insert("整理年底报销单", "2026-12-25", true, true)  // 5-day stalled task
    }
    let oldMemId = pb.ledger.notes[0].id
    let exhibitionTaskId = pb.ledger.tasks.first { $0.text.contains("视觉展") }!.id
    pb.mutateProactive { s in
      s.followUps.append(
        FollowUpItem(
          id: "fu-legal",
          title: "等法务合同审核结果",
          sourceDate: "2026-12-28",
          sourceQuote: "合同发法务了",
          triggerReason: "等待外部反馈",
          checkAfterDate: "2026-12-30",
          lastProgressDate: "2026-12-28",
          state: .needsNudge,
          nudgeNote: "已等待 2 天"
        )
      )
    }

    let eveningNote = """
      想做一个播客自动摘要的浏览器插件，看看现有竞品。
      周四前要交春季视觉展完整方案，包括场地和预算。
      展板改用暖米色配深青字。
      还在等印刷厂发最终报价。
      法务合同审核已经通过了。
      """
    let triage = TriageResult(
      researchJobs: [
        TriageResearchItem(
          title: "播客自动摘要插件竞品调研",
          quote: "想做一个播客自动摘要的浏览器插件",
          objective: "调研现有播客摘要浏览器插件的功能、定价与技术可行性",
          projectName: "播客工具",
          priority: 1
        ),
        TriageResearchItem(
          title: "幻觉条目应被拦截",
          quote: "原文里根本不存在的句子",
          objective: "ignored",
          projectName: "",
          priority: 2
        ),
      ],
      prepJobs: [
        TriagePrepItem(
          title: "春季视觉展方案初稿与预算框",
          quote: "周四前要交春季视觉展完整方案",
          objective: "按暖米色配深青字的最新视觉决定起草方案大纲与预算表",
          linkedTaskId: exhibitionTaskId,
          projectName: "春季视觉展",
          priority: 1
        )
      ],
      followUps: [
        TriageFollowUpItem(
          title: "印刷厂最终报价",
          quote: "还在等印刷厂发最终报价",
          reason: "等待外部反馈",
          checkAfterDate: "2026-12-31",
          linkedTaskId: "",
          projectName: "春季视觉展"
        )
      ],
      resolvedFollowUpIds: ["fu-legal"],
      projectUpdates: [
        TriageProjectUpdate(
          name: "春季视觉展",
          aliases: ["展览", "展板"],
          brief: "筹备中，视觉改为暖米色配深青字，待提交场地与预算方案，等印刷厂报价。",
          openQuestions: ["印刷厂最终报价何时确认"]
        )
      ],
      memorySupersedes: [
        TriageMemorySupersede(
          oldMemoryId: oldMemId,
          newText: "春季视觉展展板配色已由蓝色更新为暖米色配深青字",
          quote: "展板改用暖米色配深青字",
          kind: "决定",
          projectName: "春季视觉展"
        )
      ]
    )

    var copyLedger = pb.ledger
    var stats = TriageMergeStats()
    pb.mutateProactive { store in
      stats = store.applyTriage(triage, date: "2026-12-30", source: eveningNote, ledger: &copyLedger)
      // Idempotency check: re-running same triage adds zero duplicates
      let dup = store.applyTriage(triage, date: "2026-12-30", source: eveningNote, ledger: &copyLedger)
      precondition(dup.queuedResearch == 0 && dup.queuedPrep == 0 && dup.addedFollowUps == 0)
    }
    pb.change { $0 = copyLedger }

    precondition(
      stats.queuedResearch == 1 && stats.queuedPrep == 1 && stats.addedFollowUps == 1
        && stats.resolvedFollowUps == 1 && stats.supersededMemories == 1)
    precondition(pb.ledger.notes.first { $0.id == oldMemId }?.isSuperseded == true)
    precondition(pb.ledger.notes.filter { !$0.isSuperseded }.count == 1)
    let ctx = pb.proactive.buildProjectContext(for: "确认展板打样进度", ledger: pb.ledger, date: "2026-12-31")
    precondition(ctx.contains("春季视觉展") && ctx.contains("暖米色") && !ctx.contains("统一用蓝色背景"))

    // Simulate lid-close interruption recovery + morning completion
    let researchJobId = pb.proactive.jobs.first { $0.kind == .research }!.id
    let prepJobId = pb.proactive.jobs.first { $0.kind == .taskPrep }!.id
    pb.mutateProactive { store in
      if let i = store.jobs.firstIndex(where: { $0.id == researchJobId }) {
        store.jobs[i].status = .running
      }
      store.resetInterruptedJobs()
      precondition(store.jobs.first { $0.id == researchJobId }?.status == .queued)

      try! store.completeJob(
        id: researchJobId,
        result: ArtifactResult(
          summary: "现有播客摘要工具多依赖转录 API，浏览器侧结合字幕/RSS 成本最低。",
          nextStep: "先用 Apple Podcasts/小宇宙链接验证最小原型。",
          markdown: "## 核心发现\n\n- 方案对比完成",
          citations: ["https://example.com/podcast-study", "javascript:alert(1)"]
        ),
        web: true,
        root: pRoot
      )
      try! store.completeJob(
        id: prepJobId,
        result: ArtifactResult(
          summary: "已按暖米色+深青字配色备好方案大纲与预算模板。",
          nextStep: "补齐场地报价数字后即可发出。",
          markdown: "## 方案框架\n\n- 场地\n- 预算【待补】",
          citations: ["https://should-be-stripped-offline.example"]
        ),
        web: false,
        root: pRoot
      )
    }

    let rJob = pb.proactive.jobs.first { $0.id == researchJobId }!
    let pJob = pb.proactive.jobs.first { $0.id == prepJobId }!
    precondition(rJob.citations == ["https://example.com/podcast-study"])
    precondition(pJob.citations.isEmpty)
    precondition(ProactiveStore.resolveArtifact(rJob.artifactPath!, root: pRoot) != nil)
    precondition(ProactiveStore.resolveArtifact("成果/../secret.md", root: pRoot) == nil)
    precondition(pb.proactive.readyArtifact(forTask: exhibitionTaskId)?.id == prepJobId)

    // Next morning evaluation: follow-ups, quiet ribbon dismiss, snooze, mute & persistence
    pb.day = "2026-12-31"
    pb.refreshLocalFollowUps()
    precondition(pb.proactive.shouldShowRibbon)
    precondition(
      pb.proactive.ribbonSummary.contains("1 项调研") && pb.proactive.ribbonSummary.contains("1 份初稿")
        && pb.proactive.ribbonSummary.contains("待跟进"))
    pb.mutateProactive { $0.dismissRibbon() }
    precondition(!pb.proactive.shouldShowRibbon)

    let printFollowUpId = pb.proactive.followUps.first { $0.title.contains("印刷厂") }!.id
    precondition(pb.proactive.followUps.first { $0.id == printFollowUpId }?.state == .needsNudge)
    pb.mutateProactive { $0.snoozeFollowUp(printFollowUpId, days: 3, today: "2026-12-31") }
    precondition(pb.proactive.followUps.first { $0.id == printFollowUpId }?.state == .snoozed)
    pb.mutateProactive { $0.evaluateFollowUps(today: "2027-01-03", tasks: pb.ledger.tasks) }
    precondition(pb.proactive.followUps.first { $0.id == printFollowUpId }?.state == .needsNudge)

    pb.mutateProactive { $0.muteFollowUp(printFollowUpId) }
    precondition(pb.proactive.isMuted("印刷厂最终报价"))

    // Persistence reload check
    let reloaded = Book(pRoot)
    precondition(
      reloaded.proactive.projects.count >= 1 && reloaded.proactive.readyJobs.count == 2
        && reloaded.proactive.isMuted("印刷厂最终报价")
        && reloaded.ledger.notes.first { $0.id == oldMemId }?.isSuperseded == true)
    print("Proactive research, project memory graph, follow-up state machine and persistence OK")
  }
}
