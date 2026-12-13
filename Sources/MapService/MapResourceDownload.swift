import Foundation

final class MapResourceDownload: NSObject, URLSessionDataDelegate {
    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var bytes = Data()
    private var status = 0
    private var failure = 0
    private let completion: (Data?, Int, Int) -> Void

    init(url: URL, completion: @escaping (Data?, Int, Int) -> Void) {
        self.completion = completion
        super.init()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        self.session = session
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        task = session.dataTask(with: request)
    }

    func start() { task?.resume() }
    func cancel() { task?.cancel() }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        guard let destination = request.url, MapResourcePolicy.allows(destination),
              let original = task.originalRequest?.url,
              MapboxRequest.isSatellite(original) == MapboxRequest.isSatellite(destination) else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status), response.expectedContentLength <= MapResourcePolicy.maximumBytes else {
            failure = NSURLErrorBadServerResponse
            completionHandler(.cancel)
            return
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard bytes.count + data.count <= MapResourcePolicy.maximumBytes else {
            failure = NSURLErrorDataLengthExceedsMaximum
            dataTask.cancel()
            return
        }
        bytes.append(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let code = failure != 0 ? failure : (error as NSError?)?.code ?? 0
        let payload = code == 0 ? bytes : nil
        completion(payload, status, code)
        session.finishTasksAndInvalidate()
        self.session = nil
    }
}
