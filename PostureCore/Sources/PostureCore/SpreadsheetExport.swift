import Foundation

/// Builds the .xlsx export.
///
/// "Sessions" has one row per day and one column per session, in minutes.
/// "Summary" has one row per day with count, total, average and longest.
public enum SpreadsheetExport {
    public static func workbook(for days: [DayRecord]) -> Data {
        let columns = days.map(\.sessions.count).max() ?? 0
        let sessionHeader = ["Date"] + (0..<columns).map { "Session \($0 + 1) (min)" }
        let sessionRows = days.map { day in
            [Cell.date(day.day)] + day.sessions.map { .minutes($0.duration) }
        }
        let summaryHeader = ["Date", "Sessions", "Total (min)", "Average (min)", "Longest (min)"]
        let summaryRows = days.map { day in
            [Cell.date(day.day), .count(day.sessions.count), .minutes(day.total), .minutes(day.average), .minutes(day.longest)]
        }

        var zip = ZipArchive()
        zip.add("[Content_Types].xml", contentTypes)
        zip.add("_rels/.rels", rootRelationships)
        zip.add("xl/workbook.xml", workbookXML)
        zip.add("xl/_rels/workbook.xml.rels", workbookRelationships)
        zip.add("xl/styles.xml", styles)
        zip.add("xl/worksheets/sheet1.xml", sheet(header: sessionHeader, rows: sessionRows))
        zip.add("xl/worksheets/sheet2.xml", sheet(header: summaryHeader, rows: summaryRows))
        return zip.finish()
    }

    enum Cell {
        case date(String), minutes(TimeInterval), count(Int)
    }

    /// 0 -> A, 25 -> Z, 26 -> AA
    static func columnName(_ index: Int) -> String {
        var n = index + 1, name = ""
        while n > 0 {
            let r = (n - 1) % 26
            name = String(UnicodeScalar(UInt8(65 + r))) + name
            n = (n - 1) / 26
        }
        return name
    }

    /// Excel counts days from 1899-12-30.
    static func excelSerial(_ day: String) -> Int? {
        let utc = TimeZone(identifier: "UTC")!
        guard let date = DayKey.date(from: day, timeZone: utc),
              let epoch = DayKey.date(from: "1899-12-30", timeZone: utc) else { return nil }
        return Int((date.timeIntervalSince(epoch) / 86_400).rounded())
    }

    private static func sheet(header: [String], rows: [[Cell]]) -> String {
        var xml = xmlHeader + "<worksheet xmlns=\"\(main)\">"
        xml += "<sheetViews><sheetView workbookViewId=\"0\"><pane xSplit=\"1\" ySplit=\"1\" topLeftCell=\"B2\" activePane=\"bottomRight\" state=\"frozen\"/></sheetView></sheetViews>"
        xml += "<cols><col min=\"1\" max=\"\(header.count)\" width=\"16\" customWidth=\"1\"/></cols><sheetData><row r=\"1\">"
        for (c, title) in header.enumerated() {
            xml += "<c r=\"\(columnName(c))1\" s=\"1\" t=\"inlineStr\"><is><t>\(title)</t></is></c>"
        }
        xml += "</row>"
        for (r, row) in rows.enumerated() {
            xml += "<row r=\"\(r + 2)\">"
            for (c, cell) in row.enumerated() {
                let ref = "\(columnName(c))\(r + 2)"
                switch cell {
                case .date(let day):
                    if let serial = excelSerial(day) { xml += "<c r=\"\(ref)\" s=\"2\"><v>\(serial)</v></c>" }
                case .minutes(let seconds):
                    // Whole tenths of a second, so values stay tidy.
                    xml += "<c r=\"\(ref)\" s=\"3\"><v>\((seconds * 10).rounded() / 600)</v></c>"
                case .count(let n):
                    xml += "<c r=\"\(ref)\"><v>\(n)</v></c>"
                }
            }
            xml += "</row>"
        }
        return xml + "</sheetData></worksheet>"
    }

    private static let xmlHeader = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>\n"
    private static let main = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    private static let rel = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
    private static let pkgRel = "http://schemas.openxmlformats.org/package/2006/relationships"
    private static let type = "application/vnd.openxmlformats-officedocument.spreadsheetml"

    private static let contentTypes = xmlHeader + """
    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\
    <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\
    <Default Extension="xml" ContentType="application/xml"/>\
    <Override PartName="/xl/workbook.xml" ContentType="\(type).sheet.main+xml"/>\
    <Override PartName="/xl/styles.xml" ContentType="\(type).styles+xml"/>\
    <Override PartName="/xl/worksheets/sheet1.xml" ContentType="\(type).worksheet+xml"/>\
    <Override PartName="/xl/worksheets/sheet2.xml" ContentType="\(type).worksheet+xml"/>\
    </Types>
    """

    private static let rootRelationships = xmlHeader + """
    <Relationships xmlns="\(pkgRel)"><Relationship Id="rId1" Type="\(rel)/officeDocument" Target="xl/workbook.xml"/></Relationships>
    """

    private static let workbookXML = xmlHeader + """
    <workbook xmlns="\(main)" xmlns:r="\(rel)"><sheets>\
    <sheet name="Sessions" sheetId="1" r:id="rId1"/><sheet name="Summary" sheetId="2" r:id="rId2"/>\
    </sheets></workbook>
    """

    private static let workbookRelationships = xmlHeader + """
    <Relationships xmlns="\(pkgRel)">\
    <Relationship Id="rId1" Type="\(rel)/worksheet" Target="worksheets/sheet1.xml"/>\
    <Relationship Id="rId2" Type="\(rel)/worksheet" Target="worksheets/sheet2.xml"/>\
    <Relationship Id="rId3" Type="\(rel)/styles" Target="styles.xml"/>\
    </Relationships>
    """

    /// Cell styles: 0 plain, 1 bold header, 2 date, 3 two decimals.
    private static let styles = xmlHeader + """
    <styleSheet xmlns="\(main)"><numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy\\-mm\\-dd"/></numFmts>\
    <fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>\
    <fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>\
    <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>\
    <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>\
    <cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>\
    <xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>\
    <xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>\
    <xf numFmtId="2" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>\
    <cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>
    """
}
