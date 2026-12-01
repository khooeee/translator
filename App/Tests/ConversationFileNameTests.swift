import Testing

struct ConversationFileNameTests {
    @Test func keepsAnOrdinaryName() {
        #expect(ConversationFileName.clean("Trip to Lisbon") == "Trip to Lisbon")
    }

    @Test func trimsSpacesAndLineBreaks() {
        #expect(ConversationFileName.clean("  Dinner\nnotes \t") == "Dinner notes")
    }

    @Test func rejectsABlankName() {
        #expect(ConversationFileName.clean("") == nil)
        #expect(ConversationFileName.clean("   ") == nil)
        #expect(ConversationFileName.clean(".json") == nil)
        #expect(ConversationFileName.clean("...") == nil)
    }

    @Test func replacesPathSeparators() {
        #expect(ConversationFileName.clean("Q3/Q4: review") == "Q3-Q4- review")
    }

    @Test func dropsATypedExtension() {
        #expect(ConversationFileName.clean("Meeting.JSON") == "Meeting")
        #expect(ConversationFileName.clean("v1.2 notes") == "v1.2 notes")
    }

    @Test func dropsLeadingDotsSoTheFileStaysVisible() {
        #expect(ConversationFileName.clean(". hidden") == "hidden")
    }

    @Test func fitsTheFileNameLimit() throws {
        let name = try #require(ConversationFileName.clean(String(repeating: "é", count: 200)))
        #expect(name.utf8.count <= 250)
        #expect("\(name).json".utf8.count <= 255)
    }
}
