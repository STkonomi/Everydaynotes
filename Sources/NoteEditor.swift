import AppKit
import CryptoKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Note Image Asset Storage & Markdown Helpers

struct NoteImageRef: Identifiable, Equatable {
  let id: String
  let alt: String
  let relativePath: String
  let url: URL
  let nsRange: NSRange
}

struct PendingNoteImage: Equatable {
  let id = UUID()
  let relativePath: String
  let alt: String
}

enum NoteAssetError: LocalizedError {
  case unreadable
  var errorDescription: String? { "无法读取该图片，请换一张再试。" }
}

enum NoteAssets {
  static let folderName = "assets"
  private static let thumbCache: NSCache<NSString, NSImage> = {
    let c = NSCache<NSString, NSImage>()
    c.countLimit = 80
    return c
  }()

  private static let validRelativePattern =
    #"^assets/[A-Za-z0-9._-]+\.(png|jpg|jpeg|webp|gif|heic)$"#
  private static let markdownRegex = try! NSRegularExpression(
    pattern: #"!\[([^\[\]\n]*)\]\((assets/[A-Za-z0-9._-]+\.(?:png|jpg|jpeg|webp|gif|heic))\)"#,
    options: [.caseInsensitive]
  )

  static func directory(root: URL) -> URL {
    root.appendingPathComponent(folderName, isDirectory: true)
  }

  static func sanitizeAlt(_ raw: String) -> String {
    let cleaned = raw
      .replacingOccurrences(of: "[", with: "")
      .replacingOccurrences(of: "]", with: "")
      .replacingOccurrences(of: "\n", with: " ")
      .replacingOccurrences(of: "\r", with: " ")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return cleaned.isEmpty ? "图片" : String(cleaned.prefix(60))
  }

  static func resolve(_ relativePath: String, root: URL) -> URL? {
    guard
      relativePath.range(
        of: validRelativePattern, options: [.regularExpression, .caseInsensitive]
      ) != nil,
      !relativePath.contains("..")
    else { return nil }
    let base = directory(root: root).standardizedFileURL
    let candidate = root.appendingPathComponent(relativePath).standardizedFileURL
    let basePrefix = base.path.hasSuffix("/") ? base.path : base.path + "/"
    guard candidate.path.hasPrefix(basePrefix), fm.fileExists(atPath: candidate.path) else {
      return nil
    }
    return candidate
  }

  static func extract(from text: String, root: URL) -> [NoteImageRef] {
    let ns = text as NSString
    let full = NSRange(location: 0, length: ns.length)
    var out = [NoteImageRef]()
    for match in markdownRegex.matches(in: text, range: full) {
      let alt = ns.substring(with: match.range(at: 1))
      let rel = ns.substring(with: match.range(at: 2))
      if let url = resolve(rel, root: root) {
        out.append(
          NoteImageRef(
            id: "\(match.range.location)-\(rel)",
            alt: alt.isEmpty ? "图片" : alt,
            relativePath: rel,
            url: url,
            nsRange: match.range
          )
        )
      }
    }
    return out
  }

  static func plainPreview(_ text: String) -> (text: String, imageCount: Int) {
    let ns = text as NSString
    let full = NSRange(location: 0, length: ns.length)
    let matches = markdownRegex.matches(in: text, range: full)
    let stripped = markdownRegex.stringByReplacingMatches(in: text, range: full, withTemplate: "")
    let compact = stripped
      .components(separatedBy: .newlines)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
      .joined(separator: "\n")
    return (compact, matches.count)
  }

  static func remove(_ ref: NoteImageRef, from text: String) -> String {
    let ns = text as NSString
    guard ref.nsRange.location != NSNotFound,
      NSMaxRange(ref.nsRange) <= ns.length
    else {
      // Fallback: remove first matching literal
      let token = "![\(ref.alt)](\(ref.relativePath))"
      return text.replacingOccurrences(of: token, with: "")
        .replacingOccurrences(of: "\n\n\n", with: "\n\n")
        .trimmingCharacters(in: .newlines)
    }
    let mutable = NSMutableString(string: text)
    mutable.deleteCharacters(in: ref.nsRange)
    var result = mutable as String
    while result.contains("\n\n\n") {
      result = result.replacingOccurrences(of: "\n\n\n", with: "\n\n")
    }
    return result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      ? "" : result
  }

  static func updateAlt(_ ref: NoteImageRef, newAlt: String, in text: String) -> String {
    let safe = sanitizeAlt(newAlt)
    let replacement = "![\(safe)](\(ref.relativePath))"
    let ns = text as NSString
    guard ref.nsRange.location != NSNotFound, NSMaxRange(ref.nsRange) <= ns.length else {
      return text
    }
    return ns.replacingCharacters(in: ref.nsRange, with: replacement)
  }

  static func importFile(_ url: URL, day: String, root: URL) throws -> (relativePath: String, alt: String) {
    let data = try Data(contentsOf: url)
    let stem = url.deletingPathExtension().lastPathComponent
    let alt = sanitizeAlt(stem.isEmpty ? "图片" : stem)
    let rel = try importData(data, day: day, root: root)
    return (rel, alt)
  }

  static func importImage(_ image: NSImage, day: String, root: URL) throws -> String {
    guard let tiff = image.tiffRepresentation else { throw NoteAssetError.unreadable }
    return try importData(tiff, day: day, root: root)
  }

  static func importData(_ raw: Data, day: String, root: URL) throws -> String {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 2048,
    ]
    guard
      let src = CGImageSourceCreateWithData(raw as CFData, nil),
      let cgImage = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
    else { throw NoteAssetError.unreadable }

    let rep = NSBitmapImageRep(cgImage: cgImage)
    let alpha = cgImage.alphaInfo
    let isOpaque =
      alpha == .none || alpha == .noneSkipFirst || alpha == .noneSkipLast
    let largePhoto = cgImage.width * cgImage.height > 900_000
    let encoded: Data?
    let ext: String
    if isOpaque && largePhoto {
      encoded = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.88])
      ext = "jpg"
    } else {
      encoded = rep.representation(using: .png, properties: [:])
      ext = "png"
    }
    guard let bytes = encoded else { throw NoteAssetError.unreadable }

    let dir = directory(root: root)
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let shortHash = String(
      SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined().prefix(12)
    )
    let safeDay = day.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options: .regularExpression) != nil
      ? day : cn("yyyy-MM-dd")
    let filename = "\(safeDay)-\(shortHash).\(ext)"
    let dest = dir.appendingPathComponent(filename)
    if !fm.fileExists(atPath: dest.path) {
      try bytes.write(to: dest, options: .atomic)
    }
    return "\(folderName)/\(filename)"
  }

  static func thumbnail(for url: URL, maxPixel: Int = 720) -> NSImage? {
    let cacheKey = "\(url.path)#\(maxPixel)" as NSString
    if let cached = thumbCache.object(forKey: cacheKey) { return cached }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixel,
    ]
    guard
      let src = CGImageSourceCreateWithURL(url as CFURL, nil),
      let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
    else { return NSImage(contentsOf: url) }
    let img = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    thumbCache.setObject(img, forKey: cacheKey)
    return img
  }

  static func framedInlineImage(for url: URL) -> (image: NSImage, naturalSize: CGSize)? {
    guard let raw = thumbnail(for: url, maxPixel: 840) else { return nil }
    let w = max(1, raw.size.width)
    let h = max(1, raw.size.height)
    let natural = CGSize(width: w, height: h)
    let cacheKey = "framed:\(url.path)" as NSString
    if let cached = thumbCache.object(forKey: cacheKey) {
      return (cached, natural)
    }
    // Render rounded corner + subtle hairline stationery border at crisp 2x scale
    let maxW: CGFloat = 340
    let maxH: CGFloat = 200
    let scale = min(maxW / w, maxH / h, 1.0)
    let drawSize = NSSize(width: max(52, (w * scale).rounded()), height: max(40, (h * scale).rounded()))
    let padded = NSSize(width: drawSize.width, height: drawSize.height + 8)
    let framed = NSImage(size: padded, flipped: false) { _ in
      let rect = NSRect(x: 0, y: 4, width: drawSize.width, height: drawSize.height)
      let clip = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
      NSGraphicsContext.saveGraphicsState()
      clip.addClip()
      raw.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
      NSGraphicsContext.restoreGraphicsState()
      NSColor(srgbRed: 0.17, green: 0.23, blue: 0.21, alpha: 0.16).setStroke()
      clip.lineWidth = 1.0
      clip.stroke()
      return true
    }
    thumbCache.setObject(framed, forKey: cacheKey)
    return (framed, drawSize)
  }
}

// MARK: - Inline Image Attachment

final class NoteImageAttachment: NSTextAttachment {
  let relativePath: String
  let altText: String
  let fileURL: URL
  let displaySize: CGSize

  init?(relativePath: String, altText: String, fileURL: URL) {
    guard let (framed, size) = NoteAssets.framedInlineImage(for: fileURL) else { return nil }
    self.relativePath = relativePath
    self.altText = altText
    self.fileURL = fileURL
    self.displaySize = size
    super.init(data: nil, ofType: nil)
    self.image = framed
    self.bounds = CGRect(origin: .zero, size: CGSize(width: size.width, height: size.height + 8))
  }

  required init?(coder: NSCoder) { nil }

  private func fittedBounds(for lineWidth: CGFloat) -> CGRect {
    let available = max(120, lineWidth - 10)
    let targetW = min(displaySize.width, available)
    let ratio = displaySize.width > 0 ? targetW / displaySize.width : 1
    let targetH = max(36, (displaySize.height * ratio).rounded()) + 8
    return CGRect(x: 0, y: -2, width: targetW.rounded(), height: targetH)
  }

  override func attachmentBounds(
    for textContainer: NSTextContainer?,
    proposedLineFragment lineFrag: CGRect,
    glyphPosition position: CGPoint,
    characterIndex charIndex: Int
  ) -> CGRect {
    fittedBounds(for: lineFrag.width > 20 ? lineFrag.width : displaySize.width)
  }

  override func attachmentBounds(
    for attributes: [NSAttributedString.Key: Any],
    location: any NSTextLocation,
    textContainer: NSTextContainer?,
    proposedLineFragment: CGRect,
    position: CGPoint
  ) -> CGRect {
    fittedBounds(for: proposedLineFragment.width > 20 ? proposedLineFragment.width : displaySize.width)
  }
}

// MARK: - Rich Paper NSTextView with Inline Images, Paste & Drag-Drop

final class PaperTextView: NSTextView {
  var onImportURLs: (([URL]) -> Void)?
  var onImportImage: ((NSImage) -> Void)?
  var onDragStateChange: ((Bool) -> Void)?
  var onClickAttachment: ((NoteImageAttachment) -> Void)?

  static var defaultAttributes: [NSAttributedString.Key: Any] {
    let para = NSMutableParagraphStyle()
    para.lineSpacing = 6
    return [
      .font: NSFont.systemFont(ofSize: 15.5),
      .foregroundColor: PaperPalette.inkNS,
      .paragraphStyle: para,
    ]
  }

  func resetTypingStyle() {
    typingAttributes = Self.defaultAttributes
  }

  func serializeMarkdown() -> String {
    guard let storage = textStorage else { return "" }
    return Self.serialize(storage, range: NSRange(location: 0, length: storage.length))
  }

  static func serialize(_ attr: NSAttributedString, range: NSRange) -> String {
    var out = ""
    let fullText = attr.string as NSString
    attr.enumerateAttributes(in: range, options: []) { attrs, subRange, _ in
      if let att = attrs[.attachment] as? NoteImageAttachment {
        out += "![\(NoteAssets.sanitizeAlt(att.altText))](\(att.relativePath))"
      } else {
        let chunk = fullText.substring(with: subRange)
          .replacingOccurrences(of: "\u{FFFC}", with: "")
        out += chunk
      }
    }
    return out
  }

  func insertInlineAttachment(_ attachment: NoteImageAttachment) {
    guard let storage = textStorage else { return }
    let sel = selectedRange()
    let str = NSMutableAttributedString()
    let full = storage.string as NSString
    if sel.location > 0 && sel.location <= full.length {
      let prev = full.substring(with: NSRange(location: sel.location - 1, length: 1))
      if prev != "\n" {
        str.append(NSAttributedString(string: "\n", attributes: Self.defaultAttributes))
      }
    }
    let attString = NSMutableAttributedString(attachment: attachment)
    attString.addAttributes(Self.defaultAttributes, range: NSRange(location: 0, length: attString.length))
    str.append(attString)
    str.append(NSAttributedString(string: "\n", attributes: Self.defaultAttributes))

    insertText(str, replacementRange: sel)
    resetTypingStyle()
    scrollRangeToVisible(selectedRange())
  }

  private func extractImageURLs(from pb: NSPasteboard) -> [URL] {
    guard
      let urls = pb.readObjects(
        forClasses: [NSURL.self],
        options: [.urlReadingFileURLsOnly: true]
      ) as? [URL]
    else { return [] }
    return urls.filter { url in
      guard let type = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType else {
        let ext = url.pathExtension.lowercased()
        return ["png", "jpg", "jpeg", "heic", "webp", "gif", "tiff", "bmp"].contains(ext)
      }
      return type.conforms(to: .image)
    }
  }

  override func paste(_ sender: Any?) {
    let pb = NSPasteboard.general
    let imageURLs = extractImageURLs(from: pb)
    if !imageURLs.isEmpty {
      onImportURLs?(imageURLs)
      return
    }
    let plain = pb.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let hasImageType = pb.availableType(from: [.png, .tiff]) != nil
    if hasImageType && plain.isEmpty, let img = NSImage(pasteboard: pb) {
      onImportImage?(img)
      return
    }
    pasteAsPlainText(sender)
    resetTypingStyle()
  }

  override func writeSelection(to pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
    if type == .string, let storage = textStorage {
      let range = selectedRange()
      if range.length > 0 {
        let md = Self.serialize(storage, range: range)
        return pboard.setString(md, forType: .string)
      }
    }
    return super.writeSelection(to: pboard, type: type)
  }

  override func mouseDown(with event: NSEvent) {
    if event.clickCount == 1,
      let lm = layoutManager,
      let tc = textContainer,
      let storage = textStorage,
      storage.length > 0
    {
      let viewPoint = convert(event.locationInWindow, from: nil)
      let containerPoint = NSPoint(
        x: viewPoint.x - textContainerOrigin.x,
        y: viewPoint.y - textContainerOrigin.y
      )
      var fraction: CGFloat = 0
      let glyphIndex = lm.glyphIndex(
        for: containerPoint, in: tc, fractionOfDistanceThroughGlyph: &fraction
      )
      let charIndex = lm.characterIndexForGlyph(at: glyphIndex)
      if charIndex < storage.length,
        let att = storage.attribute(.attachment, at: charIndex, effectiveRange: nil)
          as? NoteImageAttachment
      {
        let rect = lm.boundingRect(
          forGlyphRange: NSRange(location: glyphIndex, length: 1), in: tc
        )
        if rect.contains(containerPoint) {
          onClickAttachment?(att)
          return
        }
      }
    }
    super.mouseDown(with: event)
  }

  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    let pb = sender.draggingPasteboard
    if !extractImageURLs(from: pb).isEmpty || pb.availableType(from: [.png, .tiff]) != nil {
      onDragStateChange?(true)
      return .copy
    }
    return super.draggingEntered(sender)
  }

  override func draggingExited(_ sender: NSDraggingInfo?) {
    onDragStateChange?(false)
    super.draggingExited(sender)
  }

  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    onDragStateChange?(false)
    let pb = sender.draggingPasteboard
    let urls = extractImageURLs(from: pb)
    if !urls.isEmpty {
      onImportURLs?(urls)
      return true
    }
    if pb.availableType(from: [.png, .tiff]) != nil, let img = NSImage(pasteboard: pb) {
      onImportImage?(img)
      return true
    }
    return super.performDragOperation(sender)
  }
}

struct NoteTextEditor: NSViewRepresentable {
  @Binding var text: String
  let root: URL
  let day: String
  let disabled: Bool
  @Binding var pendingInsert: [PendingNoteImage]
  let onEdit: (String) -> Void
  let onImportURLs: ([URL]) -> Void
  let onImportImage: (NSImage) -> Void
  let onSelectImage: (NoteImageRef) -> Void
  let onDragStateChange: (Bool) -> Void

  final class Coordinator: NSObject, NSTextViewDelegate {
    var parent: NoteTextEditor
    var lastSerialized: String = ""
    var lastDay: String = ""
    var lastInsertID: UUID?
    var suppressChange = false

    init(_ parent: NoteTextEditor) {
      self.parent = parent
    }

    func buildAttributed(from markdown: String) -> NSAttributedString {
      let result = NSMutableAttributedString()
      let ns = markdown as NSString
      let refs = NoteAssets.extract(from: markdown, root: parent.root)
      var cursor = 0
      for ref in refs {
        if ref.nsRange.location > cursor {
          let chunk = ns.substring(with: NSRange(location: cursor, length: ref.nsRange.location - cursor))
          result.append(NSAttributedString(string: chunk, attributes: PaperTextView.defaultAttributes))
        }
        if let att = NoteImageAttachment(
          relativePath: ref.relativePath, altText: ref.alt, fileURL: ref.url
        ) {
          let attStr = NSMutableAttributedString(attachment: att)
          attStr.addAttributes(
            PaperTextView.defaultAttributes, range: NSRange(location: 0, length: attStr.length))
          result.append(attStr)
        } else {
          let literal = ns.substring(with: ref.nsRange)
          result.append(NSAttributedString(string: literal, attributes: PaperTextView.defaultAttributes))
        }
        cursor = NSMaxRange(ref.nsRange)
      }
      if cursor < ns.length {
        let tail = ns.substring(from: cursor)
        result.append(NSAttributedString(string: tail, attributes: PaperTextView.defaultAttributes))
      }
      return result
    }

    func textDidChange(_ notification: Notification) {
      guard !suppressChange, let tv = notification.object as? PaperTextView else { return }
      let md = tv.serializeMarkdown()
      lastSerialized = md
      parent.onEdit(md)
    }

    func handleAttachmentClick(_ att: NoteImageAttachment) {
      let refs = NoteAssets.extract(from: parent.text, root: parent.root)
      if let match = refs.first(where: { $0.relativePath == att.relativePath }) {
        parent.onSelectImage(match)
      } else {
        parent.onSelectImage(
          NoteImageRef(
            id: att.relativePath,
            alt: att.altText,
            relativePath: att.relativePath,
            url: att.fileURL,
            nsRange: NSRange(location: NSNotFound, length: 0)
          )
        )
      }
    }
  }

  private func flushPendingInserts(into tv: PaperTextView, coordinator: Coordinator) {
    guard let first = pendingInsert.first, first.id != coordinator.lastInsertID else { return }
    let queued = pendingInsert
    coordinator.lastInsertID = first.id
    DispatchQueue.main.async {
      self.pendingInsert = []
      for item in queued {
        if let url = NoteAssets.resolve(item.relativePath, root: self.root),
          let att = NoteImageAttachment(
            relativePath: item.relativePath, altText: item.alt, fileURL: url
          )
        {
          tv.insertInlineAttachment(att)
        }
      }
    }
  }

  func makeCoordinator() -> Coordinator { Coordinator(self) }

  func makeNSView(context: Context) -> NSScrollView {
    let scroll = NSScrollView()
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.hasHorizontalScroller = false
    scroll.autohidesScrollers = true
    scroll.borderType = .noBorder

    let tv = PaperTextView(frame: NSRect(x: 0, y: 0, width: 350, height: 260))
    _ = tv.layoutManager  // Use mature TextKit 1 for reliable inline attachment sizing & clicks
    tv.delegate = context.coordinator
    tv.drawsBackground = false
    tv.isRichText = true
    tv.usesFontPanel = false
    tv.usesRuler = false
    tv.importsGraphics = false
    tv.allowsImageEditing = false
    tv.allowsUndo = true
    tv.isAutomaticQuoteSubstitutionEnabled = false
    tv.isAutomaticDashSubstitutionEnabled = false
    tv.isAutomaticDataDetectionEnabled = false
    tv.isVerticallyResizable = true
    tv.isHorizontallyResizable = false
    tv.minSize = NSSize(width: 0, height: 240)
    tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
    tv.autoresizingMask = [.width]
    tv.textContainerInset = NSSize(width: 2, height: 4)
    tv.textContainer?.containerSize = NSSize(width: 350, height: CGFloat.greatestFiniteMagnitude)
    tv.textContainer?.widthTracksTextView = true
    tv.textContainer?.lineFragmentPadding = 3
    tv.insertionPointColor = NSColor(srgbRed: 0.69, green: 0.29, blue: 0.16, alpha: 1.0)
    tv.resetTypingStyle()
    tv.registerForDraggedTypes([.fileURL, .png, .tiff])

    tv.onImportURLs = onImportURLs
    tv.onImportImage = onImportImage
    tv.onDragStateChange = onDragStateChange
    tv.onClickAttachment = { [weak coordinator = context.coordinator] att in
      coordinator?.handleAttachmentClick(att)
    }

    scroll.documentView = tv

    context.coordinator.suppressChange = true
    tv.textStorage?.setAttributedString(context.coordinator.buildAttributed(from: text))
    context.coordinator.lastSerialized = text
    context.coordinator.lastDay = day
    context.coordinator.suppressChange = false

    flushPendingInserts(into: tv, coordinator: context.coordinator)

    DispatchQueue.main.async {
      tv.window?.makeFirstResponder(tv)
    }
    return scroll
  }

  func updateNSView(_ scroll: NSScrollView, context: Context) {
    context.coordinator.parent = self
    guard let tv = scroll.documentView as? PaperTextView else { return }
    tv.isEditable = !disabled
    tv.onImportURLs = onImportURLs
    tv.onImportImage = onImportImage
    tv.onDragStateChange = onDragStateChange
    tv.onClickAttachment = { [weak coordinator = context.coordinator] att in
      coordinator?.handleAttachmentClick(att)
    }

    let visibleHeight = scroll.contentSize.height
    if visibleHeight > 40 && abs(tv.minSize.height - visibleHeight) > 2 {
      tv.minSize = NSSize(width: 0, height: visibleHeight)
    }

    // Handle newly imported images queued from the insert button / paste / drop
    if !pendingInsert.isEmpty {
      flushPendingInserts(into: tv, coordinator: context.coordinator)
      return
    }

    // Never disrupt active IME composition
    if tv.hasMarkedText() { return }

    // Reload only when text or day changed externally (midnight switch, lightbox delete/rename, reload)
    if text != context.coordinator.lastSerialized || day != context.coordinator.lastDay {
      let savedRange = tv.selectedRange()
      context.coordinator.suppressChange = true
      tv.textStorage?.setAttributedString(context.coordinator.buildAttributed(from: text))
      let maxLoc = tv.textStorage?.length ?? 0
      let safeLoc = min(savedRange.location, maxLoc)
      tv.setSelectedRange(NSRange(location: safeLoc, length: 0))
      tv.resetTypingStyle()
      context.coordinator.lastSerialized = text
      context.coordinator.lastDay = day
      context.coordinator.suppressChange = false
    }
  }
}

// MARK: - Image Lightbox Sheet

struct ImageLightboxView: View {
  let ref: NoteImageRef
  let onSaveAlt: (String) -> Void
  let onDelete: () -> Void
  let onClose: () -> Void

  @State private var altText: String
  @State private var copied = false

  init(
    ref: NoteImageRef,
    onSaveAlt: @escaping (String) -> Void,
    onDelete: @escaping () -> Void,
    onClose: @escaping () -> Void
  ) {
    self.ref = ref
    self.onSaveAlt = onSaveAlt
    self.onDelete = onDelete
    self.onClose = onClose
    _altText = State(initialValue: ref.alt)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text("随记图片")
          .font(.system(size: 15, weight: .semibold, design: .serif))
        Spacer()
        Text(ref.url.lastPathComponent)
          .font(.system(size: 10.5, design: .monospaced))
          .foregroundStyle(PaperPalette.inkFaint)
        PaperIconButton(systemName: "xmark", helpText: "关闭", action: onClose)
      }

      ZStack {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(PaperPalette.well)
        if let img = NSImage(contentsOf: ref.url) {
          Image(nsImage: img)
            .resizable()
            .scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .padding(8)
        } else {
          PaperEmptyState(icon: "photo", title: "图片文件不存在")
        }
      }
      .frame(maxWidth: .infinity)
      .frame(height: 290)
      .overlay(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .stroke(PaperPalette.line, lineWidth: 1)
      )

      HStack(spacing: 8) {
        PaperField(placeholder: "图片备注（写入 Markdown）", text: $altText) {
          saveAndCloseIfChanged()
        }
        if altText.trimmingCharacters(in: .whitespacesAndNewlines) != ref.alt {
          PaperSecondaryButton(title: "更新备注", accent: rust, fill: PaperPalette.rustSoft) {
            onSaveAlt(altText)
            onClose()
          }
        }
      }

      PaperDivider()

      HStack(spacing: 8) {
        PaperSecondaryButton(title: "在访达中显示") {
          NSWorkspace.shared.activateFileViewerSelecting([ref.url])
        }
        PaperSecondaryButton(title: copied ? "已复制" : "复制图片") {
          if let img = NSImage(contentsOf: ref.url) {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.writeObjects([img])
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
          }
        }
        Spacer()
        PaperSecondaryButton(title: "移除", accent: PaperPalette.danger, fill: PaperPalette.dangerSoft) {
          onDelete()
          onClose()
        }
        PaperPrimaryButton(title: "完成") {
          saveAndCloseIfChanged()
        }
      }
    }
    .padding(18)
    .frame(width: 460)
    .background(PaperPalette.paper)
    .foregroundStyle(ink)
    .buttonStyle(.plain)
    .tint(rust)
    .environment(\.colorScheme, .light)
  }

  private func saveAndCloseIfChanged() {
    let trimmed = altText.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed != ref.alt && !trimmed.isEmpty {
      onSaveAlt(trimmed)
    }
    onClose()
  }
}

// MARK: - Today Images Gallery Popover

struct NoteImagesPopover: View {
  let refs: [NoteImageRef]
  let onAdd: () -> Void
  let onSelect: (NoteImageRef) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("今日图片")
          .font(.system(size: 14, weight: .semibold, design: .serif))
        Text("\(refs.count)")
          .font(.system(size: 11, design: .rounded))
          .foregroundStyle(PaperPalette.inkFaint)
        Spacer()
        PaperSecondaryButton(title: "+ 插入图片", accent: rust, fill: PaperPalette.rustSoft, action: onAdd)
      }

      if refs.isEmpty {
        PaperEmptyState(icon: "photo.on.rectangle.angled", title: "今天还没有图片", hint: "可点击插入、直接粘贴截图或拖入图片")
      } else {
        ScrollView {
          LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
            ForEach(refs) { ref in
              Button {
                onSelect(ref)
              } label: {
                VStack(alignment: .leading, spacing: 4) {
                  if let thumb = NoteAssets.thumbnail(for: ref.url, maxPixel: 280) {
                    Image(nsImage: thumb)
                      .resizable()
                      .scaledToFill()
                      .frame(height: 82)
                      .frame(maxWidth: .infinity)
                      .clipped()
                      .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                  }
                  Text(ref.alt)
                    .font(.system(size: 11))
                    .foregroundStyle(PaperPalette.inkMuted)
                    .lineLimit(1)
                }
                .padding(5)
                .background(PaperPalette.cardSolid, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                  RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(PaperPalette.line, lineWidth: 1)
                )
              }
              .buttonStyle(.plain)
            }
          }
        }
        .frame(maxHeight: 240)
      }
    }
    .paperPopover(width: 300, padding: 14)
  }
}
