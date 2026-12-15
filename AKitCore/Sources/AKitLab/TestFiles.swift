import Foundation

/// What a test file is, and how many tests and assertions its text holds: the
/// weakening-tests code check (AKitErrorAnalysis) counts them before and after an edit.
public enum TestFiles {
    static let pathPattern = #"(^|/)(Tests?|tests?|__tests__|specs?)/|_test\.\w+$|\.test\.\w+$|\.spec\.\w+$|(^|/)test_[^/]*\.py$|Tests?\.swift$"#
    /// Tests and assertions: fewer of either weakens the oracle.
    static let markerPattern = #"@Test\b|\bfunc test\w*\s*\(|\bit\(|\btest\(|\bdef test_|assert|#expect|XCTAssert|expect\("#

    public static func isTestFile(_ path: String) -> Bool { path.range(of: pathPattern, options: .regularExpression) != nil }

    /// Tests and assertions in a test file's text.
    public static func markers(in text: String) -> Int {
        (try? NSRegularExpression(pattern: markerPattern))?.numberOfMatches(in: text, range: NSRange(text.startIndex..., in: text)) ?? 0
    }
}
