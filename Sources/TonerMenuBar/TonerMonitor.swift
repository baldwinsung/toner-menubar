
import Foundation
import SwiftSnmpKit

struct TonerSupply {
    let name: String
    let percent: Int?
    let level: Int?
    let maxCapacity: Int?
    /// What the printer's alert table says about this supply, if anything.
    var condition: SupplyCondition? = nil

    /// "42%", "very low, replace soon", "42%, low" or "level unknown".
    var levelText: String {
        switch (percent, condition) {
        case let (percent?, condition?): return "\(percent)%, \(condition.rawValue)"
        case let (percent?, nil): return "\(percent)%"
        case let (nil, condition?): return condition.rawValue
        case (nil, nil): return "level unknown"
        }
    }

    var shortCode: String {
        let lower = name.lowercased()
        if lower.contains("black") { return "B" }
        if lower.contains("cyan") { return "C" }
        if lower.contains("magenta") { return "M" }
        if lower.contains("yellow") { return "Y" }
        return String(name.prefix(1)).uppercased()
    }
}

/// Printers stop giving a percentage near the end of a cartridge and raise an
/// alert instead, e.g. HP's "cartridgeBeyondVeryLow".
enum SupplyCondition: String {
    case empty = "empty, replace now"
    case veryLow = "very low, replace soon"
    case low = "low"

    init?(alert: String) {
        let text = alert.lowercased().filter { $0.isLetter }
        if text.contains("verylow") || text.contains("almostempty") { self = .veryLow }
        else if text.contains("empty") || text.contains("depleted") { self = .empty }
        else if text.contains("low") { self = .low }
        else { return nil }
    }
}

/// One row of the printer's alert table (prtAlertTable).
struct PrinterAlert {
    let text: String
    /// The part of the printer it is about; 11 = supplies.
    let group: Int?
    /// Which one in that group, e.g. the supply number.
    let index: Int?
}

struct PaperTray {
    let name: String
    let level: Int?
    let maxCapacity: Int?

    var percent: Int? {
        guard let max = maxCapacity, let lvl = level, max > 0, lvl >= 0 else { return nil }
        return min(100, Swift.max(0, (lvl * 100) / max))
    }
}

/// Which protocol produced a reading. Printers that answer one often refuse the other.
enum StatusSource: String {
    case snmp = "SNMP"
    case ipp = "IPP"
    case unreachable = "unreachable"
}

struct PrinterStatus {
    let supplies: [TonerSupply]
    let paperTrays: [PaperTray]
    let pageCount: Int?
    let isOnline: Bool
    var source: StatusSource = .snmp
    var alerts: [PrinterAlert] = []
}

class TonerMonitor {

    private let community = "public"

    // RFC 3805 Printer MIB OIDs
    private let supplyDescriptionOID = "1.3.6.1.2.1.43.11.1.1.6.1"
    private let supplyMaxCapacityOID = "1.3.6.1.2.1.43.11.1.1.8.1"
    private let supplyLevelOID       = "1.3.6.1.2.1.43.11.1.1.9.1"
    private let pageCountOID         = "1.3.6.1.2.1.43.10.2.1.4.1.1"
    private let printerStatusOID     = "1.3.6.1.2.1.25.3.2.1.5.1"

    // RFC 3805 Input (paper tray) OIDs
    private let inputDescriptionOID  = "1.3.6.1.2.1.43.8.2.1.18.1"
    private let inputMaxCapacityOID  = "1.3.6.1.2.1.43.8.2.1.9.1"
    private let inputCurrentLevelOID = "1.3.6.1.2.1.43.8.2.1.10.1"
    private let inputMediaNameOID    = "1.3.6.1.2.1.43.8.2.1.12.1"

    // RFC 3805 alert table columns
    private let alertGroupOID        = "1.3.6.1.2.1.43.18.1.1.4"
    private let alertGroupIndexOID   = "1.3.6.1.2.1.43.18.1.1.5"
    private let alertDescriptionOID  = "1.3.6.1.2.1.43.18.1.1.8"
    private let alertGroupSupplies   = 11

    private func snmpGet(host: String, oid: String) async -> Result<SnmpVariableBinding, Error> {
        await SnmpGate.shared.send(host: host, command: .getRequest, community: community, oid: oid)
    }

    private func snmpGetNext(host: String, oid: String) async -> Result<SnmpVariableBinding, Error> {
        await SnmpGate.shared.send(host: host, command: .getNextRequest, community: community, oid: oid)
    }

    func fetch(host: String, uri: String? = nil, completion: @escaping (PrinterStatus) -> Void) {
        Task {
            let status = await fetchAsync(host: host, uri: uri)
            completion(status)
        }
    }

    private func fetchAsync(host: String, uri: String?) async -> PrinterStatus {
        let unreachable = PrinterStatus(
            supplies: [], paperTrays: [], pageCount: nil, isOnline: false, source: .unreachable
        )
        guard !host.isEmpty else { return unreachable }

        var snmpStatus: PrinterStatus?

        if await checkOnline(host: host) {
            async let suppliesResult = fetchAllSupplies(host: host)
            async let pageCountResult = fetchPageCount(host: host)
            async let traysResult = fetchAllPaperTrays(host: host)

            async let alertsResult = fetchAlerts(host: host)

            let alerts = await alertsResult
            let supplies = await suppliesResult.map { index, supply in
                var supply = supply
                supply.condition = alerts
                    .filter { $0.group == alertGroupSupplies && $0.index == index }
                    .compactMap { SupplyCondition(alert: $0.text) }.first
                return supply
            }
            let pageCount = await pageCountResult
            let trays = await traysResult

            let status = PrinterStatus(
                supplies: supplies, paperTrays: trays, pageCount: pageCount, isOnline: true, source: .snmp, alerts: alerts
            )
            if !supplies.isEmpty { return status }
            // Answered SNMP but exposes no Printer MIB — IPP may still have the levels.
            snmpStatus = status
        }

        // Plenty of current printers ship with SNMP disabled but always answer IPP.
        if let ippStatus = await fetchOverIPP(host: host, uri: uri) {
            return ippStatus
        }

        return snmpStatus ?? unreachable
    }

    private func fetchOverIPP(host: String, uri: String?) async -> PrinterStatus? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: IPPMonitor.fetch(host: host, uri: uri))
            }
        }
    }

    private func checkOnline(host: String) async -> Bool {
        let result = await snmpGet(host: host, oid: printerStatusOID)
        switch result {
        case .success: return true
        case .failure: return false
        }
    }

    private func fetchAllSupplies(host: String) async -> [(Int, TonerSupply)] {
        let entries = await walkSupplyDescriptions(host: host)
        return await fetchSupplyLevels(host: host, entries: entries)
    }

    /// Walk the supply description subtree to discover all supply entries.
    private func walkSupplyDescriptions(host: String) async -> [(index: Int, name: String)] {
        var results: [(index: Int, name: String)] = []
        var currentOID = supplyDescriptionOID

        while true {
            let result = await snmpGetNext(host: host, oid: currentOID)

            guard case .success(let binding) = result else { break }

            let returnedOID = binding.oid.description
            // Check we're still under the supply description subtree
            guard returnedOID.hasPrefix(supplyDescriptionOID + ".") else { break }
            // endOfMibView means no more entries
            if case .endOfMibView = binding.value { break }

            let components = returnedOID.split(separator: ".")
            guard let indexStr = components.last, let index = Int(indexStr) else { break }

            let name: String
            switch binding.value {
            case .octetString(let data):
                name = Self.normalizeName(String(data: data, encoding: .utf8)) ?? "Supply \(index)"
            default:
                name = "Supply \(index)"
            }

            results.append((index: index, name: name))
            currentOID = returnedOID
        }

        return results
    }

    private func fetchSupplyLevels(host: String, entries: [(index: Int, name: String)]) async -> [(Int, TonerSupply)] {
        var supplies: [(Int, TonerSupply)] = []

        for (index, name) in entries {
            let maxOID = "\(supplyMaxCapacityOID).\(index)"
            let levelOID = "\(supplyLevelOID).\(index)"

            async let maxResult = snmpGet(host: host, oid: maxOID)
            async let levelResult = snmpGet(host: host, oid: levelOID)

            let maxBinding = await maxResult
            let levelBinding = await levelResult

            let maxCapacity = extractInt(from: maxBinding)
            let level = extractInt(from: levelBinding)

            let percent: Int?
            if let max = maxCapacity, let lvl = level, max > 0, lvl >= 0 {
                percent = min(100, Swift.max(0, (lvl * 100) / max))
            } else {
                // Negative values (-1, -2, -3) per RFC 3805 = indeterminate
                percent = nil
            }

            supplies.append((index, TonerSupply(name: name, percent: percent, level: level, maxCapacity: maxCapacity)))
        }

        return supplies
    }

    private func fetchAllPaperTrays(host: String) async -> [PaperTray] {
        let entries = await walkPaperTrayDescriptions(host: host)
        var trays: [PaperTray] = []

        for (index, name) in entries {
            let maxOID = "\(inputMaxCapacityOID).\(index)"
            let levelOID = "\(inputCurrentLevelOID).\(index)"

            async let maxResult = snmpGet(host: host, oid: maxOID)
            async let levelResult = snmpGet(host: host, oid: levelOID)

            let maxCapacity = extractInt(from: await maxResult)
            let level = extractInt(from: await levelResult)

            trays.append(PaperTray(name: name, level: level, maxCapacity: maxCapacity))
        }

        return trays
    }

    private func walkPaperTrayDescriptions(host: String) async -> [(index: Int, name: String)] {
        var results: [(index: Int, name: String)] = []
        var currentOID = inputDescriptionOID

        while true {
            let result = await snmpGetNext(host: host, oid: currentOID)

            guard case .success(let binding) = result else { break }

            let returnedOID = binding.oid.description
            guard returnedOID.hasPrefix(inputDescriptionOID + ".") else { break }
            if case .endOfMibView = binding.value { break }

            let components = returnedOID.split(separator: ".")
            guard let indexStr = components.last, let index = Int(indexStr) else { break }

            let name: String
            switch binding.value {
            case .octetString(let data):
                name = Self.normalizeName(String(data: data, encoding: .utf8)) ?? "Tray \(index)"
            default:
                name = "Tray \(index)"
            }

            results.append((index: index, name: name))
            currentOID = returnedOID
        }

        return results
    }

    /// Active alerts. The rows end in one number on some printers and two on
    /// others, so keep whatever follows the column as the row's key.
    private func fetchAlerts(host: String) async -> [PrinterAlert] {
        var alerts: [PrinterAlert] = []
        var currentOID = alertDescriptionOID
        while alerts.count < 20 {
            guard case .success(let binding) = await snmpGetNext(host: host, oid: currentOID) else { break }
            let returnedOID = binding.oid.description
            guard returnedOID.hasPrefix(alertDescriptionOID + "."), returnedOID != currentOID,
                  case .octetString(let data) = binding.value else { break }
            let row = returnedOID.dropFirst(alertDescriptionOID.count)
            let group = extractInt(from: await snmpGet(host: host, oid: alertGroupOID + row))
            let index = extractInt(from: await snmpGet(host: host, oid: alertGroupIndexOID + row))
            if let text = Self.normalizeName(String(data: data, encoding: .utf8)) {
                alerts.append(PrinterAlert(text: text, group: group, index: index))
            }
            currentOID = returnedOID
        }
        return alerts
    }

    private func fetchPageCount(host: String) async -> Int? {
        let result = await snmpGet(host: host, oid: pageCountOID)
        return extractInt(from: result)
    }

    /// Printers pad descriptions into fixed-width fields, e.g.
    /// "Black Cartridge HP     W2180A". Collapse that for display.
    private static func normalizeName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let collapsed = raw.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return collapsed.isEmpty ? nil : collapsed
    }

    private func extractInt(from result: Result<SnmpVariableBinding, Error>) -> Int? {
        guard case .success(let binding) = result else { return nil }
        switch binding.value {
        case .integer(let value):
            return Int(value)
        case .counter32(let value):
            return Int(value)
        case .gauge32(let value):
            return Int(value)
        case .counter64(let value):
            return Int(value)
        default:
            return nil
        }
    }
}
