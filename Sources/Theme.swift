import AppKit
import SwiftUI

let ink = Color(red: 0.17, green: 0.23, blue: 0.21)
let rust = Color(red: 0.69, green: 0.29, blue: 0.16)

enum PaperPalette {
  static let paper = Color(red: 1.0, green: 0.986, blue: 0.949)
  static let paperNS = NSColor(srgbRed: 1.0, green: 0.986, blue: 0.949, alpha: 1.0)
  static let inkNS = NSColor(srgbRed: 0.17, green: 0.23, blue: 0.21, alpha: 1.0)
  static let card = Color.white.opacity(0.68)
  static let cardSolid = Color(red: 0.996, green: 0.988, blue: 0.964)
  static let well = ink.opacity(0.048)
  static let wellStrong = ink.opacity(0.085)
  static let line = ink.opacity(0.10)
  static let lineSoft = ink.opacity(0.06)
  static let inkMuted = ink.opacity(0.56)
  static let inkFaint = ink.opacity(0.38)
  static let rustSoft = rust.opacity(0.11)
  static let sage = Color(red: 0.22, green: 0.44, blue: 0.36)
  static let sageSoft = sage.opacity(0.11)
  static let amber = Color(red: 0.72, green: 0.47, blue: 0.14)
  static let amberSoft = amber.opacity(0.12)
  static let slate = Color(red: 0.32, green: 0.39, blue: 0.50)
  static let slateSoft = slate.opacity(0.11)
  static let danger = Color(red: 0.74, green: 0.23, blue: 0.19)
  static let dangerSoft = danger.opacity(0.10)

  static func kindColor(_ kind: String?) -> (Color, Color) {
    switch kind {
    case "项目": return (ink, wellStrong)
    case "决定": return (rust, rustSoft)
    case "偏好": return (amber, amberSoft)
    case "经验": return (sage, sageSoft)
    case "想法": return (slate, slateSoft)
    default: return (inkMuted, well)
    }
  }
}

struct PaperPopoverStyle: ViewModifier {
  var width: CGFloat
  var padding: CGFloat = 16
  func body(content: Content) -> some View {
    content
      .padding(padding)
      .frame(width: width)
      .background(PaperPalette.paper)
      .foregroundStyle(ink)
      .buttonStyle(.plain)
      .tint(rust)
      .environment(\.colorScheme, .light)
  }
}

extension View {
  func paperPopover(width: CGFloat, padding: CGFloat = 16) -> some View {
    modifier(PaperPopoverStyle(width: width, padding: padding))
  }

  func paperCard(radius: CGFloat = 10, padding: CGFloat = 11, solid: Bool = false) -> some View {
    self
      .padding(padding)
      .background(
        solid ? PaperPalette.cardSolid : PaperPalette.card,
        in: RoundedRectangle(cornerRadius: radius, style: .continuous)
      )
      .overlay(
        RoundedRectangle(cornerRadius: radius, style: .continuous)
          .stroke(PaperPalette.line, lineWidth: 1)
      )
  }
}

struct PaperPrimaryButton: View {
  let title: String
  var disabled: Bool = false
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Text(title)
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(
          disabled ? ink.opacity(0.35) : ink,
          in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
    }
    .buttonStyle(.plain)
    .disabled(disabled)
  }
}

struct PaperSecondaryButton: View {
  let title: String
  var accent: Color = ink
  var fill: Color = PaperPalette.well
  var disabled: Bool = false
  let action: () -> Void
  var body: some View {
    Button(action: action) {
      Text(title)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(disabled ? PaperPalette.inkFaint : accent)
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(fill, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .stroke(PaperPalette.lineSoft, lineWidth: 1)
        )
    }
    .buttonStyle(.plain)
    .disabled(disabled)
  }
}

struct PaperIconButton: View {
  let systemName: String
  var active: Bool = false
  var size: CGFloat = 26
  var iconSize: CGFloat = 12.5
  var helpText: String = ""
  let action: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: action) {
      Image(systemName: systemName)
        .font(.system(size: iconSize, weight: .medium))
        .foregroundStyle(active ? rust : (hovering ? ink : ink.opacity(0.72)))
        .frame(width: size, height: size)
        .background(
          active
            ? PaperPalette.rustSoft
            : (hovering ? PaperPalette.well : Color.clear),
          in: RoundedRectangle(cornerRadius: 7, style: .continuous)
        )
    }
    .buttonStyle(.plain)
    .onHover { hovering = $0 }
    .help(helpText)
  }
}

struct PaperBadge: View {
  let text: String
  var foreground: Color = PaperPalette.inkMuted
  var background: Color = PaperPalette.well
  var icon: String? = nil

  var body: some View {
    HStack(spacing: 3) {
      if let icon {
        Image(systemName: icon).font(.system(size: 9.5, weight: .semibold))
      }
      Text(text).font(.system(size: 10.5, weight: .medium))
    }
    .foregroundStyle(foreground)
    .padding(.horizontal, 7)
    .padding(.vertical, 3)
    .background(background, in: Capsule())
  }
}

struct PaperField: View {
  let placeholder: String
  @Binding var text: String
  var icon: String? = nil
  var secure: Bool = false
  var monospace: Bool = false
  var onSubmit: (() -> Void)? = nil

  var body: some View {
    HStack(spacing: 7) {
      if let icon {
        Image(systemName: icon)
          .font(.system(size: 12))
          .foregroundStyle(PaperPalette.inkFaint)
      }
      Group {
        if secure {
          SecureField(placeholder, text: $text)
        } else {
          TextField(placeholder, text: $text)
        }
      }
      .textFieldStyle(.plain)
      .font(monospace ? .system(size: 12, design: .monospaced) : .system(size: 12.5))
      .foregroundStyle(ink)
      .onSubmit { onSubmit?() }
      if !text.isEmpty {
        Button {
          text = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
            .font(.system(size: 11))
            .foregroundStyle(PaperPalette.inkFaint)
        }
        .buttonStyle(.plain)
      }
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 7)
    .background(
      PaperPalette.cardSolid,
      in: RoundedRectangle(cornerRadius: 8, style: .continuous)
    )
    .overlay(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .stroke(PaperPalette.line, lineWidth: 1)
    )
  }
}

struct PaperSegment<T: Hashable>: View {
  let items: [(T, String)]
  @Binding var selection: T
  var disabled: Bool = false

  var body: some View {
    HStack(spacing: 3) {
      ForEach(items, id: \.0) { value, label in
        let active = selection == value
        Button {
          guard !disabled else { return }
          selection = value
        } label: {
          Text(label)
            .font(.system(size: 11.5, weight: active ? .semibold : .medium))
            .foregroundStyle(active ? ink : PaperPalette.inkMuted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5.5)
            .background(
              active ? PaperPalette.cardSolid : Color.clear,
              in: RoundedRectangle(cornerRadius: 6.5, style: .continuous)
            )
            .overlay(
              RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                .stroke(active ? PaperPalette.line : Color.clear, lineWidth: 0.8)
            )
            .shadow(color: active ? .black.opacity(0.04) : .clear, radius: 1.5, y: 1)
        }
        .buttonStyle(.plain)
      }
    }
    .padding(3)
    .background(PaperPalette.well, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    .opacity(disabled ? 0.55 : 1)
  }
}

struct PaperDivider: View {
  var body: some View {
    Rectangle()
      .fill(PaperPalette.line)
      .frame(height: 1)
  }
}

struct PaperEmptyState: View {
  let icon: String
  let title: String
  var hint: String? = nil

  var body: some View {
    VStack(spacing: 7) {
      Image(systemName: icon)
        .font(.system(size: 20, weight: .light))
        .foregroundStyle(PaperPalette.inkFaint)
      Text(title)
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(PaperPalette.inkMuted)
      if let hint, !hint.isEmpty {
        Text(hint)
          .font(.system(size: 11.5))
          .foregroundStyle(PaperPalette.inkFaint)
          .multilineTextAlignment(.center)
      }
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 36)
  }
}
