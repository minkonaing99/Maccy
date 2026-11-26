import Testing
@testable import Maccy

struct LinkCleanerTests {
  @Test("Removes tracking parameters and keeps the rest in order")
  func removesTracking() {
    let link = "https://example.com/a?id=7&utm_source=x&utm_medium=y&fbclid=abc&page=2"
    #expect(LinkCleaner.clean(link) == "https://example.com/a?id=7&page=2")
  }

  @Test("Keeps the fragment")
  func keepsFragment() {
    #expect(LinkCleaner.clean("https://example.com/a?gclid=1&q=2#top") == "https://example.com/a?q=2#top")
  }

  @Test("Drops the question mark when only tracking parameters remain")
  func dropsEmptyQuery() {
    #expect(LinkCleaner.clean("https://example.com/a?utm_campaign=z&msclkid=9") == "https://example.com/a")
  }

  @Test("Matches parameter names regardless of case")
  func caseInsensitive() {
    #expect(LinkCleaner.clean("https://example.com/?UTM_Source=x&FBCLID=y&k=v") == "https://example.com/?k=v")
  }

  @Test("Trims surrounding whitespace of a lone link")
  func trimsWhitespace() {
    #expect(LinkCleaner.clean("  https://example.com/?utm_source=x\n") == "https://example.com/")
  }

  @Test(
    "Leaves these unchanged",
    arguments: [
      "https://zoom.us/j/123?pwd=abc&utm_source=x",
      "https://us02web.zoom.us/j/123?pwd=abc&utm_source=x",
      "read https://example.com/?utm_source=x later",
      "mailto:me@example.com?utm_source=x",
      "https://example.com/?id=7",
      "https://example.com/",
      "not a link",
      ""
    ]
  )
  func unchanged(_ text: String) {
    #expect(LinkCleaner.clean(text) == nil)
  }
}
