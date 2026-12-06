import CSMC

enum SMCError: Error, CustomStringConvertible {
    case failed(operation: String, key: String, code: smc_result_t)

    var description: String {
        switch self {
        case let .failed(operation, key, code):
            return "SMC \(operation) \(key) falhou (código \(code.rawValue))"
        }
    }

    /// A chave não existe neste Mac.
    var isKeyNotFound: Bool {
        switch self {
        case let .failed(_, _, code):
            return code == SMC_RESULT_KEY_NOT_FOUND
        }
    }
}

/// Acesso à SMC. Ler funciona para qualquer usuário; gravar exige root.
final class SMCClient {
    /// Teto de carga nos MacBooks Intel: 1 byte com o percentual.
    static let chargeLimitKey = "BCLM"
    /// Intel: ignorar o carregador (1) ou usar normalmente (0). Nem todo Mac respeita.
    static let forceDischargeKey = "CH0I"
    /// Apple Silicon (firmware recente): bloquear carga, 4 bytes (1 = bloqueada).
    static let inhibitChargeKey = "CHTE"
    /// Apple Silicon (firmware antigo): bloquear carga, 1 byte cada (2 = bloqueada).
    static let inhibitChargeLegacyKeys = ["CH0B", "CH0C"]
    /// Apple Silicon: usar a bateria mesmo na tomada (8 = ligado).
    static let adapterDisableKey = "CHIE"

    private let connection: UInt32

    init() throws {
        var connection: UInt32 = 0
        let result = smc_open(&connection)
        guard result == SMC_RESULT_OK else {
            throw SMCError.failed(operation: "abrir", key: "-", code: result)
        }
        self.connection = connection
    }

    deinit {
        smc_close(connection)
    }

    func hasKey(_ key: String) -> Bool {
        (try? readBytes(key)) != nil
    }

    func readChargeLimit() throws -> Int {
        Int(try readBytes(Self.chargeLimitKey).first ?? 0)
    }

    func writeChargeLimit(_ percent: Int) throws {
        try writeBytes(Self.chargeLimitKey, [UInt8(min(max(percent, 0), 100))])
    }

    func writeForceDischarge(_ isEnabled: Bool) throws {
        try writeBytes(Self.forceDischargeKey, [isEnabled ? 1 : 0])
    }

    /// Apple Silicon: bloqueia ou libera a carga, pela chave que este Mac tiver.
    func writeChargeInhibit(_ isInhibited: Bool) throws {
        if hasKey(Self.inhibitChargeKey) {
            try writeBytes(Self.inhibitChargeKey, isInhibited ? [1, 0, 0, 0] : [0, 0, 0, 0])
            return
        }
        for key in Self.inhibitChargeLegacyKeys {
            try writeBytes(key, [isInhibited ? 2 : 0])
        }
    }

    /// Apple Silicon: usa a bateria com o cabo ligado (só na calibração).
    func writeAdapterDisabled(_ isDisabled: Bool) throws {
        try writeBytes(Self.adapterDisableKey, [isDisabled ? 8 : 0])
    }

    func readBytes(_ key: String) throws -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: 32)
        var size: UInt32 = 0
        let capacity = UInt32(bytes.count)
        let result = bytes.withUnsafeMutableBufferPointer { buffer in
            smc_read_key(connection, key, buffer.baseAddress, capacity, &size)
        }
        guard result == SMC_RESULT_OK, size >= 1 else {
            throw SMCError.failed(operation: "ler", key: key, code: result)
        }
        return Array(bytes.prefix(Int(size)))
    }

    func writeBytes(_ key: String, _ bytes: [UInt8]) throws {
        let result = bytes.withUnsafeBufferPointer { buffer in
            smc_write_key(connection, key, buffer.baseAddress, UInt32(buffer.count))
        }
        guard result == SMC_RESULT_OK else {
            throw SMCError.failed(operation: "gravar", key: key, code: result)
        }
    }
}
