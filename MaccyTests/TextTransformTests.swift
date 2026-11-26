import Testing
@testable import Maccy

struct TextTransformTests {
  @Test("Case changes")
  func cases() {
    #expect(TextTransform.uppercase.apply("Hello world") == "HELLO WORLD")
    #expect(TextTransform.lowercase.apply("Hello World") == "hello world")
    #expect(TextTransform.titleCase.apply("hello big world") == "Hello Big World")
  }

  @Test("Trim removes outer whitespace and blank lines only")
  func trim() {
    #expect(TextTransform.trim.apply("  a  b \n\n") == "a  b")
  }

  @Test("Format JSON keeps key order and nests with two spaces")
  func formatJSON() {
    let input = #"{"b":1,"a":[1,{"c":"x, {y}: \"z\""}],"e":{},"f":[]}"#
    let expected = """
    {
      "b": 1,
      "a": [
        1,
        {
          "c": "x, {y}: \\"z\\""
        }
      ],
      "e": {},
      "f": []
    }
    """
    #expect(TextTransform.formatJSON.apply(input) == expected)
  }

  @Test("URL decode")
  func urlDecode() {
    #expect(TextTransform.urlDecode.apply("a%20b%2Fc") == "a b/c")
  }

  @Test(
    "Returns nil when the change does not apply",
    arguments: [
      (TextTransform.uppercase, "ABC"),
      (TextTransform.lowercase, "abc"),
      (TextTransform.trim, "abc"),
      (TextTransform.formatJSON, "{not json"),
      (TextTransform.formatJSON, "plain text"),
      (TextTransform.urlDecode, "no codes here"),
      (TextTransform.urlDecode, "bad %zz"),
      (TextTransform.titleCase, "")
    ]
  )
  func notApplicable(_ transform: TextTransform, _ text: String) {
    #expect(transform.apply(text) == nil)
  }
}
