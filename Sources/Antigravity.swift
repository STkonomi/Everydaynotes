import Foundation

enum Antigravity {
  static var cli: String? {
    let paths = [
      fm.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/agy").path,
      "/opt/homebrew/bin/agy", "/usr/local/bin/agy",
    ]
    return paths.first { fm.isExecutableFile(atPath: $0) }
  }
  static func invoke(_ args: [String], input: Data? = nil, timeout: Int = 30) throws -> Data {
    guard let cli else { throw AIProblem("请先安装官方 Antigravity CLI") }
    let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(
      at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? fm.removeItem(at: dir) }
    let p = Process()
    let output = Pipe()
    let pipe = Pipe()
    p.currentDirectoryURL = dir
    p.executableURL = URL(fileURLWithPath: cli)
    p.arguments = args
    p.standardInput = pipe
    p.standardOutput = output
    p.standardError = FileHandle.nullDevice
    try p.run()
    DispatchQueue.global().asyncAfter(deadline: .now() + Double(timeout)) {
      if p.isRunning { p.terminate() }
    }
    DispatchQueue.global().async {
      if let input { try? pipe.fileHandleForWriting.write(contentsOf: input) }
      try? pipe.fileHandleForWriting.close()
    }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else {
      if args.first == "login" { throw AIProblem("Antigravity 未登录或认证失效，请登录 Google") }
      throw AIProblem("Antigravity 执行失败，请检查网络、模型权限、额度与 CLI 版本")
    }
    return data
  }
  static func login() throws -> String {
    _ = try invoke(["login", "--status"])
    return "Google · Antigravity 已登录"
  }
  static func models() throws -> [String] {
    let data = try invoke(["models"], timeout: 55)
    let ids = String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap {
      $0.split(whereSeparator: { $0.isWhitespace }).first.map(String.init)
    }.filter { valid($0) }
    guard !ids.isEmpty else { throw AIProblem("未获取到可用 Gemini 模型，请检查 Google 账号和网络") }
    return ids
  }
  static func valid(_ id: String) -> Bool {
    id.range(of: "^gemini-[a-zA-Z0-9._-]+$", options: .regularExpression) != nil
  }
  static func decode(_ data: Data) throws -> Extract {
    try decodeStructured(data, as: Extract.self)
  }
  static func decodeStructured<T: Decodable>(_ data: Data, as type: T.Type) throws -> T {
    for line in data.split(separator: 10).reversed() {
      guard let obj = try? JSONSerialization.jsonObject(with: Data(line)) as? [String: Any],
        obj["event"] as? String == "result", let r = obj["result"] as? [String: Any]
      else { continue }
      guard r["status"] as? String == "SUCCESS",
        let payload = r["structured_output"] as? [String: Any]
      else { throw AIProblem("Gemini 没有返回完整结果，请检查模型或额度") }
      return try JSONDecoder().decode(
        T.self, from: JSONSerialization.data(withJSONObject: payload))
    }
    throw AIProblem("未收到结构化结果，请更新 Antigravity CLI")
  }
  static func run(_ prompt: String, model: String?) throws -> Extract {
    try runStructured(prompt, model: model, schema: Extract.schema, as: Extract.self)
  }
  static func runStructured<T: Decodable>(
    _ prompt: String, model: String?, schema: String, as type: T.Type
  ) throws -> T {
    _ = try login()
    let id: String
    if let model, !model.isEmpty {
      id = model
    } else {
      let available = try models()
      id = available.first(where: { $0.hasSuffix("-low") }) ?? available[0]
    }
    guard valid(id) else { throw AIProblem("请重新选择 Gemini 模型") }
    let deny = [
      "read_file(*)", "write_file(*)", "command(*)", "read_url(*)", "execute_url(*)",
      "download_url(*)", "mcp(*)",
    ]
    let settings = try JSONSerialization.data(withJSONObject: ["permissions": ["deny": deny]])
    let args = [
      "--model", id, "--input-format", "stream-json", "--output-format", "stream-json",
      "--disable-slash-commands", "--settings", String(decoding: settings, as: UTF8.self),
      "--print-timeout", "180s", "--json-schema", schema,
    ]
    let message = "仅做文本提取与分析，不调用任何工具，不访问外部资料或文件。只返回匹配 JSON Schema 的内容。\n" + prompt
    var input = try JSONSerialization.data(withJSONObject: [
      "event": "user", "message": ["content": message],
    ])
    input.append(10)
    return try decodeStructured(invoke(args, input: input, timeout: 210), as: type)
  }
}
