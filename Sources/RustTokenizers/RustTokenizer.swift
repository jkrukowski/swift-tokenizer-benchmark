import CRustTokenizers
import Foundation

public final class RustTokenizer {
    public enum Failure: Error {
        case load(URL)
        case encode
        case decode
        case invalidTokenID(Int)
    }

    private let handle: OpaquePointer

    public init(tokenizerJSON: URL) throws {
        guard let handle = tokenizerJSON.path.withCString({ tokenizer_rc_open($0) }) else {
            throw Failure.load(tokenizerJSON)
        }
        self.handle = handle
    }

    deinit {
        tokenizer_rc_close(handle)
    }

    public func encode(text: String, addSpecialTokens: Bool = true) throws -> [Int] {
        var text = text
        var result = tokenizer_rc_ids()
        let success = text.withUTF8 {
            tokenizer_rc_encode(handle, $0.baseAddress, $0.count, addSpecialTokens, &result)
        }
        guard success else { throw Failure.encode }
        defer { tokenizer_rc_free_ids(result) }
        return UnsafeBufferPointer(start: result.data, count: result.count).map(Int.init)
    }

    public func decode(tokens: [Int], skipSpecialTokens: Bool = false) throws -> String {
        let ids = try tokens.map { token -> UInt32 in
            guard let id = UInt32(exactly: token) else { throw Failure.invalidTokenID(token) }
            return id
        }
        var result = tokenizer_rc_text()
        let success = ids.withUnsafeBufferPointer {
            tokenizer_rc_decode(handle, $0.baseAddress, $0.count, skipSpecialTokens, &result)
        }
        guard success else { throw Failure.decode }
        defer { tokenizer_rc_free_text(result) }
        return String(
            decoding: UnsafeBufferPointer(start: result.data, count: result.count), as: UTF8.self)
    }
}
