import Foundation

/// Nome do arquivo guardado quando um item de inicialização do sistema é desligado.
/// Guarda a pasta de origem no nome: "LaunchDaemons__com.empresa.app.plist".
public enum DisabledLaunchItemName {
    static let separator = "__"
    static let folders = ["LaunchAgents", "LaunchDaemons"]

    public static func storedName(forOriginalPath path: String) -> String {
        let url = URL(fileURLWithPath: path)
        let folder = url.deletingLastPathComponent().lastPathComponent
        return folder + separator + url.lastPathComponent
    }

    public static func originalPath(forStoredName name: String) -> String? {
        guard let range = name.range(of: separator) else { return nil }
        let folder = String(name[..<range.lowerBound])
        let file = String(name[range.upperBound...])
        guard folders.contains(folder), !file.isEmpty, !file.contains("/") else { return nil }
        return "/Library/\(folder)/\(file)"
    }
}
