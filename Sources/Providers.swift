import Foundation
import Security

enum Mode: String, Codable, CaseIterable {
  case codex = "ChatGPT"
  case agy = "Gemini"
  case api = "API 密钥"
  case local = "纯本地"
}
enum Provider: String, Codable, CaseIterable {
  case openai = "OpenAI · GPT"
  case gemini = "Google · Gemini"
  case grok = "xAI · Grok"
  case claude = "Anthropic · Claude"
  case custom = "自定义 · OpenAI 兼容"
  var model: String {
    switch self {
    case .openai: return "gpt-5-mini"
    case .gemini: return "gemini-3.8-flash"
    case .grok: return "grok-4.7"
    case .claude: return "claude-sonnet-5-6"
    case .custom: return ""
    }
  }
  var console: String {
    switch self {
    case .openai: return "https://platform.openai.com/api-keys"
    case .gemini: return "https://aistudio.google.com/apikey"
    case .grok: return "https://console.x.ai/"
    case .claude: return "https://platform.claude.com/settings/keys"
    case .custom: return ""
    }
  }
}
struct AIProblem: LocalizedError {
  let info: String
  init(_ message: String) { info = message }
  var errorDescription: String? { info }
  static func description(_ error: Error) -> String {
    if let e = error as? AIProblem { return e.info }
    if let e = error as? URLError {
      return e.code == .timedOut ? "连接超时，请稍后重试" : "网络或证书异常，请检查服务地址与网络"
    }
    if error is DecodingError { return "模型返回格式不符，请检查结构化输出支持" }
    return "操作失败，请检查服务、权限及剩余额度"
  }
}
struct AIConfig: Codable, Equatable {
  var mode: Mode = .local
  var agyModel: String?
  var provider: Provider = .openai
  var models = [String: String]()
  var base = ""
  var web = true
  var model: String {
    get { models[provider.rawValue] ?? provider.model }
    set { models[provider.rawValue] = newValue.trimmingCharacters(in: .whitespacesAndNewlines) }
  }
  var label: String {
    switch mode {
    case .codex: return "Codex"
    case .agy: return "Gemini"
    case .local: return "纯本地"
    case .api: return provider.rawValue.components(separatedBy: " · ").last ?? "API"
    }
  }
  static func load() -> Self {
    if let data = defaults.data(forKey: "assistantConfig") {
      return (try? JSONDecoder().decode(Self.self, from: data)) ?? Self()
    }
    var c = Self()
    if Bundle.main.object(forInfoDictionaryKey: "ExistingAutoMode") != nil
      || defaults.object(forKey: "auto") as? Bool == true
    {
      c.mode = .codex
    }
    return c
  }
  var account: String { provider == .custom ? "custom." + digest(base) : provider.rawValue }
  func endpoint() throws -> URL {
    let target: String
    switch provider {
    case .openai: target = "https://api.openai.com/v1/chat/completions"
    case .gemini:
      target =
        "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent"
    case .claude: target = "https://api.anthropic.com/v1/messages"
    case .grok: target = "https://api.x.ai/v1/responses"
    case .custom:
      guard let u = URLComponents(string: base), u.scheme == "https", let host = u.host,
        !host.isEmpty, u.user == nil, u.password == nil, u.query == nil, u.fragment == nil
      else { throw AIProblem("请填写 HTTPS Base URL，不包含密钥、参数或用户名") }
      let clean = base.hasSuffix("/") ? String(base.dropLast()) : base
      target = clean.hasSuffix("/chat/completions") ? clean : clean + "/chat/completions"
    }
    guard !model.isEmpty, model.count < 200,
      model.range(of: "^[A-Za-z0-9_.:/-]+$", options: .regularExpression) != nil,
      provider != .gemini || !model.contains("/"), let url = URL(string: target)
    else { throw AIProblem("请输入有效的模型 ID") }
    return url
  }
}
enum Vault {
  static func query(_ id: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "everydaynotes.tests") + ".ai",
      kSecAttrAccount as String: id,
    ]
  }
  static func read(_ id: String) throws -> String {
    var q = query(id)
    q[kSecReturnData as String] = true
    var out: CFTypeRef?
    let rc = SecItemCopyMatching(q as CFDictionary, &out)
    if rc == errSecItemNotFound { throw AIProblem("请先填写此服务的 API Key") }
    guard rc == errSecSuccess, let d = out as? Data, let key = String(data: d, encoding: .utf8)
    else { throw AIProblem("无法读取钥匙串，请允许访问") }
    return key
  }
  static func save(_ id: String, _ key: String) throws {
    var q = query(id)
    let change = [kSecValueData as String: Data(key.utf8)]
    var rc = SecItemUpdate(q as CFDictionary, change as CFDictionary)
    if rc == errSecItemNotFound {
      q[kSecValueData as String] = Data(key.utf8)
      rc = SecItemAdd(q as CFDictionary, nil)
    }
    guard rc == errSecSuccess else { throw AIProblem("钥匙串写入失败，未保存设置") }
  }
  static func remove(_ id: String) throws {
    let rc = SecItemDelete(query(id) as CFDictionary)
    guard rc == errSecSuccess || rc == errSecItemNotFound else { throw AIProblem("钥匙串删除失败") }
  }
}
final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping @Sendable (URLRequest?) -> Void
  ) { completionHandler(nil) }
}
enum Assistant {
  typealias Obj = [String: Any]
  static let paths = [
    "/opt/homebrew/bin/codex", "/usr/local/bin/codex",
    "/Applications/Codex.app/Contents/Resources/codex",
    fm.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/codex").path,
  ]
  static var cli: String? { paths.first { fm.isExecutableFile(atPath: $0) } }
  static func login() throws -> String {
    guard let cli else { throw AIProblem("未找到 Codex，请先安装") }
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: cli)
    p.arguments = ["login", "status"]
    p.standardOutput = pipe
    p.standardError = pipe
    p.currentDirectoryURL = fm.temporaryDirectory
    try p.run()
    DispatchQueue.global().asyncAfter(deadline: .now() + 12) { if p.isRunning { p.terminate() } }
    let result = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw AIProblem("Codex 未登录或登录已过期") }
    return result.localizedCaseInsensitiveContains("ChatGPT") ? "ChatGPT 已登录" : "Codex 已登录"
  }
  static func request(
    _ config: AIConfig, _ key: String, _ prompt: String, schema schemaString: String = Extract.schema
  ) throws -> URLRequest {
    let url = try config.endpoint()
    guard !key.isEmpty, !key.contains(where: { $0.isWhitespace || $0.isNewline }) else {
      throw AIProblem("请检查 API Key")
    }
    var req = URLRequest(url: url, timeoutInterval: 120)
    req.httpMethod = "POST"
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    let schema = try JSONSerialization.jsonObject(with: Data(schemaString.utf8))
    let message =
      prompt + "\n必须仅输出符合下列 JSON Schema 的 JSON 对象，不要代码围栏。无联网工具，禁止声称已检索网页或虚构引用。\n" + schemaString
    let messages = [["role": "user", "content": message]]
    var body: Obj = ["model": config.model, "messages": messages]
    switch config.provider {
    case .gemini:
      req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
      body = [
        "contents": [["parts": [["text": message]]]],
        "generationConfig": ["responseMimeType": "application/json", "responseJsonSchema": schema]
          as Obj,
      ]
    case .claude:
      req.setValue(key, forHTTPHeaderField: "x-api-key")
      req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
      body["max_tokens"] = 8192
      body["output_config"] = ["format": ["type": "json_schema", "schema": schema] as Obj]
    case .openai, .grok, .custom:
      req.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
      let format: Obj = ["name": "daily_note", "strict": true, "schema": schema]
      if config.provider == .openai {
        body["response_format"] = ["type": "json_schema", "json_schema": format] as Obj
        body["store"] = false
      }
      if config.provider == .grok {
        var grok = format
        grok["type"] = "json_schema"
        body = ["model": config.model, "input": messages, "text": ["format": grok], "store": false]
      }
    }
    req.httpBody = try JSONSerialization.data(withJSONObject: body)
    return req
  }
  static func parse(_ provider: Provider, _ data: Data, _ status: Int) throws -> String {
    switch status {
    case 200...299: break
    case 300...399: throw AIProblem("已阻止接口重定向，请使用最终地址")
    case 401, 403: throw AIProblem("密钥无效或账号没有模型权限")
    case 402: throw AIProblem("账户余额不足")
    case 404: throw AIProblem("模型或接口不存在，请检查模型 ID")
    case 429: throw AIProblem("额度不足或请求过于频繁")
    case 400, 422: throw AIProblem("模型或请求格式不兼容，请检查模型 ID 和结构化输出支持")
    default: throw AIProblem("服务请求失败（HTTP " + String(status) + "）")
    }
    guard let o = try JSONSerialization.jsonObject(with: data) as? Obj else {
      throw AIProblem("无法读取 API 响应")
    }
    let text: String?
    switch provider {
    case .gemini:
      let content = (o["candidates"] as? [Obj])?.first?["content"] as? Obj
      text = (content?["parts"] as? [Obj])?.filter { $0["thought"] as? Bool != true }.compactMap {
        $0["text"] as? String
      }.joined()
    case .grok:
      text = (o["output"] as? [Obj])?.flatMap { $0["content"] as? [Obj] ?? [] }.filter {
        $0["type"] as? String == "output_text"
      }.compactMap { $0["text"] as? String }.joined()
    case .claude:
      text = (o["content"] as? [Obj])?.filter { $0["type"] as? String == "text" }.compactMap {
        $0["text"] as? String
      }.joined()
    default:
      let message = (o["choices"] as? [Obj])?.first?["message"] as? Obj
      text = message?["content"] as? String
    }
    guard let t = text, let left = t.firstIndex(of: "{"), let right = t.lastIndex(of: "}"),
      left < right
    else { throw AIProblem("未收到结构化结果，请更换模型") }
    return String(t[left...right])
  }
  static func run(_ config: AIConfig, _ prompt: String, web: Bool = false, secret: String = "")
    async throws -> Extract
  {
    try await runStructured(
      config, prompt, schema: Extract.schema, as: Extract.self, web: web, secret: secret)
  }
  static func runStructured<T: Decodable>(
    _ config: AIConfig,
    _ prompt: String,
    schema: String,
    as type: T.Type,
    web: Bool = false,
    secret: String = ""
  ) async throws -> T {
    let raw: String
    switch config.mode {
    case .local: throw AIProblem("纯本地模式不发送笔记")
    case .agy:
      return try await Task.detached {
        try Antigravity.runStructured(prompt, model: config.agyModel, schema: schema, as: type)
      }.value
    case .codex:
      raw = try await Task.detached {
        _ = try login()
        return try research(prompt, web && config.web, schema: schema)
      }.value
    case .api:
      let key = try secret.isEmpty ? Vault.read(config.account) : secret
      let req = try request(config, key, prompt, schema: schema)
      let cfg = URLSessionConfiguration.ephemeral
      cfg.httpCookieStorage = nil
      cfg.urlCredentialStorage = nil
      cfg.urlCache = nil
      let session = URLSession(configuration: cfg, delegate: NoRedirect(), delegateQueue: nil)
      defer { session.invalidateAndCancel() }
      let (data, response) = try await session.data(for: req)
      raw = try parse(config.provider, data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
    return try JSONDecoder().decode(T.self, from: Data(raw.utf8))
  }
}
