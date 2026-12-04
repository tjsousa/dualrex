import XCTest
@testable import DualRexCore

private final class FixtureURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let missing = request.url!.lastPathComponent == "missing"
        let data = Data((missing ? "not found" : "{\"id\":\"fixture\"}").utf8)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: missing ? 404 : 200,
                                                             httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class DownloadTests: XCTestCase {
    func testDownloadAndHTTPFailureWithoutNetwork() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FixtureURLProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let data = try await LayoutStore.download(URL(string: "https://example.invalid/layout")!, session: session)
        XCTAssertEqual(String(decoding: data, as: UTF8.self), "{\"id\":\"fixture\"}")
        do {
            _ = try await LayoutStore.download(URL(string: "https://example.invalid/missing")!, session: session)
            XCTFail("Expected HTTP failure")
        } catch { XCTAssertTrue(error is LayoutError) }
    }
}
