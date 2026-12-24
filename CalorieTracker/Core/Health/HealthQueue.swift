import Foundation

/// Runs the HealthKit work one job at a time, in the order it was handed
/// over, off the main actor. The order matters: "log, edit, delete" of the
/// same entry must reach Health as log, edit, delete — a plain `Task` per
/// event could let the delete overtake the save and leave a ghost sample.
final class HealthQueue: Sendable {
    typealias Job = @Sendable () async -> Void

    private let continuation: AsyncStream<Job>.Continuation

    init() {
        let (stream, continuation) = AsyncStream.makeStream(of: Job.self)
        self.continuation = continuation
        Task.detached(priority: .utility) {
            for await job in stream {
                await job()
            }
        }
    }

    func run(_ job: @escaping Job) {
        continuation.yield(job)
    }
}
