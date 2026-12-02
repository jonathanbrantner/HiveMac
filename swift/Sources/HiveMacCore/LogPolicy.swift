import Foundation

/// Whether HiveMac records log lines at all (the Settings switch "Keep a log").
/// The older setting only had a log file mode that could be "off"; it still counts when the new switch was never touched.
public enum LogPolicy {
    public static let enabledKey = "app.log_enabled"
    public static let modeKey = "app.log_mode"

    public static func isEnabled(_ store: ConfigStore) -> Bool {
        if store.get(enabledKey) != nil { return store.bool(enabledKey, true) }
        return store.string(modeKey, "capped") != "off"
    }

    /// How the log file is trimmed when logging is on: "capped" (newest 2 MB) or "all". The legacy value "off" means capped.
    public static func fileMode(_ store: ConfigStore) -> String {
        let m = store.string(modeKey, "capped")
        return m == "all" ? "all" : "capped"
    }
}
