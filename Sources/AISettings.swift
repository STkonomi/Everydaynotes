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
  }
  var key: String { secret.trimmingCharacters(in: .whitespacesAndNewlines) }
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
        result = "测试成功 · 已收到有效的结构化结果"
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
          result = try await Task.detached { try Assistant.login() }.value + " · 可测试连接"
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
        ? "请在浏览器登录 Google。若未打开，在终端运行 agy login。" : "请在浏览器完成登录。若未打开，请在终端运行 codex login。"
    } catch { reportError(error) }
  }
  func save() {
    do {
      if c.mode == .agy && !passed && (c != b.ai || (automatic && !b.auto)) {
        throw AIProblem("请先测试 Gemini 连接，再保存。")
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
      try b.applyAI(c, automatic, passed)
    } catch { reportError(error) }
  }
  var geminiPane: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text("通过 Antigravity 登录 Google").bold()
      if let cli = Antigravity.cli {
        Text(cli).font(.caption.monospaced()).textSelection(.enabled)
        HStack {
          Button("浏览器登录") { login() }
          Button("检测登录") { inspect() }
          Button("读取模型") {
            reset()
            testing = true
            Task {
              defer { testing = false }
              do {
                available = try await Task.detached { try Antigravity.models() }.value
                result = "已读取 " + String(available.count) + " 个 Gemini 模型"
              } catch { reportError(error) }
            }
          }
        }
        Picker("模型", selection: $c.agyModel) {
          Text("自动选择可用 Gemini").tag(String?.none)
          ForEach(Array(Set(available + [c.agyModel].compactMap { $0 })).sorted(), id: \.self) {
            id in Text(id).tag(Optional(id))
          }
        }
        Text("仅使用本机官方 CLI。占用 Antigravity 额度，可能保留会话记录。此模式不提供网页调研。").font(.caption).foregroundStyle(
          .secondary)
      } else {
        Text("未检测到 agy，需单独安装官方 CLI。安装后重新打开设置。")
      }
      Link(
        "Antigravity CLI 安装与登录 ↗",
        destination: URL(string: "https://antigravity.google/docs/install/?tab=cli")!)
    }
  }
  var codexPane: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("使用本机 Codex 登录").bold()
      Text("通过 ChatGPT 账号使用 Codex 额度，也可沿用 CLI 当前的登录方式。").font(.caption).foregroundStyle(.secondary)
      if let cli = Assistant.cli {
        Text(cli).font(.caption.monospaced()).textSelection(.enabled)
        HStack {
          Button("浏览器登录") { login() }
          Button("检测登录") { inspect() }
          Link("登录帮助", destination: URL(string: "https://developers.openai.com/codex/auth/")!)
        }
        Toggle("整理时允许搜索公开网页", isOn: $c.web)
      } else {
        Text("未检测到 Codex。安装后重新打开设置，再登录 ChatGPT。")
        Link("查看官方安装说明", destination: URL(string: "https://github.com/openai/codex")!)
        Text("brew install --cask codex").font(.callout.monospaced()).textSelection(.enabled)
      }
    }
  }
  var apiPane: some View {
    VStack(alignment: .leading, spacing: 10) {
      Picker("服务商", selection: $c.provider) {
        ForEach(Provider.allCases, id: \.self) { p in Text(p.rawValue).tag(p) }
      }
      if c.provider == .custom {
        TextField("https://example.com/v1", text: $c.base)
        Text("仅使用可信的 HTTPS 地址，将调用 /chat/completions。").font(.caption)
      }
      HStack {
        Text("模型 ID")
        TextField("填入服务商提供的模型 ID", text: $c.model).autocorrectionDisabled()
        if c.provider != .custom { Button("重置") { c.model = c.provider.model } }
      }
      SecureField("API Key · 已保存时留空沿用", text: $secret)
      HStack {
        if let url = URL(string: c.provider.console), c.provider != .custom {
          Link("获取 API Key ↗", destination: url)
        }
        Spacer()
        Button("删除已存密钥") { deleting = true }.foregroundStyle(.red)
      }
      Text("密钥仅存入本机钥匙串。API 由服务商独立计费，当前模式不调用联网搜索。模型 ID 可按账号权限修改。").font(.caption).foregroundStyle(
        .secondary)
    }.textFieldStyle(.roundedBorder)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        Image(systemName: "sparkles").foregroundStyle(rust)
        Text("AI 设置中心").font(.title2.bold())
        Spacer()
        Text("随心记").foregroundStyle(.secondary)
      }
      Picker("模式", selection: $c.mode) {
        ForEach(Mode.allCases, id: \.self) { m in Text(m.rawValue).tag(m) }
      }.labelsHidden().pickerStyle(.segmented).disabled(testing || loginProcess != nil)
      Group {
        if c.mode == .local {
          Label("仅保存在这台 Mac", systemImage: "internaldrive").font(.headline)
          Text("停止 AI 请求、联网搜索和天气更新。仍可写随记、管理待办与记忆、查看已有报告和本地汇报。桌面文件夹可能由系统同步。")
        } else {
          if c.mode == .codex { codexPane } else if c.mode == .agy { geminiPane } else { apiPane }
          Divider()
          Toggle("停笔 10 分钟后自动整理", isOn: $automatic)
          Text("整理会向所选服务发送笔记、相关记忆、待办和历史摘要。开启自动整理还会补处理旧笔记与手动待办。测试只发送固定样例，可能消耗额度。").font(.caption)
            .foregroundStyle(.secondary)
        }
      }.disabled(testing || loginProcess != nil)
      if !b.issue.isEmpty && !passed && c == b.ai {
        Text("上次请求 · " + b.issue).foregroundStyle(.red).font(.callout)
      }
      if !result.isEmpty {
        Text(result).font(.callout).foregroundColor(failed ? .red : ink).textSelection(.enabled)
      }
      if b.busy { Text("正在整理，完成后可以更改配置。").foregroundStyle(.secondary) }
      HStack {
        if loginProcess != nil {
          Button("取消登录") {
            let p = loginProcess
            loginProcess = nil
            p?.terminate()
            reset()
          }
        } else if c.mode != .local {
          Button(testing ? "检测中…" : "测试连接") { test() }.disabled(testing || b.busy)
        }
        Spacer()
        Button("取消") { b.settingsOpen = false }.disabled(loginProcess != nil)
        Button("保存") { save() }.buttonStyle(.borderedProminent).disabled(
          testing || b.busy || loginProcess != nil)
      }
    }.padding(22).frame(width: 420).fixedSize(horizontal: false, vertical: true).buttonStyle(
      .bordered
    ).tint(ink).foregroundColor(ink).background(Color(red: 1, green: 0.986, blue: 0.949))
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
      .alert("删除该服务的本地密钥？", isPresented: $deleting) {
        Button("取消", role: .cancel) {}
        Button("删除", role: .destructive) {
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
}
