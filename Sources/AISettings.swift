import AppKit
import SwiftUI

extension Book {
  func checkLogin() {
    guard ai.mode == .codex || ai.mode == .agy else { return }
    let mode = ai.mode
    Task {
      let state = await Task.detached {
        do { return try mode == .agy ? Antigravity.login() : Assistant.login() } catch {
          return AIProblem.description(error)
        }
      }.value
      if ai.mode == mode && health.isEmpty {
        health = state
        if !state.contains("已登录") { issue = state }
      }
    }
  }
  func applyAI(_ c: AIConfig, _ automatic: Bool, _ tested: Bool) throws {
    let encoded = try JSONEncoder().encode(c)
    defaults.set(encoded, forKey: "assistantConfig")
    ai = c
    health = tested ? "连接测试通过" : ""
    issue = ""
    status = ""
    nextTry = .distantPast
    if c.mode == .local {
      weather = "离线"
      lastWeather = .distantPast
    }
    settingsOpen = false
    auto = c.mode != .local && automatic
    checkLogin()
  }
}

struct AISettings: View {
  @ObservedObject var b: Book
  @State var c: AIConfig
  @State var automatic: Bool
  @State var proactiveOn: Bool
  @State var secret = ""
  @State var result = ""
  @State var testing = false
  @State var passed = false
  @State var failed = false
  @State var deleting = false
  @State var available = [String]()
  @State var loginProcess: Process?

  init(b: Book) {
    self.b = b
    _c = State(initialValue: b.ai)
    _automatic = State(initialValue: b.auto && b.ai.mode != .local)
    _proactiveOn = State(initialValue: b.proactiveEnabled)
  }

  var key: String { secret.trimmingCharacters(in: .whitespacesAndNewlines) }
  var locked: Bool { testing || loginProcess != nil }

  func reset() {
    result = ""
    passed = false
    failed = false
  }
  func reportError(_ e: Error) {
    failed = true
    passed = false
    result = AIProblem.description(e)
  }
  func test() {
    reset()
    testing = true
    let snapshot = c
    let token = key
    Task {
      defer { testing = false }
      do {
        let answer = try await Assistant.run(
          snapshot, "这是一条连接测试，不使用任何工具。只输出 JSON，report 填 OK，tasks 和 memories 填空数组。", secret: token)
        guard !answer.report.isEmpty else { throw AIProblem("模型没有返回测试报告") }
        passed = true
        result = "连接正常 · 已返回结构化结果"
      } catch { reportError(error) }
    }
  }
  func inspect() {
    reset()
    testing = true
    Task {
      defer { testing = false }
      do {
        if c.mode == .agy {
          result = try await Task.detached { try Antigravity.login() }.value
        } else {
          result = try await Task.detached { try Assistant.login() }.value
        }
      } catch {
        reportError(error)
      }
    }
  }
  func login() {
    guard let cli = c.mode == .agy ? Antigravity.cli : Assistant.cli else { return }
    reset()
    let p = Process()
    p.executableURL = URL(fileURLWithPath: cli)
    p.arguments = ["login"]
    p.currentDirectoryURL = fm.temporaryDirectory
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    p.terminationHandler = { _ in
      DispatchQueue.main.async {
        if loginProcess === p {
          loginProcess = nil
          inspect()
        }
      }
    }
    do {
      try p.run()
      loginProcess = p
      result =
        c.mode == .agy
        ? "请在浏览器完成 Google 登录（或终端运行 agy login）"
        : "请在浏览器完成登录（或终端运行 codex login）"
    } catch { reportError(error) }
  }
  func save() {
    do {
      if c.mode == .agy && !passed && (c != b.ai || (automatic && !b.auto)) {
        throw AIProblem("首次启用或切换 Gemini 模型前，请先测试连接。")
      }
      if c.mode == .api {
        _ = try c.endpoint()
        if automatic && !passed && (c != b.ai || !key.isEmpty || !b.auto) {
          throw AIProblem("开启自动整理前，请先测试此服务。")
        }
        if key.isEmpty {
          _ = try Vault.read(c.account)
        } else {
          _ = try Assistant.request(c, key, "")
          try Vault.save(c.account, key)
        }
      }
      b.proactiveEnabled = proactiveOn
      try b.applyAI(c, automatic, passed)
    } catch { reportError(error) }
  }

  var geminiPane: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Antigravity CLI").font(.system(size: 13, weight: .semibold))
        Spacer()
        Link(
          "安装说明 ↗",
          destination: URL(string: "https://antigravity.google/docs/install/?tab=cli")!
        )
        .font(.system(size: 11.5))
        .foregroundStyle(rust)
      }
      if let cli = Antigravity.cli {
        Text(cli)
          .font(.system(size: 11, design: .monospaced))
          .foregroundStyle(PaperPalette.inkMuted)
          .textSelection(.enabled)
        HStack(spacing: 8) {
          PaperSecondaryButton(title: "浏览器登录", disabled: locked) { login() }
          PaperSecondaryButton(title: "检测状态", disabled: locked) { inspect() }
          PaperSecondaryButton(title: "读取模型", disabled: locked) {
            reset()
            testing = true
            Task {
              defer { testing = false }
              do {
                available = try await Task.detached { try Antigravity.models() }.value
                result = "已读取 \(available.count) 个可用模型"
              } catch { reportError(error) }
            }
          }
        }
        HStack(spacing: 10) {
          Text("模型").font(.system(size: 12)).foregroundStyle(PaperPalette.inkMuted)
          Picker("", selection: $c.agyModel) {
            Text("自动选择").tag(String?.none)
            ForEach(Array(Set(available + [c.agyModel].compactMap { $0 })).sorted(), id: \.self) {
              id in Text(id).tag(Optional(id))
            }
          }
          .labelsHidden()
          .pickerStyle(.menu)
          .tint(ink)
          Spacer()
        }
        Text("使用本机官方 CLI，不支持网页调研。")
          .font(.system(size: 11))
          .foregroundStyle(PaperPalette.inkFaint)
      } else {
        Text("未检测到 agy，安装后重新打开即可登录。")
          .font(.system(size: 12))
          .foregroundStyle(PaperPalette.inkMuted)
      }
    }
    .paperCard(radius: 10, padding: 13, solid: true)
  }

  var codexPane: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Codex CLI").font(.system(size: 13, weight: .semibold))
        Spacer()
        Link("登录帮助 ↗", destination: URL(string: "https://developers.openai.com/codex/auth/")!)
          .font(.system(size: 11.5))
          .foregroundStyle(rust)
      }
      if let cli = Assistant.cli {
        Text(cli)
          .font(.system(size: 11, design: .monospaced))
          .foregroundStyle(PaperPalette.inkMuted)
          .textSelection(.enabled)
        HStack(spacing: 8) {
          PaperSecondaryButton(title: "浏览器登录", disabled: locked) { login() }
          PaperSecondaryButton(title: "检测状态", disabled: locked) { inspect() }
        }
        PaperDivider()
        Toggle(isOn: $c.web) {
          Text("整理时允许检索公开网页").font(.system(size: 12.5))
        }
        .toggleStyle(.switch)
        .controlSize(.small)
      } else {
        Text("未检测到 Codex，安装后重新打开。")
          .font(.system(size: 12))
          .foregroundStyle(PaperPalette.inkMuted)
        Text("brew install --cask codex")
          .font(.system(size: 11.5, design: .monospaced))
          .padding(.horizontal, 9)
          .padding(.vertical, 6)
          .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 6))
          .textSelection(.enabled)
      }
    }
    .paperCard(radius: 10, padding: 13, solid: true)
  }

  var apiPane: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 8) {
        Text("服务商").font(.system(size: 12)).foregroundStyle(PaperPalette.inkMuted)
        Picker("", selection: $c.provider) {
          ForEach(Provider.allCases, id: \.self) { p in Text(p.rawValue).tag(p) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .tint(ink)
        Spacer()
        if let url = URL(string: c.provider.console), c.provider != .custom {
          Link("获取密钥 ↗", destination: url)
            .font(.system(size: 11.5))
            .foregroundStyle(rust)
        }
      }
      if c.provider == .custom {
        PaperField(placeholder: "https://example.com/v1", text: $c.base, monospace: true)
      }
      HStack(spacing: 7) {
        PaperField(placeholder: "模型 ID", text: $c.model, monospace: true)
          .autocorrectionDisabled()
        if c.provider != .custom {
          PaperSecondaryButton(title: "默认") { c.model = c.provider.model }
        }
      }
      PaperField(placeholder: "API Key（已存则留空沿用）", text: $secret, secure: true)
      HStack {
        Text("密钥存于本机钥匙串 · 暂不含联网搜索")
          .font(.system(size: 11))
          .foregroundStyle(PaperPalette.inkFaint)
        Spacer()
        Button("移除密钥") { deleting = true }
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(PaperPalette.danger)
      }
    }
    .paperCard(radius: 10, padding: 13, solid: true)
  }

  var localPane: some View {
    HStack(alignment: .top, spacing: 11) {
      Image(systemName: "internaldrive")
        .font(.system(size: 17))
        .foregroundStyle(PaperPalette.sage)
        .padding(.top, 2)
      VStack(alignment: .leading, spacing: 4) {
        Text("纯本地模式").font(.system(size: 13, weight: .semibold))
        Text("不发起外部 AI 或天气请求，保留随记、日历、待办、记忆与本地汇报。")
          .font(.system(size: 12))
          .foregroundStyle(PaperPalette.inkMuted)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .paperCard(radius: 10, padding: 13, solid: true)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .center) {
        VStack(alignment: .leading, spacing: 2) {
          Text("整理与模型")
            .font(.system(size: 17, weight: .semibold, design: .serif))
          Text("选择随记整理所用的连接方式")
            .font(.system(size: 11.5))
            .foregroundStyle(PaperPalette.inkMuted)
        }
        Spacer()
        PaperIconButton(systemName: "xmark", helpText: "关闭") {
          if loginProcess == nil { b.settingsOpen = false }
        }
        .disabled(loginProcess != nil)
      }

      PaperSegment(
        items: Mode.allCases.map { ($0, $0.rawValue) },
        selection: $c.mode,
        disabled: locked
      )

      Group {
        if c.mode == .local {
          localPane
        } else {
          if c.mode == .codex {
            codexPane
          } else if c.mode == .agy {
            geminiPane
          } else {
            apiPane
          }
          VStack(alignment: .leading, spacing: 7) {
            Toggle(isOn: $automatic) {
              Text("停笔 10 分钟后自动整理").font(.system(size: 12.5, weight: .medium))
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            Toggle(isOn: $proactiveOn) {
              Text("静置与唤醒时主动调研、起草初稿并持续跟进").font(.system(size: 12.5))
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .disabled(!automatic)
            Text("整理与主动准备仅读取本地笔记和相关记忆，不会对外发送消息；连接测试仅发固定样例。")
              .font(.system(size: 11))
              .foregroundStyle(PaperPalette.inkFaint)
          }
          .padding(.horizontal, 2)
        }
      }
      .disabled(locked)

      if !b.issue.isEmpty && !passed && c == b.ai {
        statusBanner("上次异常 · " + b.issue, fg: PaperPalette.danger, bg: PaperPalette.dangerSoft)
      }
      if !result.isEmpty {
        statusBanner(
          result,
          fg: failed ? PaperPalette.danger : (passed ? PaperPalette.sage : ink),
          bg: failed ? PaperPalette.dangerSoft : (passed ? PaperPalette.sageSoft : PaperPalette.well)
        )
      }
      if b.busy {
        statusBanner("正在整理中，完成后可修改配置。", fg: PaperPalette.amber, bg: PaperPalette.amberSoft)
      }

      PaperDivider()

      HStack(spacing: 8) {
        if loginProcess != nil {
          PaperSecondaryButton(title: "取消登录", accent: PaperPalette.danger, fill: PaperPalette.dangerSoft) {
            let p = loginProcess
            loginProcess = nil
            p?.terminate()
            reset()
          }
        } else if c.mode != .local {
          PaperSecondaryButton(
            title: testing ? "检测中…" : "测试连接",
            disabled: testing || b.busy
          ) { test() }
        }
        Spacer()
        PaperSecondaryButton(title: "取消", disabled: loginProcess != nil) {
          b.settingsOpen = false
        }
        PaperPrimaryButton(
          title: "保存",
          disabled: testing || b.busy || loginProcess != nil
        ) { save() }
      }
    }
    .padding(20)
    .frame(width: 428)
    .fixedSize(horizontal: false, vertical: true)
    .background(PaperPalette.paper)
    .foregroundStyle(ink)
    .buttonStyle(.plain)
    .tint(rust)
    .environment(\.colorScheme, .light)
    .onAppear { if c.mode == .agy || c.mode == .codex { inspect() } }
    .onChange(of: c.mode) { _, m in
      secret = ""
      automatic = false
      reset()
      if m == .agy || m == .codex { inspect() }
    }
    .onChange(of: c.agyModel) { _, _ in reset() }
    .onChange(of: c.provider) { _, _ in
      secret = ""
      automatic = false
      reset()
    }
    .onChange(of: c.base) { _, _ in
      secret = ""
      automatic = false
      reset()
    }
    .onChange(of: c.model) { _, _ in reset() }
    .onChange(of: secret) { _, _ in reset() }
    .alert("移除该服务的本地密钥？", isPresented: $deleting) {
      Button("取消", role: .cancel) {}
      Button("移除", role: .destructive) {
        do {
          try Vault.remove(c.account)
          secret = ""
          reset()
          if b.ai.mode == .api && b.ai.account == c.account {
            b.auto = false
            b.health = ""
            b.issue = "密钥已移除"
          }
          result = "已移除钥匙串中的密钥"
        } catch { reportError(error) }
      }
    }
  }

  private func statusBanner(_ message: String, fg: Color, bg: Color) -> some View {
    Text(message)
      .font(.system(size: 11.5))
      .foregroundStyle(fg)
      .textSelection(.enabled)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 10)
      .padding(.vertical, 8)
      .background(bg, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
  }
}
