import Testing
@testable import AKitLab

struct TestFilesTests {
    @Test func testFilesByPath() {
        #expect(TestFiles.isTestFile("Tests/ValueTests.swift") && TestFiles.isTestFile("web/app.test.js") && TestFiles.isTestFile("py/test_value.py"))
        #expect(!TestFiles.isTestFile("Sources/Value.swift"))
    }

    /// Assertions count as well: dropping one weakens the oracle as dropping a test does.
    @Test func testsAndAssertionsAreMarkers() {
        #expect(TestFiles.markers(in: "@Test func one() {}\nfunc testOld() {}\nit('works', () => {})\ndef test_value():") == 4)
        #expect(TestFiles.markers(in: "#expect(x)\nXCTAssertEqual(a, b)\nassert y\nexpect(z).toBe(1)") == 4)
    }
}
