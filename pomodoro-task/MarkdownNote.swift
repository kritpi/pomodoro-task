//
//  MarkdownNote.swift
//  pomodoro-task
//

import SwiftUI

/// Renders a note's markdown read-only.
///
/// `AttributedString(markdown:)` alone can't do this: its `.full` syntax
/// understands headings and lists but collapses a multi-line note into one
/// paragraph when handed to `Text`, while `inlineOnlyPreservingWhitespace`
/// keeps the lines but leaves `#` and `-` sitting there as literal characters.
/// So block structure is handled here, line by line, and each line's *inline*
/// markdown — bold, italic, code, links — is still left to `AttributedString`.
///
/// Display only: notes are typed as raw markdown with no live conversion, which
/// is ADR 0004's deferral of WYSIWYG editing and still holds.
struct MarkdownNote: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(MarkdownBlock.parse(text).enumerated()), id: \.offset) { _, block in
                switch block {
                case let .heading(level, content):
                    Text(inline(content))
                        .font(headingFont(level))
                        .padding(.top, 2)

                case let .bullet(content):
                    marker("•", content)

                case let .numbered(number, content):
                    marker("\(number).", content)

                case let .paragraph(content):
                    Text(inline(content))

                case .blank:
                    Spacer().frame(height: 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func marker(_ symbol: String, _ content: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(symbol)
                .foregroundStyle(.tertiary)
                .monospacedDigit()

            Text(inline(content))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: .headline
        case 2: .subheadline.weight(.semibold)
        default: .callout.weight(.semibold)
        }
    }

    /// Inline styling only — block structure is already resolved by the parser,
    /// so a stray `#` inside a line stays literal as it should.
    private func inline(_ line: String) -> AttributedString {
        (try? AttributedString(
            markdown: line,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(line)
    }
}

/// One line of a note, classified by its leading marker.
enum MarkdownBlock: Equatable {
    case heading(level: Int, content: String)
    case bullet(content: String)
    case numbered(number: Int, content: String)
    case paragraph(content: String)
    case blank

    /// Classifies a note line by line.
    ///
    /// Deliberately line-based rather than a real parser: it covers the markdown
    /// actually written in these notes without owning the edge cases of fenced
    /// code, nested lists, or tables.
    nonisolated static func parse(_ text: String) -> [MarkdownBlock] {
        text.components(separatedBy: .newlines).map(classify)
    }

    nonisolated private static func classify(_ rawLine: String) -> MarkdownBlock {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        guard !line.isEmpty else { return .blank }

        // Headings: one to three leading '#' followed by a space.
        if line.hasPrefix("#") {
            let hashes = line.prefix(while: { $0 == "#" })
            let rest = line.dropFirst(hashes.count)
            if hashes.count <= 3, rest.hasPrefix(" ") {
                return .heading(
                    level: hashes.count,
                    content: String(rest.dropFirst()).trimmingCharacters(in: .whitespaces)
                )
            }
        }

        // Bullets: '-', '*' or '+' followed by a space. A bare '*' without a
        // space is emphasis, not a bullet.
        if let first = line.first, "-*+".contains(first), line.dropFirst().hasPrefix(" ") {
            return .bullet(content: String(line.dropFirst(2)))
        }

        // Numbered: digits followed by '. '.
        let digits = line.prefix(while: \.isNumber)
        if !digits.isEmpty, line.dropFirst(digits.count).hasPrefix(". "), let number = Int(digits) {
            return .numbered(
                number: number,
                content: String(line.dropFirst(digits.count + 2))
            )
        }

        return .paragraph(content: line)
    }
}
