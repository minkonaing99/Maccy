import Testing
@testable import Maccy

struct SecretDetectorTests {
  // Built from parts so secret scanners do not flag this file.
  static let secrets = [
    "AKIA" + "IOSFODNN7EXAMPLE",
    "ghp_" + "aBcDeFgHiJkLmNoPqRsTuVwXyZ0123456789",
    "github_pat_" + "11ABCDEFG0123456789_abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGHIJKLMNOPQRSTU",
    "sk-ant-" + "api03-aBcDeFgHiJkLmNoPqRsTuVwXyZ0123456789abcd",
    "sk-" + "proj-aBcDeFgHiJkLmNoPqRsTuVwXyZ0123456789abcd",
    "sk_" + "live_aBcDeFgHiJkLmNoPqRsTuVwX",
    "xox" + "b-1234567890-1234567890-aBcDeFgHiJkLmNoP",
    "AIza" + "SyAbCdEfGhIjKlMnOpQrStUvWxYz0123456",
    "eyJhbGciOiJIUzI1NiJ9" + ".eyJzdWIiOiIxMjM0NTY3ODkwIn0.dBjftJeZ4CVPmB92K27uhbUJU1p1r_wW1gFWFOEjXk",
    "-----BEGIN OPENSSH " + "PRIVATE KEY-----\nb3BlbnNzaC1rZXktdjEAAAAA",
    "ANTHROPIC_API_KEY=" + "sk-ant-api03-aBcDeFgHiJkLmNoPqRsTuVwXyZ0123456789abcd",
    "4111 1111 1111 1111",
    "5555555555554444"
  ]

  static let safe = [
    "hello world",
    "https://us05web.zoom.us/j/84501234567?pwd=XYoNgH3bxvGtQc81pMwsJrtU.1",
    "https://example.com/reset?token=aBcDeFgHiJkLmNoPqRsTuVwXyZ012345",
    "Call me at +66 81 234 5678",
    "let total = items.reduce(0, +)",
    "4111111111111112",
    "Order 1764081234567 shipped",
    "Tracking 1000000000000000 0000",
    "9999 9999 9999 9995",
    "Student ID 6512345"
  ]

  @Test("Detects secrets", arguments: secrets)
  func detects(text: String) {
    #expect(SecretDetector.isSecret(text))
  }

  @Test("Leaves normal text alone", arguments: safe)
  func ignoresSafe(text: String) {
    #expect(!SecretDetector.isSecret(text))
  }
}
