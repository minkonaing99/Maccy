import Foundation
import Testing
@testable import Maccy

struct PlaceholdersTests {
  // 2026-11-27 14:05 UTC
  let now = Date(timeIntervalSince1970: 1_795_788_300)
  let locale = Locale(identifier: "en_GB")
  let timeZone = TimeZone(identifier: "UTC")!

  private func expand(_ text: String, clipboard: String? = "abc") -> String {
    Placeholders.expand(text, now: now, clipboard: clipboard, locale: locale, timeZone: timeZone)
  }

  @Test("Fills date and time in the given locale")
  func dateAndTime() {
    #expect(expand("Sent {date} at {time}") == "Sent 27 Nov 2026 at 14:05")
  }

  @Test("Fills every clipboard placeholder")
  func clipboard() {
    #expect(expand("{clipboard} and {clipboard}") == "abc and abc")
  }

  @Test("Empty clipboard becomes empty text")
  func emptyClipboard() {
    #expect(expand("[{clipboard}]", clipboard: nil) == "[]")
  }

  @Test("Unknown placeholders and plain text stay as they are")
  func untouched() {
    #expect(expand("{foo} {Date} plain") == "{foo} {Date} plain")
    #expect(expand("no placeholders") == "no placeholders")
  }
}
