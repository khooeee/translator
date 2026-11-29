import Testing
@testable import TranslatorCore

@Test func escapedQuotesAcrossStreamingChunks() {
    var parser = TranslationReplyParser()

    #expect(parser.push("es\nShe said \\") == "She said")
    #expect(parser.push("\"hello\\") == " \"hello")
    #expect(parser.push("\".  ") == "\".")
    #expect(parser.end().isEmpty)
    #expect(parser.language == "es")
    #expect(parser.translation == "She said \"hello\".")
}

@Test func otherBackslashesArePreserved() {
    var parser = TranslationReplyParser()
    let text = #"Already "quoted", see C:\notes"#

    #expect(parser.push("ja\n" + text + " \\") == text)
    #expect(parser.end() == " \\")
    #expect(parser.translation == text + " \\")
}

@Test func escapedQuotesWithoutLanguageHeader() {
    var parser = TranslationReplyParser()

    #expect(parser.push(#"\"Hello\""#).isEmpty)
    #expect(parser.end() == #""Hello""#)
    #expect(parser.language == nil)
    #expect(parser.translation == #""Hello""#)
}
