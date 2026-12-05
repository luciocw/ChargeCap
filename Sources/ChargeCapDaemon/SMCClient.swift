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

/// Acesso à SMC. Escrever exige root (o serviço roda via launchd como root).
final class SMCClient {
    /// Teto de carga nos MacBooks Intel: 1 byte com o percentual.
    static let chargeLimitKey = "BCLM"
    /// Ignorar o carregador (1) ou usar normalmente (0). Nem todo Mac Intel respeita.
    static let forceDischargeKey = "CH0I"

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

    func readChargeLimit() throws -> Int {
        Int(try readByte(Self.chargeLimitKey))
    }

    func writeChargeLimit(_ percent: Int) throws {
        try writeByte(Self.chargeLimitKey, UInt8(min(max(percent, 0), 100)))
    }

    func readForceDischarge() throws -> Bool {
        try readByte(Self.forceDischargeKey) != 0
    }

    func writeForceDischarge(_ isEnabled: Bool) throws {
        try writeByte(Self.forceDischargeKey, isEnabled ? 1 : 0)
    }

    private func readByte(_ key: String) throws -> UInt8 {
        var bytes = [UInt8](repeating: 0, count: 32)
        var size: UInt32 = 0
        let capacity = UInt32(bytes.count)
        let result = bytes.withUnsafeMutableBufferPointer { buffer in
            smc_read_key(connection, key, buffer.baseAddress, capacity, &size)
        }
        guard result == SMC_RESULT_OK, size >= 1 else {
            throw SMCError.failed(operation: "ler", key: key, code: result)
        }
        return bytes[0]
    }

    private func writeByte(_ key: String, _ value: UInt8) throws {
        let bytes: [UInt8] = [value]
        let result = bytes.withUnsafeBufferPointer { buffer in
            smc_write_key(connection, key, buffer.baseAddress, UInt32(buffer.count))
        }
        guard result == SMC_RESULT_OK else {
            throw SMCError.failed(operation: "gravar", key: key, code: result)
        }
    }
}
