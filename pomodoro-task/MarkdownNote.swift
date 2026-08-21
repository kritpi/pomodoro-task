//
//  MarkdownNote.swift
//  pomodoro-task
//

import Foundation

extension AttributedString {
    /// Renders a note's markdown for read-only display (ADR 0004).
    ///
    /// `inlineOnlyPreservingWhitespace` keeps the note's line breaks and applies
    /// inline styling — bold, italic, code, links. The `.full` syntax would
    /// interpret headings and lists but flattens everything into one paragraph
    /// when handed to `Text`, which reads far worse for a multi-line note. Block
    /// markers like `##` therefore stay literal.
    ///
    /// Falls back to the raw string if the note isn't valid markdown, so a note
    /// is never lost to a parse error.
    static func renderedNote(_ note: String) -> AttributedString {
        (try? AttributedString(
            markdown: note,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(note)
    }
}
