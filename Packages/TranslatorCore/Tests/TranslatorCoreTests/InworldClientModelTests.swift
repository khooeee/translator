import Foundation
import Testing
@testable import TranslatorCore

struct InworldClientModelTests {
    @Test func decodesCatalogEntries() throws {
        let json = """
        {"models": [
          {"id": "google-ai-studio/gemini-2.5-flash", "model": "gemini-2.5-flash",
           "provider": "google-ai-studio", "isSupported": true,
           "endpoints": ["/v1/chat/completions", "/v1/responses"]},
          {"id": "inworld/models/echo", "model": "models/echo", "provider": "inworld"}
        ]}
        """
        let page = try JSONDecoder().decode(InworldClient.ModelPage.self, from: Data(json.utf8))
        #expect(page.models.count == 2)
        #expect(page.models[0].id == "google-ai-studio/gemini-2.5-flash")
        #expect(page.models[0].isSupported == true)
        #expect(page.models[0].endpoints?.contains("/v1/chat/completions") == true)
        #expect(page.models[1].isSupported == nil)
        #expect(page.models[1].endpoints == nil)
    }
}
