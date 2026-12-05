//
//  HTMLText.swift
//  EluvioWalletTVOS
//
//  Created by Wayne Tran on 2023-04-11.
//

import EluvioCore
import Foundation
import SwiftUI

struct HTMLText: UIViewRepresentable {
  let html: String

  func makeUIView(context _: UIViewRepresentableContext<Self>) -> UILabel {
    let label = UILabel()
    DispatchQueue.main.async {
      let data = Data(self.html.utf8)
      if let attributedString = try? NSAttributedString(
        data: data, options: [.documentType: NSAttributedString.DocumentType.html],
        documentAttributes: nil)
      {
        label.attributedText = attributedString
      }
    }

    return label
  }

  func updateUIView(_: UILabel, context _: Context) {}
}

extension String {
  /// Parses rich text HTML, keeping only its bold and italic, so its own fonts, colors and sizes
  /// don't override the Text's. Blank lines left by empty paragraphs are collapsed, and the text is
  /// trimmed. Parsing HTML is slow, so results are cached.
  @MainActor func boldItalicFromHTML() -> AttributedString {
    if isEmpty { return AttributedString() }
    if let cached = BoldItalicHTMLCache.results[self] { return cached }

    var result = AttributedString()
    if let parsed = try? NSMutableAttributedString(
      data: Data(utf8),
      options: [
        .documentType: NSAttributedString.DocumentType.html,
        .characterEncoding: String.Encoding.utf8.rawValue,
      ],
      documentAttributes: nil)
    {
      // Backwards, so earlier ranges stay valid as later ones change length
      let blankLines = try! NSRegularExpression(pattern: "\\n[ \\t]*(\\n[ \\t]*)+")
      for match in blankLines.matches(
        in: parsed.string, range: NSRange(location: 0, length: parsed.length)
      ).reversed() {
        parsed.replaceCharacters(in: match.range, with: "\n\n")
      }
      let text = parsed.string as NSString
      let nonWhitespace = CharacterSet.whitespacesAndNewlines.inverted
      let first = text.rangeOfCharacter(from: nonWhitespace)
      let last = text.rangeOfCharacter(from: nonWhitespace, options: .backwards)
      if first.location != NSNotFound {
        let trimmed = NSRange(
          location: first.location, length: NSMaxRange(last) - first.location)
        parsed.enumerateAttribute(.font, in: trimmed) { font, range, _ in
          var run = AttributedString(text.substring(with: range))
          let traits = (font as? UIFont)?.fontDescriptor.symbolicTraits ?? []
          var intent: InlinePresentationIntent = []
          if traits.contains(.traitBold) { intent.insert(.stronglyEmphasized) }
          if traits.contains(.traitItalic) { intent.insert(.emphasized) }
          if !intent.isEmpty { run.inlinePresentationIntent = intent }
          result += run
        }
      }
    }
    BoldItalicHTMLCache.results[self] = result
    return result
  }
}

@MainActor private enum BoldItalicHTMLCache {
  static var results: [String: AttributedString] = [:]
}

// MARK: - SwiftUI Previews

#Preview("HTML Text - Basic") {
  HTMLText(html: "<h1>Hello World</h1><p>This is <b>bold</b> and <i>italic</i> text.</p>")
    .frame(width: 400, height: 200)
}

#Preview("HTML Text - Styled") {
  HTMLText(
    html:
      "<p style='color: white; font-size: 24px;'>Styled HTML content with <span style='color: cyan;'>colored text</span></p>"
  )
  .frame(width: 500, height: 100)
}
