import Foundation

@objc(FITMapResourceProtocol)
protocol MapResourceProtocol {
    func fetch(_ address: String, requestID: String, reply: @escaping (Data?, Int, Int) -> Void)
    func cancel(_ requestID: String)
}
