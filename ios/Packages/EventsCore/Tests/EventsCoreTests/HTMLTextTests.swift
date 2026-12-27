import Foundation
import Testing
@testable import EventsCore

struct HTMLTextTests {
    private func texts(_ html: String) -> [String] {
        TextBlock.parse(html: html).map(\.text)
    }

    @Test func paragraphsAndEntities() {
        #expect(texts("<p>Loud &amp; <strong>live</strong></p>\n<p>It&#39;s&nbsp;&#x2019;26 &bogus;</p>")
            == ["Loud & live", "It's ’26 &bogus;"])
        #expect(texts("<p></p><p>&nbsp;</p>").isEmpty)
        #expect(texts("").isEmpty)
    }

    @Test func breaks() {
        #expect(texts("One<br>two<br/><br />three<br>") == ["One\ntwo\n\nthree"])
        #expect(texts("<p>wrapped\n   source</p>") == ["wrapped source"])
    }

    @Test func plainTextKeepsItsLines() {
        #expect(texts("First line\n\nSecond, ages < 12 & up") == ["First line", "Second, ages < 12 & up"])
    }

    @Test func kinds() {
        let blocks = TextBlock.parse(html: "<h2>Lineup</h2><ul><li><p>One</p></li><li>Two</li></ul>After")
        #expect(blocks.map(\.kind) == [.heading, .listItem, .listItem, .paragraph])
        #expect(blocks.map(\.text) == ["Lineup", "One", "Two", "After"])
    }

    @Test func styles() throws {
        let runs = try #require(TextBlock.parse(html: "a <b>bold <i>both</i></b> end").first).runs
        #expect(runs.map(\.text) == ["a ", "bold ", "both", " end"])
        #expect(runs.map(\.isBold) == [false, true, true, false])
        #expect(runs.map(\.isItalic) == [false, false, true, false])
    }

    @Test func links() throws {
        let html = #"<a class="x" href="https://a.test/?a=1&amp;b=2">ok</a> <a href="javascript:alert(1)">no</a>"#
        let block = try #require(TextBlock.parse(html: html).first)
        #expect(block.runs.compactMap(\.link) == [URL(string: "https://a.test/?a=1&b=2")])
        #expect(block.text == "ok no")
    }

    @Test func dropsScriptsAndComments() {
        #expect(texts("<style>p{}</style>a<!-- <b>x</b> --><script>if (a<b) {}</script>b") == ["ab"])
        #expect(texts("unclosed <script>x") == ["unclosed"])
    }
}
