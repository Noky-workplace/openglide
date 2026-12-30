import Foundation

/// The same question sometimes takes an AI 0.7 seconds and sometimes 4.7. When the first answer hangs, a second session is asked too,
/// and the first one that writes a line leads to the end. Two answers are never mixed.
public enum Hedge {
    /// Seconds without a line before the second one is asked. On the owner's Mac (2026-12-30, 28 spoken orders) most answers had begun by then,
    /// and the hung ones took 3 to 5 seconds.
    public static let after = 1.8
    /// For an answer that was asked for `since` seconds ago, while the owner still talked. Never at once: it may be about to begin.
    public static func rest(since: Double) -> Double { max(0.3, after - since) }

    public static func race(_ first: AsyncThrowingStream<String, Error>, after: Double = after, second: @escaping @MainActor @Sendable () -> AsyncThrowingStream<String, Error>?,
                            refused: @escaping @MainActor @Sendable () -> AsyncThrowingStream<String, Error>? = { nil },
                            won: @escaping @MainActor @Sendable (_ second: Bool) -> Void) -> AsyncThrowingStream<String, Error> {
        enum Said: Sendable { case line(Int, String), over(Int, Error?), late }
        return AsyncThrowingStream { out in
            let work = Task { @MainActor in
                let (said, tell) = AsyncStream<Said>.makeStream()
                func pump(_ n: Int, _ s: AsyncThrowingStream<String, Error>) -> Task<Void, Never> {
                    Task { do { for try await l in s { tell.yield(.line(n, l)) }; tell.yield(.over(n, nil)) } catch { tell.yield(.over(n, error)) } }
                }
                var names = [0]
                var tasks = [pump(0, first)], leader: Int?, open: Set<Int> = [0], last = false
                let timer = Task { try? await Task.sleep(nanoseconds: UInt64(after * 1_000_000_000)); if !Task.isCancelled { tell.yield(.late) } }
                defer { timer.cancel(); tasks.forEach { $0.cancel() } }
                await withTaskCancellationHandler {
                    for await next in said {
                        switch next {
                        case .late:
                            guard leader == nil, open == [0], let s = second() else { continue }
                            open.insert(1); tasks.append(pump(1, s)); names.append(1)
                        case .line(let n, let line):
                            // An empty line is not an answer yet.
                            if leader == nil, !line.trimmingCharacters(in: .whitespaces).isEmpty {
                                leader = n; timer.cancel(); won(n > 0)
                                for (i, t) in tasks.enumerated() where names[i] != n { t.cancel() }
                            }
                            if leader == n { out.yield(line) }
                        case .over(let n, let error):
                            open.remove(n)
                            // Everyone asked so far has failed, such as when the plan is used up: one last other AI may answer.
                            if leader == nil, open.isEmpty, error != nil, !last, let s = refused() { last = true; timer.cancel(); open.insert(2); tasks.append(pump(2, s)); names.append(2); continue }
                            if leader == n || (leader == nil && open.isEmpty) { if let error { out.finish(throwing: error) } else { out.finish() }; return }
                        }
                    }
                    out.finish(throwing: CancellationError())
                } onCancel: { tell.finish() }
            }
            out.onTermination = { _ in work.cancel() }
        }
    }
}
