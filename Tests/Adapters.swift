import Foundation

func checkAdapters() throws {
  let sample = #"{"report":"OK","tasks":[],"memories":[]}"#
  let envelope =
    #"{"event":"result","result":{"status":"SUCCESS","structured_output":{"report":"OK","tasks":[],"memories":[]}}}"#
  let answer = try Antigravity.decode(Data(envelope.utf8))
  precondition(
    answer.report == "OK" && Antigravity.valid("gemini-test") && !Antigravity.valid("other-model"))
  let legacy = try JSONDecoder().decode(
    AIConfig.self,
    from: Data(
      #"{"mode":"ChatGPT","provider":"OpenAI · GPT","models":{},"base":"","web":true}"#.utf8))
  precondition(legacy.mode == .codex && legacy.agyModel == nil)
  let key = "synthetic-key"
  var cfg = AIConfig()
  cfg.mode = .api
  cfg.base = "https://example.org/v1"
  for p in Provider.allCases {
    cfg.provider = p
    if p == .custom { cfg.model = "mock-model" }
    let r = try Assistant.request(cfg, key, "sample only")
    precondition(r.url?.scheme == "https" && r.httpMethod == "POST")
    precondition(!r.url!.absoluteString.contains(key))
    precondition(!String(decoding: r.httpBody!, as: UTF8.self).contains(key))
    let json: Assistant.Obj
    switch p {
    case .gemini:
      precondition(r.value(forHTTPHeaderField: "x-goog-api-key") == key)
      json = ["candidates": [["content": ["parts": [["text": sample]]]]]]
    case .claude:
      precondition(r.value(forHTTPHeaderField: "x-api-key") == key)
      json = ["content": [["type": "text", "text": sample]]]
    case .grok:
      precondition(r.value(forHTTPHeaderField: "Authorization") == "Bearer " + key)
      json = ["output": [["content": [["type": "output_text", "text": sample]]]]]
    default:
      precondition(r.value(forHTTPHeaderField: "Authorization") == "Bearer " + key)
      json = ["choices": [["message": ["content": "```json\n" + sample + "\n```"]]]]
    }
    let v = try Assistant.parse(p, JSONSerialization.data(withJSONObject: json), 200)
    let parsed = try JSONDecoder().decode(Extract.self, from: Data(v.utf8))
    precondition(parsed.report == "OK")
  }
  for code in [302, 400, 401, 403, 404, 429, 500] {
    do {
      _ = try Assistant.parse(.openai, Data(), code)
      fatalError()
    } catch is AIProblem {}
  }
  for base in ["http://example.org", "https://u:s@example.org", "https://example.org?key=value"] {
    cfg.base = base
    do {
      _ = try cfg.endpoint()
      fatalError()
    } catch is AIProblem {}
  }
  let triageEnvelope =
    #"{"event":"result","result":{"status":"SUCCESS","structured_output":{"researchJobs":[],"prepJobs":[],"followUps":[],"resolvedFollowUpIds":[],"projectUpdates":[],"memorySupersedes":[]}}}"#
  let triageDecoded = try Antigravity.decodeStructured(
    Data(triageEnvelope.utf8), as: TriageResult.self)
  precondition(triageDecoded.researchJobs.isEmpty && triageDecoded.projectUpdates.isEmpty)
  cfg.base = "https://example.org/v1"
  for p in Provider.allCases {
    cfg.provider = p
    if p == .custom { cfg.model = "mock-model" }
    let tr = try Assistant.request(cfg, key, "triage sample", schema: TriageResult.schema)
    let ar = try Assistant.request(cfg, key, "artifact sample", schema: ArtifactResult.schema)
    precondition(tr.httpBody != nil && ar.httpBody != nil)
  }
  print("PASS provider requests, response parsing, credentials and error handling")
}
