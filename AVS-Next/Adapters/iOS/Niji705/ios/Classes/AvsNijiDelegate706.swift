// Owned by the serial capture queue. ARC releases the old Metal task before
// constructing its CPU replacement. Never retry a CPU error.
final class AvsNijiDelegate706<T: AnyObject> {
    private let create: (Bool) throws -> T
    private var engine: T?
    private var gpu = false
    private var fallback = false
    var backend: String { engine == nil ? "" : gpu ? "GPU" : fallback ? "CPU fallback" : "CPU" }
    init(create: @escaping (Bool) throws -> T) { self.create = create }
    func start() throws {
        precondition(engine == nil)
        do { engine = try create(true); gpu = true }
        catch { try startCpu() }
    }
    private func startCpu() throws { gpu = false; fallback = true; engine = try create(false) }
    func infer<R>(_ operation: (T) throws -> R) throws -> R {
        precondition(engine != nil)
        do { return try operation(engine!) }
        catch { if !gpu { throw error } }
        engine = nil; gpu = false
        try startCpu()
        return try operation(engine!)
    }
    func close() { engine = nil; gpu = false; fallback = false }
}
