import SwiftUI
import Foundation
import AppKit
import UniformTypeIdentifiers
import IOKit

// ============================================================
// 磁盘查看工具Pro v2 — SMART 全维度信息 + 深度性能测试
// 后端引擎: smartctl (smartmontools 7.3, 自带)
// ============================================================

// MARK: - 工具函数

func runProgram(_ exe: String, _ args: [String]) -> String {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: exe)
    p.arguments = args
    let out = Pipe()
    p.standardOutput = out
    p.standardError = out
    do { try p.run() } catch { return "" }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return String(data: data, encoding: .utf8) ?? ""
}

func runProgramData(_ exe: String, _ args: [String]) -> Data {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: exe)
    p.arguments = args
    let out = Pipe()
    p.standardOutput = out
    p.standardError = Pipe()
    do { try p.run() } catch { return Data() }
    let data = out.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return data
}

func parsePlist(_ data: Data) -> [String: Any]? {
    (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
}

func firstInt(_ s: String) -> Int? {
    var out = ""
    var started = false
    for ch in s {
        if ch.isNumber { out.append(ch); started = true }
        else if started && ch == "," { continue }
        else if started { break }
    }
    return Int(out)
}

func firstDouble(_ s: String) -> Double? {
    var out = ""
    var seenDot = false
    var started = false
    for ch in s {
        if ch.isNumber { out.append(ch); started = true }
        else if ch == "." && !seenDot && started { out.append("."); seenDot = true }
        else if started && ch == "," { continue }
        else if started { break }
    }
    return Double(out)
}

func bracketText(_ s: String) -> String? {
    guard let a = s.firstIndex(of: "["), let b = s.lastIndex(of: "]"), a < b else { return nil }
    return String(s[s.index(after: a)..<b])
}

func fmtBytes(_ b: Double) -> String {
    let units = ["B", "KB", "MB", "GB", "TB", "PB"]
    var v = b
    var i = 0
    while v >= 1000.0 && i < units.count - 1 { v /= 1000.0; i += 1 }
    return String(format: "%.2f %@", v, units[i])
}

/// 数字加千分位
func groupNum(_ n: Int64) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    return f.string(from: NSNumber(value: n)) ?? "\(n)"
}

func groupNum(_ s: String) -> String {
    guard let v = Int64(s.replacingOccurrences(of: ",", with: "")) else { return s }
    return groupNum(v)
}

func fmtHours(_ h: Int?) -> String {
    guard let h = h else { return "—" }
    if h < 48 { return "\(h) 小时" }
    return String(format: "%d 天 (%d 小时)", h / 24, h)
}

// MARK: - 名称翻译表（友好显示名）

let healthLabels: [String: String] = [
    "Critical Warning": "严重警告状态",
    "Temperature": "当前温度",
    "Available Spare": "备用块剩余",
    "Available Spare Threshold": "备用块警告阈值",
    "Percentage Used": "寿命已消耗",
    "Data Units Read": "累计读取量",
    "Data Units Written": "累计写入量",
    "Host Read Commands": "主机读命令数",
    "Host Write Commands": "主机写命令数",
    "Controller Busy Time": "控制器繁忙时间",
    "Power Cycles": "通电次数",
    "Power On Hours": "通电时间",
    "Unsafe Shutdowns": "异常断电次数",
    "Media and Data Integrity Errors": "介质/数据完整性错误",
    "Error Information Log Entries": "错误日志条目",
    "Warning  Comp. Temperature Time": "警告温度累计时间",
    "Critical Comp. Temperature Time": "临界温度累计时间",
    "Warning Comp. Temperature Time": "警告温度累计时间",
    "Temperature Sensor 1": "温度传感器1",
    "Temperature Sensor 2": "温度传感器2",
    "Power Management Events": "电源管理事件",
    "Hardware ECC Recovered": "硬件ECC纠错",
    "Reallocated Event Count": "重映射事件计数",
    "Current Pending Sector": "待重映射扇区",
    "Offline Uncorrectable": "离线无法校正扇区",
    "UDMA CRC Error Count": "UDMA CRC错误",
    "Write Error Rate": "写入错误率",
    "Read Error Rate": "读取错误率",
    "Reallocated_Sector_Ct": "重映射扇区数",
    "Power_On_Hours": "通电时间",
    "Power_Cycle_Count": "通电次数",
    "Temperature_Celsius": "温度",
    "SSD_Life_Left": "寿命剩余",
    "Media_Wearout_Indicator": "磨损指示",
    "Total_LBAs_Written": "累计写入(LBA)",
    "Total_LBAs_Read": "累计读取(LBA)",
]

let infoLabels: [String: String] = [
    "Model Number": "型号",
    "Device Model": "型号",
    "Model Family": "型号系列",
    "Serial Number": "序列号",
    "Firmware Version": "固件版本",
    "User Capacity": "用户容量",
    "Namespace 1 Size/Capacity": "命名空间1容量",
    "Namespace 1 Formatted LBA Size": "LBA 格式化大小",
    "LBA Size": "LBA 大小",
    "Sector Sizes": "扇区大小",
    "Logical Block Size": "逻辑块大小",
    "Rotation Rate": "转速",
    "Form Factor": "外形规格",
    "Interface": "接口",
    "SATA Version": "SATA 版本",
    "NVMe Version": "NVMe 版本",
    "ATA Version": "ATA 版本",
    "Transport": "传输协议",
    "PCI Vendor/Subsystem ID": "PCI 厂商/子系统 ID",
    "IEEE OUI Identifier": "IEEE OUI",
    "Controller ID": "控制器 ID",
    "Number of Namespaces": "命名空间数",
    "Firmware Updates": "固件升级能力",
    "Optional Admin Commands": "可选管理命令",
    "Optional NVM Commands": "可选 NVM 命议",
    "Maximum Data Transfer Size": "最大单次传输",
    "Warning  Comp. Temp. Threshold": "警告温度阈值",
    "Critical Comp. Temp. Threshold": "临界温度阈值",
    "Warning Comp. Temp. Threshold": "警告温度阈值",
    "SMART support is": "SMART 支持",
    "SMART support available": "SMART 可用",
    "SMART support enabled": "SMART 已启用",
    "SMART enabled": "SMART 已启用",
    "Product": "产品名",
    "Revision": "版本",
    "Local Time is": "本机时间",
]

let smartRawLabels: [String: String] = [
    "TEMPERATURE": "温度 (Kelvin)",
    "PERCENTAGE_USED": "寿命已消耗 %",
    "AVAILABLE_SPARE": "备用块剩余 %",
    "AVAILABLE_SPARE_THRESHOLD": "备用块阈值 %",
    "DATA_UNITS": "数据单元读取 (×512B)",
    "DATA_UNITS_WRITTEN": "数据单元写入 (×512B)",
    "HOST_READ_COMMANDS": "主机读命令数",
    "HOST_WRITE_COMMANDS": "主机写命令数",
    "POWER_ON_HOURS": "通电小时数",
    "POWER_CYCLES": "通电次数",
    "UNSAFE_SHUTDOWNS": "异常断电次数",
    "MEDIA_ERRORS": "介质错误数",
    "NUM_ERROR_INFO_LOG_ENTRIES": "错误日志条目数",
    "CONTROLLER_BUSY_TIME": "控制器繁忙时间",
    "DATA_UNITS_READ": "数据单元读取 (×512B)",
]

// MARK: - 数据模型

struct SmartAttribute: Identifiable {
    let id: Int
    let name: String
    let value: String
    let worst: String
    let thresh: String
    let type: String
    let whenFailed: String
    let raw: String

    var isWarning: Bool {
        if whenFailed != "-" && !whenFailed.isEmpty { return true }
        if let t = Int(thresh), t > 0, let v = Int(value), v <= t { return true }
        return false
    }
}

struct DiskHealth: Identifiable {
    let id: String
    let deviceNode: String
    var sizeBytes: Int64 = 0
    var internalDisk = false
    var busProtocol = ""
    var mediaName = ""
    var mountPoints: [String] = []

    // diskutil 附加信息
    var deviceBlockSize: Int = 0
    var solidState: Bool? = nil
    var smartStatus = ""
    var mediaType = ""
    var deviceTreePath = ""
    var ioKitSize: Int64 = 0
    var smartRaw: [(String, String)] = []

    var model = "未知设备"
    var serial = ""
    var firmware = ""
    var healthOK: Bool? = nil
    var healthText = "未知"
    var tempC: Int? = nil
    var lifeRemainingPct: Int? = nil
    var sparePct: Int? = nil
    var spareThresholdPct: Int? = nil
    var criticalWarning = ""
    var readText = ""
    var writeText = ""
    var readBytes: Double? = nil
    var writeBytes: Double? = nil
    var powerOnHours: Int? = nil
    var powerCycles: Int? = nil
    var unsafeShutdowns: Int? = nil
    var mediaErrors: Int? = nil
    var errorLogEntries: Int? = nil

    // 详细原始信息
    var attributes: [SmartAttribute] = []
    var infoKV: [(String, String)] = []
    var healthKV: [(String, String)] = []
    var powerStates: [String] = []
    var deviceStats: [(String, String)] = []
    var phyCounters: [String] = []
    var otherSections: [(String, [String])] = []
    var rawReport = ""
    var smartUnavailableReason: String? = nil

    /// 0 = 健康, 1 = 注意, 2 = 警告/失败
    var statusLevel: Int {
        if smartUnavailableReason != nil { return 1 }
        if healthOK == false { return 2 }
        if (mediaErrors ?? 0) > 0 { return 2 }
        if let life = lifeRemainingPct, life <= 10 { return 2 }
        if let t = tempC, t >= 65 { return 1 }
        if let life = lifeRemainingPct, life <= 30 { return 1 }
        if attributes.contains(where: { $0.isWarning }) { return 1 }
        return 0
    }

    var statusColor: Color {
        switch statusLevel {
        case 0: return .green
        case 1: return .orange
        default: return .red
        }
    }

    var statusText: String {
        if smartUnavailableReason != nil { return "SMART 不可用" }
        switch statusLevel {
        case 0: return "健康"
        case 1: return "注意"
        default: return "警告"
        }
    }
}

struct ParsedSmart {
    var model = ""
    var serial = ""
    var firmware = ""
    var healthOK: Bool? = nil
    var healthText = "未知"
    var tempC: Int? = nil
    var lifeRemainingPct: Int? = nil
    var sparePct: Int? = nil
    var spareThreshPct: Int? = nil
    var criticalWarning = ""
    var readText = ""
    var writeText = ""
    var readBytes: Double? = nil
    var writeBytes: Double? = nil
    var powerOnHours: Int? = nil
    var powerCycles: Int? = nil
    var unsafeShutdowns: Int? = nil
    var mediaErrors: Int? = nil
    var errorLogEntries: Int? = nil
    var attributes: [SmartAttribute] = []
    var infoKV: [(String, String)] = []
    var healthKV: [(String, String)] = []
    var powerStates: [String] = []
    var deviceStats: [(String, String)] = []
    var phyCounters: [String] = []
    var otherSections: [(String, [String])] = []
}

// MARK: - smartctl 输出解析（分节全量采集）

func parseSmartctl(_ text: String) -> ParsedSmart {
    var p = ParsedSmart()

    // 第一遍：按 "=== START OF X SECTION ===" 切分
    var sections: [(String, [String])] = []
    var current = "HEADER"
    var lines: [String] = []
    for rawLine in text.split(separator: "\n", omittingEmptySubsequences: false) {
        let line = String(rawLine).trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("=== START OF "), line.hasSuffix(" ===") {
            sections.append((current, lines))
            lines = []
            var name = String(line.dropFirst("=== START OF ".count))
            if name.hasSuffix(" SECTION ===") { name = String(name.dropLast(" SECTION ===".count)) }
            else { name = String(name.dropLast(" ===".count)) }
            current = name
            continue
        }
        lines.append(line)
    }
    sections.append((current, lines))

    // 第二遍：逐节解析
    for (name, body) in sections {
        if name == "INFORMATION" {
            for line in body {
                guard let cIdx = line.firstIndex(of: ":") else { continue }
                let key = String(line[..<cIdx]).trimmingCharacters(in: .whitespaces)
                let value = String(line[line.index(after: cIdx)...]).trimmingCharacters(in: .whitespaces)
                p.infoKV.append((key, value))
                switch key {
                case "Model Number", "Device Model":
                    if key == "Model Number" || p.model.isEmpty { p.model = value }
                case "Model Family":
                    if p.model.isEmpty { p.model = value }
                case "Serial Number": p.serial = value
                case "Firmware Version": p.firmware = value
                default: break
                }
            }
        } else if name.contains("SMART DATA") {
            var inAttrTable = false
            var inPowerStates = false
            for line in body {
                if line.hasPrefix("ID# ATTRIBUTE_NAME") { inAttrTable = true; inPowerStates = false; continue }
                if line.hasPrefix("Supported Power States") { inPowerStates = true; continue }
                if inAttrTable {
                    let toks = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
                    if toks.count >= 10, let idn = Int(toks[0]) {
                        let rawVal = toks[9...].joined(separator: " ")
                        p.attributes.append(SmartAttribute(
                            id: idn, name: toks[1], value: toks[3], worst: toks[4],
                            thresh: toks[5], type: toks[6], whenFailed: toks[8], raw: rawVal))
                    }
                    continue
                }
                if inPowerStates {
                    if line.isEmpty { inPowerStates = false; continue }
                    p.powerStates.append(line)
                    continue
                }
                guard let cIdx = line.firstIndex(of: ":") else { continue }
                let key = String(line[..<cIdx]).trimmingCharacters(in: .whitespaces)
                let value = String(line[line.index(after: cIdx)...]).trimmingCharacters(in: .whitespaces)
                p.healthKV.append((key, value))
                switch key {
                case "SMART overall-health self-assessment test result", "SMART Health Status":
                    p.healthText = value
                    let up = value.uppercased()
                    if up.contains("PASSED") || up.contains("OK") { p.healthOK = true }
                    else if up.contains("FAIL") { p.healthOK = false }
                case "Temperature": p.tempC = firstInt(value)
                case "Available Spare": p.sparePct = firstInt(value)
                case "Available Spare Threshold": p.spareThreshPct = firstInt(value)
                case "Percentage Used":
                    if let u = firstInt(value) { p.lifeRemainingPct = max(0, 100 - u) }
                case "Critical Warning": p.criticalWarning = value
                case "Data Units Read":
                    p.readText = bracketText(value) ?? value
                    if let n = firstDouble(value) { p.readBytes = n * 512000.0 }
                case "Data Units Written":
                    p.writeText = bracketText(value) ?? value
                    if let n = firstDouble(value) { p.writeBytes = n * 512000.0 }
                case "Power On Hours": p.powerOnHours = firstInt(value)
                case "Power Cycles": p.powerCycles = firstInt(value)
                case "Unsafe Shutdowns": p.unsafeShutdowns = firstInt(value)
                case "Media and Data Integrity Errors": p.mediaErrors = firstInt(value)
                case "Error Information Log Entries": p.errorLogEntries = firstInt(value)
                default: break
                }
            }
        } else if name == "DEVICE STATISTICS" {
            for line in body {
                let toks = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
                if toks.count >= 3, toks[0].hasPrefix("0x") {
                    let value = toks.last ?? ""
                    let desc = toks[1..<(toks.count - 1)].joined(separator: " ")
                    p.deviceStats.append(("\(toks[0]) \(desc)", value))
                }
            }
        } else if name.contains("PHY EVENT") {
            p.phyCounters.append(contentsOf: body.filter { !$0.isEmpty })
        } else if name != "HEADER" {
            let nonEmpty = body.filter { !$0.isEmpty && !$0.hasPrefix("Copyright") && !$0.hasPrefix("smartctl comes") }
            if !nonEmpty.isEmpty {
                p.otherSections.append((name, nonEmpty))
            }
        }
    }
    return p
}

// MARK: - 引擎与磁盘扫描

func locateSmartctl() -> String {
    var candidates: [String] = []
    if let res = Bundle.main.resourcePath {
        candidates.append(res + "/smartctl")
        candidates.append(res + "/smartctl_legacy")
    }
    candidates.append("/Applications/磁盘查看工具.app/Contents/Resources/smartctl")
    candidates.append("/opt/homebrew/sbin/smartctl")
    candidates.append("/opt/homebrew/bin/smartctl")
    candidates.append("/usr/local/sbin/smartctl")
    candidates.append("/usr/local/bin/smartctl")
    candidates.append("/usr/sbin/smartctl")
    for c in candidates where FileManager.default.isExecutableFile(atPath: c) { return c }
    // 最后按 PATH 查找
    for dir in (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":") {
        let c = "\(dir)/smartctl"
        if FileManager.default.isExecutableFile(atPath: c) { return c }
    }
    return ""
}

func apfsMountMap() -> [String: [String]] {
    var map: [String: [String]] = [:]
    var devMount: [String: String] = [:]
    for rawLine in runProgram("/sbin/mount", []).split(separator: "\n") {
        let line = String(rawLine)
        guard line.hasPrefix("/dev/"), let r = line.range(of: " on ") else { continue }
        let dev = String(line["/dev/".endIndex..<r.lowerBound])
        let rest = line[r.upperBound...]
        let mpEnd = rest.range(of: " (")?.lowerBound ?? rest.endIndex
        devMount[dev] = String(rest[..<mpEnd])
    }
    let data = runProgramData("/usr/sbin/diskutil", ["apfs", "list", "-plist"])
    guard let root = parsePlist(data),
          let containers = root["Containers"] as? [[String: Any]] else { return map }
    for c in containers {
        let stores = (c["PhysicalStores"] as? [[String: Any]]) ?? []
        var physIds: [String] = []
        for s in stores {
            if let dev = s["DeviceIdentifier"] as? String {
                let digits = dev.dropFirst(4).prefix(while: { $0.isNumber })
                physIds.append("disk" + digits)
            }
        }
        let volumes = (c["Volumes"] as? [[String: Any]]) ?? []
        for v in volumes {
            guard let dev = v["DeviceIdentifier"] as? String,
                  let mp = devMount[dev], !mp.isEmpty else { continue }
            for pid in physIds { map[pid, default: []].append(mp) }
        }
    }
    for (k, v) in map {
        map[k] = v.sorted { a, b in
            func rank(_ s: String) -> Int {
                if s == "/" { return 2 }
                if s.hasPrefix("/Volumes/") { return 0 }
                return 1
            }
            return rank(a) < rank(b)
        }
    }
    return map
}

/// 在给定挂载点下寻找可写测试目录
func writableTestDir(forMount mp: String) -> URL? {
    let fm = FileManager.default
    let home = fm.homeDirectoryForCurrentUser.path
    var candidates = [mp, mp + "/Users/Shared", mp + "/private/tmp", mp + "/tmp",
                      mp + "/Users/" + NSUserName()]
    if mp == "/" || mp == "/System/Volumes/Data" {
        candidates = ["/private/tmp", home] + candidates
    }
    for c in candidates where fm.isWritableFile(atPath: c) {
        return URL(fileURLWithPath: c)
    }
    return nil
}

/// 在磁盘的所有挂载点中寻找可写测试目录
func findWritableTestDir(for disk: DiskHealth) -> URL? {
    for mp in disk.mountPoints {
        if let dir = writableTestDir(forMount: mp) { return dir }
    }
    return nil
}

func scanDisks(smartctl: String) -> [DiskHealth] {
    var result: [DiskHealth] = []
    let listData = runProgramData("/usr/sbin/diskutil", ["list", "-plist", "physical"])
    guard let root = parsePlist(listData),
          let entries = root["AllDisksAndPartitions"] as? [[String: Any]] else { return [] }
    let mounts = apfsMountMap()

    for e in entries {
        guard let id = e["DeviceIdentifier"] as? String, id.hasPrefix("disk") else { continue }
        let size = (e["Size"] as? NSNumber)?.int64Value ?? 0
        var d = DiskHealth(id: id, deviceNode: "/dev/\(id)", sizeBytes: size)

        let infoData = runProgramData("/usr/sbin/diskutil", ["info", "-plist", id])
        if let info = parsePlist(infoData) {
            d.internalDisk = (info["Internal"] as? Bool) ?? false
            d.busProtocol = (info["BusProtocol"] as? String) ?? ""
            if let m = info["MediaName"] as? String { d.mediaName = m }
            d.deviceBlockSize = (info["DeviceBlockSize"] as? NSNumber)?.intValue ?? 0
            d.solidState = info["SolidState"] as? Bool
            d.smartStatus = (info["SMARTStatus"] as? String) ?? ""
            d.mediaType = (info["MediaType"] as? String) ?? ""
            d.deviceTreePath = (info["DeviceTreePath"] as? String) ?? ""
            d.ioKitSize = (info["IOKitSize"] as? NSNumber)?.int64Value ?? 0
            if let raw = info["SMARTDeviceSpecificKeysMayVaryNotGuaranteed"] as? [String: Any] {
                d.smartRaw = combineSmartRaw(raw)
            }
        }
        d.mountPoints = mounts[id] ?? []

        if smartctl.isEmpty {
            d.smartUnavailableReason = "未找到 smartctl 引擎"
            d.model = d.mediaName.isEmpty ? id : d.mediaName
            result.append(d)
            continue
        }

        let out = runProgram(smartctl, ["-T", "permissive", "-a", id])
        if out.contains("failed") && out.contains("Smartctl open device") {
            d.smartUnavailableReason = "设备不支持 SMART 直通（多为 USB 桥接芯片限制）"
            d.model = d.mediaName.isEmpty ? id : d.mediaName
            result.append(d)
            continue
        }

        let p = parseSmartctl(out)
        d.model = p.model.isEmpty ? (d.mediaName.isEmpty ? id : d.mediaName) : p.model
        d.serial = p.serial
        d.firmware = p.firmware
        d.healthOK = p.healthOK
        d.healthText = p.healthText
        d.tempC = p.tempC
        d.lifeRemainingPct = p.lifeRemainingPct
        d.sparePct = p.sparePct
        d.spareThresholdPct = p.spareThreshPct
        d.criticalWarning = p.criticalWarning
        d.readText = p.readText
        d.writeText = p.writeText
        d.readBytes = p.readBytes
        d.writeBytes = p.writeBytes
        d.powerOnHours = p.powerOnHours
        d.powerCycles = p.powerCycles
        d.unsafeShutdowns = p.unsafeShutdowns
        d.mediaErrors = p.mediaErrors
        d.errorLogEntries = p.errorLogEntries
        d.attributes = p.attributes
        d.infoKV = p.infoKV
        d.healthKV = p.healthKV
        d.powerStates = p.powerStates
        d.deviceStats = p.deviceStats
        d.phyCounters = p.phyCounters
        d.otherSections = p.otherSections

        // 从 ATA 属性补充推导
        if d.lifeRemainingPct == nil {
            if let a = p.attributes.first(where: { $0.id == 231 }),
               let v = firstInt(a.raw) { d.lifeRemainingPct = v }
            else if let a = p.attributes.first(where: { $0.id == 233 }),
                    let v = Int(a.value) { d.lifeRemainingPct = v }
        }
        if d.tempC == nil, let a = p.attributes.first(where: { $0.id == 194 }) {
            d.tempC = firstInt(a.raw)
        }
        if d.powerOnHours == nil, let a = p.attributes.first(where: { $0.id == 9 }) {
            d.powerOnHours = firstInt(a.raw)
        }
        if d.powerCycles == nil, let a = p.attributes.first(where: { $0.id == 12 }) {
            d.powerCycles = firstInt(a.raw)
        }
        if d.mediaErrors == nil {
            var sum = 0
            for a in p.attributes where [5, 197, 198].contains(a.id) {
                sum += firstInt(a.raw) ?? 0
            }
            d.mediaErrors = sum
        }
        if d.readText.isEmpty, let a = p.attributes.first(where: { $0.id == 242 }) {
            d.readText = a.raw
        }
        if d.writeText.isEmpty, let a = p.attributes.first(where: { $0.id == 241 }) {
            d.writeText = a.raw
        }
        d.rawReport = out
        result.append(d)
    }
    return result
}

/// 合并 diskutil 的 _0/_1 低高位 64 位值
func combineSmartRaw(_ raw: [String: Any]) -> [(String, String)] {
    var result: [(String, String)] = []
    var lows: [String: Int64] = [:]
    var highs: [String: Int64] = [:]
    var singles: [(String, Int64)] = []
    for (k, v) in raw {
        let num = (v as? NSNumber)?.int64Value ?? 0
        if k.hasSuffix("_0") { lows[String(k.dropLast(2))] = num }
        else if k.hasSuffix("_1") { highs[String(k.dropLast(2))] = num }
        else { singles.append((k, num)) }
    }
    for (k, lo) in lows {
        let hi = highs[k] ?? 0
        // _0 已可能是完整 64 位值（如 446 亿），仅在 _1 非零时按高低 32 位拼接
        let full = hi > 0 ? (hi << 32) | (lo & 0xFFFFFFFF) : lo
        let label = smartRawLabels[k] ?? k
        result.append((label, groupNum(full)))
    }
    for (k, v) in singles {
        let label = smartRawLabels[k] ?? k
        if k == "TEMPERATURE" {
            result.append((label, "\(v) K（\(v - 273)°C）"))
        } else {
            result.append((label, groupNum(v)))
        }
    }
    return result.sorted { $0.0 < $1.0 }
}

// MARK: - 快速测速

struct SpeedReport {
    var seqWriteMBs: Double
    var seqReadMBs: Double
    var randWriteIOPS: Double
    var randReadIOPS: Double
    var smallFileWriteFps: Double
    var smallFileReadFps: Double
    var sizeMB: Int
    var filePath: String
    var durationSec: Double
}

func runFullSpeedTest(at dir: URL, progress: @escaping @Sendable (String) -> Void) throws -> SpeedReport {
    let t0 = Date()
    let file = dir.appendingPathComponent(".diskhealth_speedtest.tmp")
    let sizeMB = 256
    let chunk = Data(repeating: 0xA5, count: 1 << 20)

    FileManager.default.createFile(atPath: file.path, contents: nil)
    let fh = try FileHandle(forUpdating: file)
    _ = fcntl(fh.fileDescriptor, F_NOCACHE, 1)

    progress("顺序写入 \(sizeMB)MB …")
    let w0 = Date()
    for _ in 0..<sizeMB {
        try fh.write(contentsOf: chunk)
    }
    try fh.synchronize()
    let seqWrite = Double(sizeMB) / max(0.001, Date().timeIntervalSince(w0))

    progress("顺序读取 \(sizeMB)MB …")
    try fh.seek(toOffset: 0)
    let r0 = Date()
    var total = 0
    while true {
        let d = try fh.read(upToCount: 1 << 22) ?? Data()
        if d.isEmpty { break }
        total += d.count
    }
    let seqRead = (Double(total) / 1024.0 / 1024.0) / max(0.001, Date().timeIntervalSince(r0))

    progress("4K 随机写入 (2000 次) …")
    let block = Data(repeating: 0x5A, count: 4096)
    let fileSize = UInt64(sizeMB) << 20
    let w4k0 = Date()
    for _ in 0..<2000 {
        let off = (UInt64.random(in: 0..<(fileSize - 4096)) & ~UInt64(4095))
        try fh.seek(toOffset: off)
        try fh.write(contentsOf: block)
    }
    try fh.synchronize()
    let randWriteIOPS = 2000.0 / max(0.001, Date().timeIntervalSince(w4k0))

    progress("4K 随机读取 (4000 次) …")
    let r4k0 = Date()
    for _ in 0..<4000 {
        let off = (UInt64.random(in: 0..<(fileSize - 4096)) & ~UInt64(4095))
        try fh.seek(toOffset: off)
        _ = try fh.read(upToCount: 4096)
    }
    let randReadIOPS = 4000.0 / max(0.001, Date().timeIntervalSince(r4k0))
    try fh.close()

    progress("小文件测试 (200 × 32KB) …")
    let sub = dir.appendingPathComponent(".diskhealth_smallfiles")
    try? FileManager.default.removeItem(at: sub)
    try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
    let small = Data(repeating: 0x3C, count: 32 * 1024)
    let sf0 = Date()
    for i in 0..<200 {
        try small.write(to: sub.appendingPathComponent("f\(i).dat"))
    }
    let smallWriteFps = 200.0 / max(0.001, Date().timeIntervalSince(sf0))
    let sr0 = Date()
    for i in 0..<200 {
        _ = try Data(contentsOf: sub.appendingPathComponent("f\(i).dat"))
    }
    let smallReadFps = 200.0 / max(0.001, Date().timeIntervalSince(sr0))
    try? FileManager.default.removeItem(at: sub)
    try? FileManager.default.removeItem(at: file)

    return SpeedReport(
        seqWriteMBs: seqWrite,
        seqReadMBs: seqRead,
        randWriteIOPS: randWriteIOPS,
        randReadIOPS: randReadIOPS,
        smallFileWriteFps: smallWriteFps,
        smallFileReadFps: smallReadFps,
        sizeMB: sizeMB,
        filePath: file.path,
        durationSec: Date().timeIntervalSince(t0))
}

// MARK: - 全维度深度测试

struct SeqSizeResult {
    let blockSize: String
    let writeMBs: Double
    let readMBs: Double
}

struct RandSizeResult {
    let blockSize: String
    let writeIOPS: Double
    let readIOPS: Double
    let writeMBs: Double
    let readMBs: Double
}

struct DeepReport {
    var seq: [SeqSizeResult] = []
    var rand: [RandSizeResult] = []
    var mixedIOPS: Double = 0
    var mtRandWriteIOPS: Double = 0
    var mtRandReadIOPS: Double = 0
    var sustainAvgMBs: Double = 0
    var sustainLastMBs: Double = 0
    var smallWriteFps: Double = 0
    var smallReadFps: Double = 0
    var tempBefore: Int? = nil
    var tempAfter: Int? = nil
    var filePath = ""
    var totalWrittenGB: Double = 0
    var durationSec: Double = 0
}

func readTempViaSmartctl(_ engine: String, _ diskId: String) -> Int? {
    let out = runProgram(engine, ["-T", "permissive", "-a", diskId])
    let p = parseSmartctl(out)
    return p.tempC
}

/// 全维度深度测试：多块大小顺序读写 ×2轮、随机多块大小、混合读写、多线程 IOPS、持续写入、小文件
func runDeepTest(at dir: URL, engine: String, diskId: String,
                 progress: @escaping @Sendable (String) -> Void) throws -> DeepReport {
    let t0 = Date()
    var report = DeepReport()
    report.tempBefore = readTempViaSmartctl(engine, diskId)

    let file = dir.appendingPathComponent(".diskhealth_deeptest.tmp")
    let totalMB = 256
    let fileSize = UInt64(totalMB) << 20
    FileManager.default.createFile(atPath: file.path, contents: nil)
    let fh = try FileHandle(forUpdating: file)
    _ = fcntl(fh.fileDescriptor, F_NOCACHE, 1)
    var writtenGB = 0.0

    // 1) 预热
    progress("预热 (128MB) …")
    let warm = Data(repeating: 0xA5, count: 1 << 20)
    for _ in 0..<128 { try fh.write(contentsOf: warm) }
    try fh.synchronize()

    // 2) 顺序读写 × 多块大小 × 2 轮
    let seqSizes = [4096, 16384, 65536, 262144, 1048576, 4194304]
    for bs in seqSizes {
        let count = totalMB << 20 / bs
        let buf = Data(repeating: 0x5A, count: bs)
        var writeSum = 0.0
        var readSum = 0.0
        for round in 1...2 {
            progress("顺序 \(bs / 1024)KB 写入 第\(round)轮 …")
            try fh.seek(toOffset: 0)
            let w0 = Date()
            for _ in 0..<count { try fh.write(contentsOf: buf) }
            try fh.synchronize()
            writeSum += Double(totalMB) / max(0.001, Date().timeIntervalSince(w0))

            progress("顺序 \(bs / 1024)KB 读取 第\(round)轮 …")
            try fh.seek(toOffset: 0)
            let r0 = Date()
            var readCount = 0
            for _ in 0..<count {
                let d = try fh.read(upToCount: bs) ?? Data()
                if d.isEmpty { break }
                readCount += d.count
            }
            readSum += (Double(readCount) / 1024.0 / 1024.0) / max(0.001, Date().timeIntervalSince(r0))
        }
        writtenGB += Double(totalMB) * 2.0 / 1024.0
        report.seq.append(SeqSizeResult(
            blockSize: bs >= 1 << 20 ? "\(bs >> 20) MB" : "\(bs / 1024) KB",
            writeMBs: writeSum / 2.0, readMBs: readSum / 2.0))
    }

    // 3) 随机读写 × 多块大小
    let randSizes = [4096, 16384, 65536]
    for bs in randSizes {
        let ops = 5000
        let buf = Data(repeating: 0x3C, count: bs)
        progress("随机 \(bs / 1024)KB 写入 (\(ops) 次) …")
        let w0 = Date()
        for _ in 0..<ops {
            let off = (UInt64.random(in: 0..<(fileSize - UInt64(bs))) & ~UInt64(4095))
            try fh.seek(toOffset: off)
            try fh.write(contentsOf: buf)
        }
        try fh.synchronize()
        let wIOPS = Double(ops) / max(0.001, Date().timeIntervalSince(w0))

        progress("随机 \(bs / 1024)KB 读取 (\(ops) 次) …")
        let r0 = Date()
        for _ in 0..<ops {
            let off = (UInt64.random(in: 0..<(fileSize - UInt64(bs))) & ~UInt64(4095))
            try fh.seek(toOffset: off)
            _ = try fh.read(upToCount: bs)
        }
        let rIOPS = Double(ops) / max(0.001, Date().timeIntervalSince(r0))
        writtenGB += Double(ops * bs) / 1073741824.0
        report.rand.append(RandSizeResult(
            blockSize: "\(bs / 1024) KB",
            writeIOPS: wIOPS, readIOPS: rIOPS,
            writeMBs: wIOPS * Double(bs) / 1048576.0,
            readMBs: rIOPS * Double(bs) / 1048576.0))
    }

    // 4) 混合读写 70/30 (4K)
    progress("混合读写 70/30 (4K, 10000 次) …")
    let mixOps = 10000
    let mixStart = Date()
    let mixBuf = Data(repeating: 0x66, count: 4096)
    for i in 0..<mixOps {
        let off = (UInt64.random(in: 0..<(fileSize - 4096)) & ~UInt64(4095))
        try fh.seek(toOffset: off)
        if i % 10 < 7 {
            _ = try fh.read(upToCount: 4096)
        } else {
            try fh.write(contentsOf: mixBuf)
        }
    }
    try fh.synchronize()
    report.mixedIOPS = Double(mixOps) / max(0.001, Date().timeIntervalSince(mixStart))
    try fh.close()

    // 5) 多线程 4K 随机 (4 线程)
    for mode in ["读取", "写入"] {
        progress("多线程 4K 随机\(mode) (4 线程 × 2500 次) …")
        let mtStart = Date()
        DispatchQueue.concurrentPerform(iterations: 4) { _ in
            guard let h = try? FileHandle(forUpdating: file) else { return }
            _ = fcntl(h.fileDescriptor, F_NOCACHE, 1)
            let buf = Data(repeating: 0x77, count: 4096)
            for _ in 0..<2500 {
                let off = (UInt64.random(in: 0..<(fileSize - 4096)) & ~UInt64(4095))
                try? h.seek(toOffset: off)
                if mode == "读取" {
                    _ = try? h.read(upToCount: 4096)
                } else {
                    try? h.write(contentsOf: buf)
                }
            }
            try? h.synchronize()
            try? h.close()
        }
        let iops = 10000.0 / max(0.001, Date().timeIntervalSince(mtStart))
        if mode == "读取" { report.mtRandReadIOPS = iops } else { report.mtRandWriteIOPS = iops }
    }
    writtenGB += 10000.0 * 4096.0 / 1073741824.0

    // 6) 持续写入 2GB（观察缓存掉速）
    progress("持续写入 2GB（缓存掉速观察）…")
    let sh = try FileHandle(forUpdating: file)
    _ = fcntl(sh.fileDescriptor, F_NOCACHE, 1)
    let bigChunk = Data(repeating: 0xA5, count: 1 << 20)
    let susStart = Date()
    var lastWindowStart = Date()
    var lastWindowMBs = 0.0
    for i in 0..<2048 {
        try sh.write(contentsOf: bigChunk)
        if i == 1792 { // 最后 256MB 窗口开始
            try sh.synchronize()
            lastWindowStart = Date()
        }
    }
    try sh.synchronize()
    let susTotal = Date().timeIntervalSince(susStart)
    lastWindowMBs = 256.0 / max(0.001, Date().timeIntervalSince(lastWindowStart))
    try sh.close()
    report.sustainAvgMBs = 2048.0 / max(0.001, susTotal)
    report.sustainLastMBs = lastWindowMBs
    writtenGB += 2.0

    // 7) 小文件深度测试
    progress("小文件测试 (500 × 64KB) …")
    let sub = dir.appendingPathComponent(".diskhealth_deep_small")
    try? FileManager.default.removeItem(at: sub)
    try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
    let small = Data(repeating: 0x3C, count: 64 * 1024)
    let sf0 = Date()
    for i in 0..<500 {
        try small.write(to: sub.appendingPathComponent("f\(i).dat"))
    }
    report.smallWriteFps = 500.0 / max(0.001, Date().timeIntervalSince(sf0))
    let sr0 = Date()
    for i in 0..<500 {
        _ = try Data(contentsOf: sub.appendingPathComponent("f\(i).dat"))
    }
    report.smallReadFps = 500.0 / max(0.001, Date().timeIntervalSince(sr0))
    try? FileManager.default.removeItem(at: sub)
    try? FileManager.default.removeItem(at: file)

    report.tempAfter = readTempViaSmartctl(engine, diskId)
    report.filePath = file.path
    report.totalWrittenGB = writtenGB
    report.durationSec = Date().timeIntervalSince(t0)
    return report
}

// MARK: - Store

@MainActor
final class DiskStore: ObservableObject {
    @Published var disks: [DiskHealth] = []
    @Published var isScanning = false
    @Published var lastUpdated: Date? = nil
    @Published var autoRefresh = true
    @Published var enginePath = locateSmartctl()
    /// 桌面浮窗开关（持久化）
    @Published var showFloatingPanel: Bool = UserDefaults.standard.bool(forKey: "showFloatingPanel") {
        didSet { UserDefaults.standard.set(showFloatingPanel, forKey: "showFloatingPanel") }
    }
    /// 浮窗监控的磁盘："auto" = 外置优先，否则为磁盘 id（如 disk0/disk4）
    @Published var floatingDiskID: String = UserDefaults.standard.string(forKey: "floatingDiskID") ?? "auto" {
        didSet { UserDefaults.standard.set(floatingDiskID, forKey: "floatingDiskID") }
    }
    /// 截图期间临时置真：展开所有内嵌滚动区/折叠区，保证截图包含全部信息
    @Published var captureExpands = false

    // 测速状态（手动触发）
    @Published var quickReports: [String: SpeedReport] = [:]
    @Published var deepReports: [String: DeepReport] = [:]
    @Published var testStages: [String: String] = [:]   // diskId -> 当前阶段（非空表示运行中）
    @Published var testErrors: [String: String] = [:]

    init() {
        FileHandle.standardError.write(Data("[Pro] engine: \(locateSmartctl())\n".utf8))
    }

    func refresh() {
        guard !isScanning else { return }
        isScanning = true
        let engine = enginePath
        Task.detached(priority: .userInitiated) {
            let result = scanDisks(smartctl: engine)
            await MainActor.run {
                self.disks = result
                self.isScanning = false
                self.lastUpdated = .now
            }
        }
    }

    func isBusy(_ diskId: String) -> Bool {
        testStages[diskId] != nil
    }

    /// 快速测速（手动）
    func quickTest(disk: DiskHealth) {
        let id = disk.id
        guard !isBusy(id) else { return }
        guard let dir = findWritableTestDir(for: disk) else {
            testErrors[id] = "此盘没有可写的测试目录"
            return
        }
        testErrors[id] = nil
        testStages[id] = "准备中…"
        Task.detached(priority: .userInitiated) {
            do {
                let r = try runFullSpeedTest(at: dir) { s in
                    Task { @MainActor in self.testStages[id] = s }
                }
                await MainActor.run {
                    self.quickReports[id] = r
                    self.testStages[id] = nil
                }
            } catch {
                await MainActor.run {
                    self.testErrors[id] = "测速失败: \(error.localizedDescription)"
                    self.testStages[id] = nil
                }
            }
        }
    }

    /// 深度测试（手动，需二次确认，读写量大耗时长）
    func deepTest(disk: DiskHealth) {
        let id = disk.id
        guard !isBusy(id) else { return }
        guard let dir = findWritableTestDir(for: disk) else {
            testErrors[id] = "此盘没有可写的测试目录"
            return
        }
        testErrors[id] = nil
        testStages[id] = "深度测试准备中…"
        let engine = enginePath
        Task.detached(priority: .userInitiated) {
            do {
                let r = try runDeepTest(at: dir, engine: engine, diskId: id) { s in
                    Task { @MainActor in self.testStages[id] = s }
                }
                await MainActor.run {
                    self.deepReports[id] = r
                    self.testStages[id] = nil
                }
            } catch {
                await MainActor.run {
                    self.testErrors[id] = "深度测试失败: \(error.localizedDescription)"
                    self.testStages[id] = nil
                }
            }
        }
    }
}

// MARK: - Views

struct DiskHealthApp: App {
    @StateObject private var store = DiskStore()
    var body: some Scene {
        WindowGroup("磁盘查看工具Pro") {
            ContentView()
                .background(WindowAccessor())
                .environmentObject(store)
                .frame(minWidth: 1240, minHeight: 840)
        }
    }
}

/// 正常窗口行为 + 快照调试模式
final class WindowHostView: NSView {
    private var snapshotScheduled = false
    weak var store: DiskStore?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let win = window, !snapshotScheduled else { return }
        snapshotScheduled = true
        win.makeKeyAndOrderFront(nil)
        win.center()
        FileHandle.standardError.write(Data("[Pro] window ready: \(win.frame)\n".utf8))
        if let path = ProcessInfo.processInfo.environment["DISKHEALTH_SNAPSHOT_FULL"] {
            // 全量快照调试：走与工具栏“截图”按钮完全相同的捕获管线
            FileHandle.standardError.write(Data("[Pro] full snapshot -> \(path)\n".utf8))
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                self.store?.captureExpands = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    captureFullPageImage { img in
                        if let img = img,
                           let tiff = img.tiffRepresentation,
                           let bitmap = NSBitmapImageRep(data: tiff),
                           let png = bitmap.representation(using: .png, properties: [:]) {
                            try? png.write(to: URL(fileURLWithPath: path))
                            FileHandle.standardError.write(Data("[Pro] full snapshot saved: \(Int(img.size.height))pt tall\n".utf8))
                        } else {
                            FileHandle.standardError.write(Data("[Pro] full snapshot FAILED\n".utf8))
                        }
                        exit(0)
                    }
                }
            }
            return
        }
        if let path = ProcessInfo.processInfo.environment["DISKHEALTH_SNAPSHOT"] {
            FileHandle.standardError.write(Data("[Pro] snapshot -> \(path)\n".utf8))
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                if let cv = win.contentView {
                    let rep = cv.bitmapImageRepForCachingDisplay(in: cv.bounds)
                    if let rep = rep {
                        cv.cacheDisplay(in: cv.bounds, to: rep)
                        let img = NSImage(size: cv.bounds.size)
                        img.addRepresentation(rep)
                        if let tiff = img.tiffRepresentation,
                           let bitmap = NSBitmapImageRep(data: tiff),
                           let png = bitmap.representation(using: .png, properties: [:]) {
                            try? png.write(to: URL(fileURLWithPath: path))
                        }
                    }
                }
                exit(0)
            }
        }
    }
}

struct WindowAccessor: NSViewRepresentable {
    @EnvironmentObject var store: DiskStore
    func makeNSView(context: Context) -> WindowHostView {
        let v = WindowHostView()
        v.store = store
        return v
    }
    func updateNSView(_ nsView: WindowHostView, context: Context) {}
}

struct ContentView: View {
    @EnvironmentObject var store: DiskStore
    @State private var selection: String? = nil

    var body: some View {
        NavigationSplitView {
            List(store.disks, selection: $selection) { disk in
                DiskRow(disk: disk)
                    .tag(disk.id)
            }
            .navigationSplitViewColumnWidth(min: 270, ideal: 290, max: 330)
        } detail: {
            if let disk = store.disks.first(where: { $0.id == selection }) {
                DiskDetailView(disk: disk)
                    .id(disk.id)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "externaldrive")
                        .font(.system(size: 56))
                        .foregroundStyle(.tertiary)
                    Text("选择左侧磁盘查看详情")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                if store.isScanning {
                    ProgressView().controlSize(.small)
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.refresh()
                } label: {
                    Label("刷新", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(store.isScanning)
                .help("重新扫描磁盘 SMART 数据")
            }
            ToolbarItem(placement: .automatic) {
                Toggle(isOn: $store.autoRefresh) {
                    Label("自动", systemImage: "clock.arrow.circlepath")
                }
                .toggleStyle(.button)
                .help("每 30 秒自动刷新")
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    captureFullPage()
                } label: {
                    Label("截图", systemImage: "camera.viewfinder")
                }
                .help("一键截取当前磁盘全部信息（含滚动区、属性表、原始报告全量）并保存 PNG")
            }
            ToolbarItem(placement: .automatic) {
                Toggle(isOn: $store.showFloatingPanel) {
                    Label("浮窗", systemImage: "thermometer")
                }
                .toggleStyle(.button)
                .help("桌面浮窗：磁盘温度与读写速率（置于桌面层，不遮挡窗口）")
            }
            ToolbarItem(placement: .automatic) {
                Picker("浮窗磁盘", selection: $store.floatingDiskID) {
                    Text("自动（外置优先）").tag("auto")
                    Divider()
                    ForEach(store.disks) { d in
                        Text("\(d.model) (\(d.id))").tag(d.id)
                    }
                }
                .pickerStyle(.menu)
                .frame(width: 170)
                .help("选择左下角浮窗监控的磁盘（温度与读写速率）")
            }
        }
        .onAppear {
            store.refresh()
        }
        .onChange(of: store.lastUpdated) {
            if selection == nil { selection = store.disks.first?.id }
            if store.showFloatingPanel && !FloatingPanelController.shared.isVisible { syncFloatingPanel() }
        }
        .onChange(of: store.showFloatingPanel) {
            syncFloatingPanel()
        }
        .onChange(of: store.floatingDiskID) {
            syncFloatingPanel()
        }
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in
            if store.autoRefresh && !store.isScanning { store.refresh() }
        }
    }

    /// 同步桌面浮窗状态：按用户选择的目标盘监控，"auto" 时外置优先
    private func syncFloatingPanel() {
        if store.showFloatingPanel {
            let target: DiskHealth?
            if store.floatingDiskID != "auto",
               let d = store.disks.first(where: { $0.id == store.floatingDiskID }) {
                target = d
            } else {
                target = store.disks.first(where: { !$0.internalDisk }) ?? store.disks.first
            }
            FloatingPanelController.shared.show(disk: target, engine: store.enginePath)
        } else {
            FloatingPanelController.shared.hide()
        }
    }

    /// 一键全量截图：临时展开所有内嵌滚动区/折叠区 → 按全文档高度渲染 → 保存
    private func captureFullPage() {
        guard let disk = store.disks.first(where: { $0.id == selection }) else {
            showAlert("请先选择要截图的磁盘", "在左侧列表中选择一块磁盘后再点截图。")
            return
        }
        store.captureExpands = true
        // 等一帧布局完成后再渲染，确保展开后的全部内容进入截图
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            captureFullPageImage { image in
                store.captureExpands = false
                guard let image = image else {
                    showAlert("截图失败", "无法读取窗口内容，请稍后重试。")
                    return
                }
                saveFullScreenshot(image, disk: disk)
            }
        }
    }
}

struct DiskRow: View {
    let disk: DiskHealth

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(disk.statusColor)
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(disk.model)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                Text("\(fmtBytes(Double(disk.sizeBytes))) · \(disk.busProtocol.isEmpty ? "?" : disk.busProtocol) · \(disk.internalDisk ? "内置" : "外置")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let t = disk.tempC {
                Text("\(t)°C")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(t >= 60 ? Color.orange : Color.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 详情页（一屏全显）

struct DiskDetailView: View {
    let disk: DiskHealth
    @EnvironmentObject var store: DiskStore
    @State private var rawExpanded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header
                if let reason = disk.smartUnavailableReason {
                    unavailableBanner(reason)
                } else {
                    HStack(spacing: 20) {
                        RingGauge(progress: disk.healthOK == true ? 1.0 : (disk.healthOK == false ? 1.0 : 0.5),
                                  title: "健康状态",
                                  value: disk.healthOK == true ? "PASS" : (disk.healthOK == false ? "FAIL" : "—"),
                                  caption: disk.healthText,
                                  color: disk.healthOK == false ? .red : (disk.healthOK == true ? .green : .gray),
                                  size: 92)
                        RingGauge(progress: Double(disk.lifeRemainingPct ?? 0) / 100.0,
                                  title: "寿命剩余",
                                  value: disk.lifeRemainingPct.map { "\($0)%" } ?? "—",
                                  caption: disk.lifeRemainingPct.map { "已消耗 \(100 - $0)%" } ?? "不适用",
                                  color: lifeColor, size: 92)
                        RingGauge(progress: Double(disk.tempC ?? 0) / 80.0,
                                  title: "工作温度",
                                  value: disk.tempC.map { "\($0)°C" } ?? "—",
                                  caption: "警告阈值 83°C",
                                  color: tempColor, size: 92)
                        RingGauge(progress: Double(disk.sparePct ?? 0) / 100.0,
                                  title: "备用块剩余",
                                  value: disk.sparePct.map { "\($0)%" } ?? "—",
                                  caption: disk.spareThresholdPct.map { "阈值 \($0)%" } ?? "",
                                  color: (disk.sparePct ?? 100) <= (disk.spareThresholdPct ?? 0) ? .red : .green,
                                  size: 92)
                        Spacer()
                    }
                }
                SpeedSection(disk: disk)
                HStack(alignment: .top, spacing: 12) {
                    leftColumn
                    rightColumn
                }
                rawSection
            }
            .padding(16)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var lifeColor: Color {
        guard let l = disk.lifeRemainingPct else { return .gray }
        if l <= 10 { return .red }
        if l <= 30 { return .orange }
        return .green
    }

    private var tempColor: Color {
        guard let t = disk.tempC else { return .gray }
        if t >= 65 { return .red }
        if t >= 50 { return .orange }
        return .green
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 10) {
                Text(disk.model)
                    .font(.system(.title, design: .rounded).weight(.bold))
                badge(disk.statusText, color: disk.statusColor)
                badge(disk.internalDisk ? "内置" : "外置", color: .secondary)
                if !disk.busProtocol.isEmpty { badge(disk.busProtocol, color: .secondary) }
                if let ss = disk.solidState { badge(ss ? "SSD" : "HDD", color: .secondary) }
                if !disk.smartStatus.isEmpty { badge("SMART: \(disk.smartStatus)", color: .secondary) }
                Spacer()
            }
            HStack(spacing: 20) {
                labeled("序列号", disk.serial.isEmpty ? "—" : disk.serial)
                labeled("固件", disk.firmware.isEmpty ? "—" : disk.firmware)
                labeled("容量", "\(fmtBytes(Double(disk.sizeBytes))) (\(groupNum(disk.sizeBytes)) 字节)")
                labeled("块大小", disk.deviceBlockSize > 0 ? "\(disk.deviceBlockSize) B" : "—")
                labeled("设备", disk.deviceNode)
                labeled("更新时间", store.lastUpdated.map {
                    DateFormatter.localizedString(from: $0, dateStyle: .short, timeStyle: .medium)
                } ?? "尚未扫描")
            }
            .font(.callout)
        }
    }

    private func labeled(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).monospacedDigit()
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.15)))
            .foregroundStyle(color == .secondary ? Color.secondary : color)
    }

    private func unavailableBanner(_ reason: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("SMART 数据不可用").font(.headline)
                Text(reason)
                Text("磁盘仍可正常读写，但寿命/健康数据需要桥接芯片支持 ATA/NVMe 直通指令。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.1)))
    }

    // 左栏：设备信息 + 系统级 SMART 原始值 + 电源状态
    private var leftColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCard(title: "设备信息 (smartctl)", icon: "info.circle") {
                KVTable(rows: disk.infoKV.map { (infoLabels[$0.0] ?? $0.0, $0.1) },
                        showOriginal: disk.infoKV.map { $0.0 })
            }
            if !disk.smartRaw.isEmpty {
                SectionCard(title: "系统级 SMART 原始值 (IOKit)", icon: "cpu") {
                    KVTable(rows: disk.smartRaw)
                }
            }
            if !disk.powerStates.isEmpty {
                SectionCard(title: "电源状态表", icon: "bolt") {
                    Text(disk.powerStates.joined(separator: "\n"))
                        .font(.system(.caption, design: .monospaced))
                        .monospacedDigit()
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // 右栏：健康信息 + SMART 属性 + 设备统计 + 其他
    private var rightColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionCard(title: "健康信息 (S.M.A.R.T.)", icon: "heart.text.square") {
                KVTable(rows: disk.healthKV.map { (healthLabels[$0.0] ?? $0.0, $0.1) },
                        showOriginal: disk.healthKV.map { $0.0 })
            }
            if !disk.attributes.isEmpty {
                SectionCard(title: "S.M.A.R.T. 属性明细 (ATA/SATA)", icon: "list.bullet.rectangle") {
                    AttributeTable(attrs: disk.attributes)
                }
            }
            if !disk.deviceStats.isEmpty {
                SectionCard(title: "设备统计 (Device Statistics)", icon: "chart.bar") {
                    KVTable(rows: disk.deviceStats)
                }
            }
            if !disk.phyCounters.isEmpty {
                SectionCard(title: "SATA PHY 事件计数器", icon: "waveform.path.ecg") {
                    Text(disk.phyCounters.joined(separator: "\n"))
                        .font(.system(.caption2, design: .monospaced))
                        .monospacedDigit()
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            ForEach(0..<disk.otherSections.count, id: \.self) { i in
                SectionCard(title: disk.otherSections[i].0.capitalized, icon: "doc.text") {
                    Text(disk.otherSections[i].1.joined(separator: "\n"))
                        .font(.system(.caption2, design: .monospaced))
                        .monospacedDigit()
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var rawSection: some View {
        DisclosureGroup(isExpanded: Binding(
            get: { rawExpanded || store.captureExpands },
            set: { rawExpanded = $0 }
        )) {
            ScrollView {
                Text(disk.rawReport.isEmpty ? "(无数据)" : disk.rawReport)
                    .font(.system(.caption, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: store.captureExpands ? nil : 300)
        } label: {
            Text("原始 smartctl 完整报告")
        }
    }
}

// MARK: - 通用组件

struct SectionCard<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
            content
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.05)))
    }
}

struct KVTable: View {
    let rows: [(String, String)]
    var showOriginal: [String]? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(rows[i].0)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let orig = showOriginal, i < orig.count, orig[i] != rows[i].0 {
                            Text(orig[i])
                                .font(.system(size: 8))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(width: 170, alignment: .leading)
                    Text(rows[i].1)
                        .font(.system(.caption, design: .monospaced))
                        .monospacedDigit()
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 1)
                if i < rows.count - 1 {
                    Divider().opacity(0.3)
                }
            }
        }
    }
}

struct AttributeTable: View {
    let attrs: [SmartAttribute]
    @EnvironmentObject var store: DiskStore

    var body: some View {
        ScrollView([.vertical, .horizontal]) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    headCell("ID", 36)
                    headCell("属性名", 175)
                    headCell("当前", 52)
                    headCell("最差", 48)
                    headCell("阈值", 48)
                    headCell("状态", 76)
                    headCell("原始值", 190)
                }
                .padding(.vertical, 4)
                .background(Color.primary.opacity(0.05))
                Divider()
                ForEach(attrs) { a in
                    HStack(spacing: 0) {
                        cell("\(a.id)", 36)
                        cell(a.name, 175)
                        cell(a.value, 52)
                        cell(a.worst, 48)
                        cell(a.thresh, 48)
                        cell(a.whenFailed == "-" ? "正常" : a.whenFailed, 76)
                            .foregroundStyle(a.isWarning ? Color.red : Color.primary)
                        cell(a.raw, 190)
                    }
                    .padding(.vertical, 2)
                    .background(a.isWarning ? Color.red.opacity(0.08) : Color.clear)
                }
            }
        }
        .frame(maxHeight: store.captureExpands ? nil : 340)
    }

    private func headCell(_ t: String, _ w: CGFloat) -> some View {
        Text(t).font(.caption2.weight(.bold)).frame(width: w, alignment: .leading).padding(.horizontal, 4)
    }

    private func cell(_ t: String, _ w: CGFloat) -> some View {
        Text(t)
            .font(.system(.caption2, design: .monospaced))
            .monospacedDigit()
            .lineLimit(1)
            .frame(width: w, alignment: .leading)
            .padding(.horizontal, 4)
    }
}

struct RingGauge: View {
    let progress: Double
    let title: String
    let value: String
    let caption: String
    let color: Color
    var size: CGFloat = 108

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 11)
                Circle()
                    .trim(from: 0, to: max(0.001, min(1, progress)))
                    .stroke(color, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.6), value: progress)
                VStack(spacing: 1) {
                    Text(value)
                        .font(.system(size: size * 0.2, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(caption)
                        .font(.system(size: size * 0.085))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(8)
            }
            .frame(width: size, height: size)
            Text(title)
                .font(.caption.weight(.semibold))
        }
    }
}

// MARK: - 测速区（手动触发）

struct SpeedSection: View {
    let disk: DiskHealth
    @EnvironmentObject var store: DiskStore

    private var quick: SpeedReport? { store.quickReports[disk.id] }
    private var deep: DeepReport? { store.deepReports[disk.id] }
    private var stage: String? { store.testStages[disk.id] }
    private var running: Bool { stage != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Label("性能测速", systemImage: "gauge.high")
                    .font(.headline)
                if let s = stage {
                    ProgressView().controlSize(.small)
                    Text(s).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    store.quickTest(disk: disk)
                } label: {
                    Label("快速测速", systemImage: "play.fill")
                }
                .disabled(running || findWritableTestDir(for: disk) == nil)
                Button {
                    confirmDeepTest()
                } label: {
                    Label("全维度深度测试…", systemImage: "flame.fill")
                }
                .disabled(running || findWritableTestDir(for: disk) == nil)
                .help("多块大小顺序/随机/混合/多线程/持续写入全量测试，读写约 5GB，耗时较长")
            }

            if quick == nil && deep == nil {
                Text("⚠ 测速不会自动执行。快速测速约 2 秒（读写 300MB）；深度测试读写约 5GB、耗时数十秒，需二次确认后手动开始。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let q = quick {
                VStack(alignment: .leading, spacing: 6) {
                    Label("快速测速结果", systemImage: "bolt.fill").font(.caption.weight(.semibold))
                    HStack(spacing: 8) {
                        chip("顺序写", String(format: "%.0f MB/s", q.seqWriteMBs), .purple)
                        chip("顺序读", String(format: "%.0f MB/s", q.seqReadMBs), .blue)
                        chip("4K 随机写", String(format: "%.0f IOPS", q.randWriteIOPS), .orange)
                        chip("4K 随机读", String(format: "%.0f IOPS", q.randReadIOPS), .teal)
                        chip("小文件写", String(format: "%.0f /秒", q.smallFileWriteFps), .green)
                        chip("小文件读", String(format: "%.0f /秒", q.smallFileReadFps), .indigo)
                    }
                    Text("文件 \(q.filePath) · \(q.sizeMB)MB + 200×32KB · 耗时 \(String(format: "%.1f", q.durationSec))s · F_NOCACHE 直测")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }

            if let d = deep {
                VStack(alignment: .leading, spacing: 6) {
                    Label("全维度深度测试结果", systemImage: "flame.fill").font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                    ScrollView(.horizontal) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 0) {
                                deepHead("测试项", 120)
                                deepHead("写入", 90)
                                deepHead("读取", 90)
                                deepHead("备注", 130)
                            }
                            .background(Color.primary.opacity(0.05))
                            ForEach(0..<d.seq.count, id: \.self) { i in
                                deepRow("顺序 \(d.seq[i].blockSize)",
                                        String(format: "%.0f MB/s", d.seq[i].writeMBs),
                                        String(format: "%.0f MB/s", d.seq[i].readMBs),
                                        "256MB × 2 轮均值")
                            }
                            ForEach(0..<d.rand.count, id: \.self) { i in
                                deepRow("随机 \(d.rand[i].blockSize)",
                                        String(format: "%.0f IOPS", d.rand[i].writeIOPS),
                                        String(format: "%.0f IOPS", d.rand[i].readIOPS),
                                        String(format: "%.0f / %.0f MB/s", d.rand[i].writeMBs, d.rand[i].readMBs))
                            }
                            deepRow("混合 70/30 4K", "—", String(format: "%.0f IOPS", d.mixedIOPS), "10000 次混合操作")
                            deepRow("多线程 4K (×4)", String(format: "%.0f IOPS", d.mtRandWriteIOPS),
                                    String(format: "%.0f IOPS", d.mtRandReadIOPS), "4 线程 × 2500 次")
                            deepRow("持续写入 2GB", String(format: "%.0f MB/s", d.sustainAvgMBs),
                                    String(format: "末段 %.0f MB/s", d.sustainLastMBs), "缓存掉速观察")
                            deepRow("小文件 500×64KB", String(format: "%.0f /秒", d.smallWriteFps),
                                    String(format: "%.0f /秒", d.smallReadFps), "创建/读取")
                        }
                    }
                    HStack(spacing: 16) {
                        Text("总写入 \(String(format: "%.1f", d.totalWrittenGB)) GB")
                        Text("总耗时 \(String(format: "%.0f", d.durationSec)) 秒")
                        if let tb = d.tempBefore, let ta = d.tempAfter {
                            Text("温度 \(tb)°C → \(ta)°C \(ta > tb ? "↑" : "→")")
                                .foregroundStyle(ta >= 60 ? Color.orange : Color.secondary)
                        }
                        Text("文件 \(d.filePath)")
                            .lineLimit(1)
                    }
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
                }
            }

            if let e = store.testErrors[disk.id] {
                Text(e).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.06)))
    }

    private func confirmDeepTest() {
        let alert = NSAlert()
        alert.messageText = "开始全维度深度测试？"
        alert.informativeText = """
        将对 \(disk.model) 进行深度基准测试：
        • 顺序读写 6 种块大小（4K~4MB）× 2 轮
        • 随机读写 3 种块大小（5000 次/项）
        • 混合读写 70/30、4 线程随机 IOPS
        • 持续写入 2GB（缓存掉速观察）
        • 小文件 500 × 64KB

        预计读写约 5GB，耗时数十秒~几分钟（视磁盘速度）。
        期间磁盘 I/O 负载较高，请确认后开始。
        """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "开始深度测试")
        alert.addButton(withTitle: "取消")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            store.deepTest(disk: disk)
        }
    }

    private func chip(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.system(size: 9)).foregroundStyle(tint)
            Text(value)
                .font(.system(.callout, design: .rounded).weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(tint.opacity(0.08)))
    }

    private func deepHead(_ t: String, _ w: CGFloat) -> some View {
        Text(t).font(.system(size: 9).weight(.bold)).frame(width: w, alignment: .leading).padding(.horizontal, 4)
    }

    private func deepRow(_ item: String, _ write: String, _ read: String, _ note: String) -> some View {
        HStack(spacing: 0) {
            Text(item).font(.system(size: 9)).frame(width: 120, alignment: .leading).padding(.horizontal, 4)
            Text(write).font(.system(size: 9, design: .monospaced)).monospacedDigit().frame(width: 90, alignment: .leading).padding(.horizontal, 4)
            Text(read).font(.system(size: 9, design: .monospaced)).monospacedDigit().frame(width: 90, alignment: .leading).padding(.horizontal, 4)
            Text(note).font(.system(size: 8)).foregroundStyle(.secondary).frame(width: 130, alignment: .leading).padding(.horizontal, 4)
        }
    }
}

// MARK: - 全量截图（一键截取详情页所有信息，不受窗口可见区域限制）

@MainActor
func showAlert(_ title: String, _ message: String) {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = message
    NSApp.activate(ignoringOtherApps: true)
    a.runModal()
}

/// 截图时临时替换的窗口类：解除 macOS 对窗口高度的屏幕约束（截完立即还原原类）
final class FullCaptureWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// 一键全量截图：把窗口临时加高到内容全高后整窗渲染，再还原窗口。
/// 整窗渲染与正常显示完全一致，避免直接渲染滚动文档时的样式丢失问题。
@MainActor
func captureFullPageImage(completion: @escaping (NSImage?) -> Void) {
    guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.isVisible }),
          let root = window.contentView else {
        completion(nil)
        return
    }

    // 收集窗口内所有滚动视图，选文档高度最大的 = 详情页整体内容
    var scrolls: [NSScrollView] = []
    func walk(_ v: NSView) {
        if let sv = v as? NSScrollView { scrolls.append(sv) }
        for sub in v.subviews { walk(sub) }
    }
    walk(root)

    guard let target = scrolls.max(by: { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) }),
          let doc = target.documentView,
          doc.frame.height > 20 else {
        completion(nil)
        return
    }

    // 兜底：临时展开内嵌小滚动区（属性明细表、原始报告等），确保信息完整入图
    var restore: [(NSScrollView, CGFloat)] = []
    for sv in scrolls where sv !== target {
        if let inner = sv.documentView, inner.frame.height > sv.frame.height + 1 {
            restore.append((sv, sv.frame.height))
            var f = sv.frame
            f.size.height = inner.frame.height
            sv.frame = f
        }
    }

    // 窗口临时加高到内容全高（顶边保持不动），全部内容进入可视渲染区
    let oldFrame = window.frame
    let extra = max(0, doc.frame.height - target.contentSize.height) + 32
    var newFrame = oldFrame
    newFrame.size.height += extra
    newFrame.origin.y = oldFrame.maxY - newFrame.size.height
    FileHandle.standardError.write(Data("[Pro] capture: doc=\(doc.frame.height) viewport=\(target.contentSize.height) extra=\(extra) win=\(oldFrame.height)->\(newFrame.height)\n".utf8))

    // 临时解除窗口高度限制（macOS 会把窗口约束在屏幕高度内）
    let oldClass: AnyClass = object_getClass(window)!
    object_setClass(window, FullCaptureWindow.self)
    window.setFrame(newFrame, display: true, animate: false)
    root.layoutSubtreeIfNeeded()

    // 同步捕获：SwiftUI 窗口会异步收缩回内容尺寸，必须在本周期内完成渲染
    var image: NSImage? = nil
    let rect = root.bounds
    if let rep = root.bitmapImageRepForCachingDisplay(in: rect) {
        root.cacheDisplay(in: rect, to: rep)
        let img = NSImage(size: rect.size)
        img.addRepresentation(rep)
        image = img
    }
    // 还原窗口、窗口类与内嵌滚动区
    window.setFrame(oldFrame, display: true, animate: false)
    object_setClass(window, oldClass)
    for (sv, h) in restore {
        var f = sv.frame
        f.size.height = h
        sv.frame = f
    }
    completion(image)
}

/// 保存截图：默认保存到 ~/Desktop；桌面不存在或不可写时，弹出保存面板手动选择位置。
@MainActor
func saveFullScreenshot(_ image: NSImage, disk: DiskHealth) {
    let fmt = DateFormatter()
    fmt.dateFormat = "yyyyMMdd_HHmmss"
    let safeModel = disk.model
        .replacingOccurrences(of: "/", with: "-")
        .replacingOccurrences(of: ":", with: "-")
        .replacingOccurrences(of: " ", with: "_")
    let filename = "磁盘信息_\(safeModel)_\(fmt.string(from: .now)).png"

    let fm = FileManager.default
    var destURL: URL? = nil
    let desktop = fm.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
    var isDir: ObjCBool = false
    if fm.fileExists(atPath: desktop.path, isDirectory: &isDir),
       isDir.boolValue,
       fm.isWritableFile(atPath: desktop.path) {
        destURL = desktop.appendingPathComponent(filename)
    } else {
        // 默认位置不可用 → 手动选择保存位置
        let panel = NSSavePanel()
        panel.title = "保存磁盘信息截图"
        panel.message = "默认保存位置（桌面）不可用，请选择保存位置"
        panel.nameFieldStringValue = filename
        panel.canCreateDirectories = true
        panel.allowedContentTypes = [.png]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        destURL = url
    }

    guard let url = destURL,
          let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        showAlert("截图失败", "图片编码失败。")
        return
    }
    do {
        try png.write(to: url)
        let a = NSAlert()
        a.messageText = "截图已保存"
        a.informativeText = "已完整截取当前磁盘的全部信息（\(Int(image.size.height)) pt 全高）。\n\n保存位置：\(url.path)"
        a.addButton(withTitle: "好")
        a.addButton(withTitle: "在 Finder 中显示")
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertSecondButtonReturn {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    } catch {
        showAlert("截图保存失败", error.localizedDescription)
    }
}

// MARK: - 桌面浮窗（外置盘温度与关键功耗指标）

/// IOKit 读取整盘累计 I/O 字节数（两轮差分得到实时速率，无进程开销）
func blockIOStats(bsdName: String) -> (read: Int64, write: Int64)? {
    var iter = io_iterator_t()
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOMedia"), &iter) == KERN_SUCCESS else { return nil }
    defer { IOObjectRelease(iter) }
    var media = IOIteratorNext(iter)
    while media != 0 {
        defer { IOObjectRelease(media); media = IOIteratorNext(iter) }
        guard let bsd = IORegistryEntryCreateCFProperty(media, "BSD Name" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String,
              bsd == bsdName else { continue }
        // 向上遍历父服务找到 IOBlockStorageDriver，读其 Statistics
        var parent = io_object_t()
        var ok = IORegistryEntryGetParentEntry(media, kIOServicePlane, &parent)
        while ok == KERN_SUCCESS {
            let cls = IOObjectCopyClass(parent).takeRetainedValue() as String
            if cls == "IOBlockStorageDriver" {
                defer { IOObjectRelease(parent) }
                guard let stats = IORegistryEntryCreateCFProperty(parent, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] else { return nil }
                let r = (stats["Bytes (Read)"] as? NSNumber)?.int64Value ?? 0
                let w = (stats["Bytes (Write)"] as? NSNumber)?.int64Value ?? 0
                return (r, w)
            }
            var next = io_object_t()
            ok = IORegistryEntryGetParentEntry(parent, kIOServicePlane, &next)
            IOObjectRelease(parent)
            parent = next
        }
        return nil
    }
    return nil
}

/// 快速轮询 smartctl -A 提取温度（后台线程调用）
func quickTempPoll(engine: String, deviceNode: String) -> Int? {
    guard !engine.isEmpty else { return nil }
    let out = runProgram(engine, ["-A", deviceNode])
    for rawLine in out.split(separator: "\n") {
        let line = String(rawLine)
        if line.hasPrefix("Temperature:") {
            return Int(line.split(separator: ":").last?.trimmingCharacters(in: .whitespaces).prefix(while: { $0.isNumber }) ?? "")
        } else if line.hasPrefix("194 Temperature") {
            // ATA 风格属性行：ID 名称 当前 最差 阈值 状态 原始值
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            if parts.count >= 10, let raw = Int(parts[9].prefix(while: { $0.isNumber })) { return raw }
        }
    }
    return nil
}

/// 浮窗监控模型：2 秒轮询实时 I/O，6 秒轮询温度
@MainActor
final class FloatingMonitor: ObservableObject {
    @Published var hasDisk = false
    @Published var diskName = ""
    @Published var isExternal = true
    @Published var tempC: Int? = nil
    @Published var readMBs: Double = 0
    @Published var writeMBs: Double = 0

    private var timer: Timer?
    private var tick = 0
    private var lastRead: Int64? = nil
    private var lastWrite: Int64? = nil
    private var lastTime: Date? = nil
    private var engine = ""
    private var deviceNode = ""
    private var bsdName = ""

    func start(disk: DiskHealth?, engine: String) {
        self.engine = engine
        guard let d = disk else {
            hasDisk = false
            diskName = "磁盘未连接"
            stop()
            return
        }
        hasDisk = true
        diskName = d.model
        isExternal = !d.internalDisk
        deviceNode = d.deviceNode
        bsdName = d.id
        lastRead = nil; lastWrite = nil; lastTime = nil
        stop()
        tick = 0
        let t = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.onTick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        onTick()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func onTick() {
        guard hasDisk else { return }
        tick += 1
        // 实时 I/O 速率（IOKit 累计字节差分，EMA 平滑）
        if let s = blockIOStats(bsdName: bsdName) {
            let now = Date()
            if let lr = lastRead, let lw = lastWrite, let lt = lastTime {
                let dt = now.timeIntervalSince(lt)
                if dt > 0.2 {
                    let r = Double(s.read - lr) / 1e6 / dt
                    let w = Double(s.write - lw) / 1e6 / dt
                    readMBs = readMBs * 0.5 + max(0, r) * 0.5
                    writeMBs = writeMBs * 0.5 + max(0, w) * 0.5
                }
            }
            lastRead = s.read; lastWrite = s.write; lastTime = now
        }
        // 温度轮询（后台线程避免阻塞 UI）
        if tick % 3 == 1 {
            let engine = self.engine, dev = self.deviceNode
            Task.detached(priority: .utility) {
                let t = quickTempPoll(engine: engine, deviceNode: dev)
                await MainActor.run {
                    if let t = t { self.tempC = t }
                }
            }
        }
    }
}

/// 浮窗面板：置于桌面层（不遮挡其他窗口），清屏/点桌面可见，可拖拽、不抢焦点
final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class FloatingPanelController {
    static let shared = FloatingPanelController()
    private var panel: NSPanel?
    private let monitor = FloatingMonitor()

    var isVisible: Bool { panel?.isVisible ?? false }

    func show(disk: DiskHealth?, engine: String) {
        if panel == nil {
            let p = FloatingPanel(
                contentRect: NSRect(x: 0, y: 0, width: 230, height: 52),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered, defer: false)
            p.titleVisibility = .hidden
            p.titlebarAppearsTransparent = true
            p.isMovableByWindowBackground = true
            // 桌面层：位于所有普通窗口之下，清屏/点桌面时可见（非置顶）
            p.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.isReleasedWhenClosed = false
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hidesOnDeactivate = false
            p.contentView = NSHostingView(rootView: FloatingStatsView(monitor: monitor))
            panel = p
        }
        // 停靠屏幕左下角：高度恰好卡进 Dock 条带（Dock 左侧留白），宽度收小不占 Dock 空间
        if let screen = NSScreen.screens.first(where: { $0.frame.origin == .zero }) ?? NSScreen.main {
            let sf = screen.frame
            let vf = screen.visibleFrame
            let dockStrip = max(0, vf.minY - sf.minY)   // 底部 Dock 条带高度
            panel?.setFrame(NSRect(x: sf.minX + 5, y: sf.minY + 2, width: 240, height: max(20, dockStrip - 4)), display: true)
            // SwiftUI 会按内容回弹尺寸，落位后二次校正：高度钳进 Dock 条带、垂直居中、贴左边
            DispatchQueue.main.async {
                guard let win = self.panel else { return }
                var f = win.frame
                f.size.height = min(f.height, max(18, dockStrip - 2))
                f.origin.x = sf.minX + 5
                f.origin.y = sf.minY + max(2, (dockStrip - f.height) / 2)
                win.setFrame(f, display: true)
            }
        }
        monitor.start(disk: disk, engine: engine)
        panel?.orderFrontRegardless()
    }

    func hide() {
        monitor.stop()
        panel?.orderOut(nil)
    }
}

struct FloatingStatsView: View {
    @ObservedObject var monitor: FloatingMonitor

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(monitor.hasDisk ? Color.green : Color.gray)
                .frame(width: 5, height: 5)
            Text(monitor.diskName)
                .font(.system(size: 7.5, weight: .semibold))
                .lineLimit(1)
            if monitor.hasDisk {
                Text(monitor.tempC.map { "\($0)°" } ?? "—°")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tempColor)
                HStack(spacing: 2) {
                    Label(String(format: "%.1f", monitor.readMBs), systemImage: "arrow.down")
                    Label(String(format: "%.1f", monitor.writeMBs), systemImage: "arrow.up")
                }
                .font(.system(size: 7, design: .monospaced))
                .foregroundStyle(.secondary)
                .help(String(format: "读 %.2f MB/s  写 %.2f MB/s", monitor.readMBs, monitor.writeMBs))
            } else {
                Text("连接外置硬盘后自动显示")
                    .font(.system(size: 7))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 8))
                .foregroundStyle(.tertiary)
                .onTapGesture {
                    FloatingPanelController.shared.hide()
                }
                .help("隐藏浮窗")
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .frame(width: 240)
        .frame(maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 7).fill(Color(nsColor: .windowBackgroundColor).opacity(0.97)))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.primary.opacity(0.08)))
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }

    private var tempColor: Color {
        guard let t = monitor.tempC else { return .primary }
        if t >= 60 { return .red }
        if t >= 45 { return .orange }
        return .green
    }
}

// MARK: - 入口

if CommandLine.arguments.contains("--dump") {
    let engine = locateSmartctl()
    print("[engine] \(engine.isEmpty ? "NOT FOUND" : engine)")
    let disks = scanDisks(smartctl: engine)
    print("[disks] \(disks.count) physical disk(s)")
    for d in disks {
        print("---- \(d.id) ----")
        print("model: \(d.model)")
        print("serial: \(d.serial.isEmpty ? "-" : d.serial)")
        print("firmware: \(d.firmware.isEmpty ? "-" : d.firmware)")
        print("size: \(fmtBytes(Double(d.sizeBytes))) (\(groupNum(d.sizeBytes)) bytes)")
        print("block size: \(d.deviceBlockSize) | solid state: \(d.solidState.map { "\($0)" } ?? "?") | SMART: \(d.smartStatus)")
        print("bus: \(d.busProtocol) | \(d.internalDisk ? "internal" : "external") | mounts: \(d.mountPoints.joined(separator: ","))")
        print("detail: infoKV=\(d.infoKV.count) healthKV=\(d.healthKV.count) attrs=\(d.attributes.count) powerStates=\(d.powerStates.count) devStats=\(d.deviceStats.count) phy=\(d.phyCounters.count) other=\(d.otherSections.count) smartRaw=\(d.smartRaw.count)")
        if let r = d.smartUnavailableReason {
            print("smart: UNAVAILABLE - \(r)")
        } else {
            print("health: \(d.healthText) | temp: \(d.tempC.map { "\($0)C" } ?? "-") | life: \(d.lifeRemainingPct.map { "\($0)%" } ?? "-") | spare: \(d.sparePct.map { "\($0)%" } ?? "-")")
            print("read: \(d.readText) | write: \(d.writeText)")
            print("power-on hours: \(d.powerOnHours.map { "\($0)" } ?? "-") | cycles: \(d.powerCycles.map { "\($0)" } ?? "-") | unsafe: \(d.unsafeShutdowns.map { "\($0)" } ?? "-") | media err: \(d.mediaErrors.map { "\($0)" } ?? "-")")
            for (k, v) in d.healthKV { print("  [health] \(k): \(v)") }
        }
    }
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--speedtest") {
    let path = (i + 1 < CommandLine.arguments.count) ? CommandLine.arguments[i + 1] : "/System/Volumes/Data"
    guard let dir = writableTestDir(forMount: path) else {
        print("[error] no writable test dir under \(path)")
        exit(1)
    }
    print("[speedtest] target: \(dir.path)")
    do {
        let r = try runFullSpeedTest(at: dir) { s in print("[stage] \(s)") }
        print("---- 快速测速结果 ----")
        print("file: \(r.filePath) (\(r.sizeMB) MB)")
        print(String(format: "seq write: %.1f MB/s", r.seqWriteMBs))
        print(String(format: "seq read:  %.1f MB/s", r.seqReadMBs))
        print(String(format: "4K rand write: %.0f IOPS (%.2f MB/s)", r.randWriteIOPS, r.randWriteIOPS / 256.0))
        print(String(format: "4K rand read:  %.0f IOPS (%.2f MB/s)", r.randReadIOPS, r.randReadIOPS / 256.0))
        print(String(format: "small file write: %.0f files/s", r.smallFileWriteFps))
        print(String(format: "small file read:  %.0f files/s", r.smallFileReadFps))
        print(String(format: "total time: %.1fs", r.durationSec))
    } catch {
        print("[error] \(error.localizedDescription)")
    }
    exit(0)
}

if let i = CommandLine.arguments.firstIndex(of: "--deeptest") {
    let path = (i + 1 < CommandLine.arguments.count) ? CommandLine.arguments[i + 1] : "/System/Volumes/Data"
    guard let dir = writableTestDir(forMount: path) else {
        print("[error] no writable test dir under \(path)")
        exit(1)
    }
    print("[deeptest] target: \(dir.path)")
    do {
        let r = try runDeepTest(at: dir, engine: locateSmartctl(), diskId: "disk0") { s in print("[stage] \(s)") }
        print("---- 全维度深度测试结果 ----")
        for s in r.seq {
            print(String(format: "seq \(s.blockSize) write: %8.1f MB/s  read: %8.1f MB/s", s.writeMBs, s.readMBs))
        }
        for s in r.rand {
            print(String(format: "rand \(s.blockSize) write: %8.0f IOPS  read: %8.0f IOPS", s.writeIOPS, s.readIOPS))
        }
        print(String(format: "mixed 70/30 4K: %.0f IOPS", r.mixedIOPS))
        print(String(format: "mt 4K write: %.0f IOPS  read: %.0f IOPS", r.mtRandWriteIOPS, r.mtRandReadIOPS))
        print(String(format: "sustain 2GB write: %.0f MB/s (last window %.0f MB/s)", r.sustainAvgMBs, r.sustainLastMBs))
        print(String(format: "small file write: %.0f files/s  read: %.0f files/s", r.smallWriteFps, r.smallReadFps))
        let tb = r.tempBefore.map { "\($0)C" } ?? "?"
        let ta = r.tempAfter.map { "\($0)C" } ?? "?"
        print(String(format: "written: %.1f GB  time: %.0fs  temp: %@ -> %@", r.totalWrittenGB, r.durationSec, tb, ta))
    } catch {
        print("[error] \(error.localizedDescription)")
    }
    exit(0)
}

if CommandLine.arguments.contains("--floatdump") {
    // 浮窗数据源自检：输出第一块外置盘的实时指标
    let engine = locateSmartctl()
    let disks = scanDisks(smartctl: engine)
    guard let d = disks.first(where: { !$0.internalDisk }) ?? disks.first else {
        print("[floatdump] no disk")
        exit(1)
    }
    let t1 = quickTempPoll(engine: engine, deviceNode: d.deviceNode)
    let s1 = blockIOStats(bsdName: d.id)
    sleep(2)
    let s2 = blockIOStats(bsdName: d.id)
    print("[floatdump] disk: \(d.model) (\(d.id), \(d.internalDisk ? "internal" : "external"))")
    print("[floatdump] temp: \(t1.map { "\($0)C" } ?? "-")")
    if let a = s1, let b = s2 {
        let dt: Double = 2.0
        print(String(format: "[floatdump] io rates (2s sample): read %.2f MB/s  write %.2f MB/s", Double(b.read - a.read) / 1e6 / dt, Double(b.write - a.write) / 1e6 / dt))
    } else {
        print("[floatdump] blockIOStats: unavailable for \(d.id)")
    }
    exit(0)
}

DiskHealthApp.main()
