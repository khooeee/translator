import Foundation
import Testing
@testable import TranslatorCore

struct TranslationReplyParserTests {
    @Test func emitsTheTranslationAfterTheLanguageLine() {
        var parser = TranslationReplyParser()
        #expect(parser.push("es\nHello") == "Hello")
        #expect(parser.push(" there") == " there")
        #expect(parser.end() == "")
        #expect(parser.language == "es")
        #expect(parser.translation == "Hello there")
    }

    @Test func treatsAReplyWithoutALanguageLineAsTranslationOnly() {
        var parser = TranslationReplyParser()
        #expect(parser.push("Hola") == "")
        #expect(parser.end() == "Hola")
        #expect(parser.language == nil)
    }

    @Test func unescapesQuotesTheModelEmittedLiterally() {
        var parser = TranslationReplyParser()
        #expect(parser.push("en\nShe said \\\"hello\\\" twice") == "She said \"hello\" twice")
        #expect(parser.end() == "")
        #expect(parser.translation == "She said \"hello\" twice")
    }

    @Test func unescapesAnEscapeSplitAcrossChunks() {
        var parser = TranslationReplyParser()
        #expect(parser.push("en\nSay \\") == "Say ")
        #expect(parser.push("\"hi\" now") == "\"hi\" now")
        #expect(parser.end() == "")
        #expect(parser.translation == "Say \"hi\" now")
    }

    @Test func keepsABackslashThatEscapesNothing() {
        var parser = TranslationReplyParser()
        #expect(parser.push("en\nC:\\path") == "C:\\path")
        #expect(parser.end() == "")
        #expect(parser.translation == "C:\\path")
    }

    @Test func flushesATrailingBackslashAtEndOfStream() {
        var parser = TranslationReplyParser()
        #expect(parser.push("en\nEnds with \\") == "Ends with ")
        #expect(parser.end() == "\\")
        #expect(parser.translation == "Ends with \")
    }
}
