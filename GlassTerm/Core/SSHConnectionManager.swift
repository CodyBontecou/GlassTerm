import Foundation
import NIOCore
import NIOPosix
import NIOSSH

// MARK: - SSH Connection Manager

/// Thread-safe SSH connection manager with auto-reconnect and command queuing
actor SSHConnectionManager {
    // MARK: - Types

    struct ConnectionConfig: Sendable {
        let host: String
        let port: Int
        let username: String
        let authMethod: AuthMethod

        enum AuthMethod: Sendable {
            case password(String)
            case privateKey(Data, passphrase: String?)
        }
    }

    enum ConnectionState: Sendable {
        case disconnected
        case connecting
        case connected
        case reconnecting(attempt: Int)
        case failed(Error)
    }

    struct QueuedCommand: Sendable, Identifiable {
        let id: UUID
        let data: Data
        let timestamp: Date

        init(data: Data) {
            self.id = UUID()
            self.data = data
            self.timestamp = Date()
        }
    }

    // MARK: - Properties

    private var config: ConnectionConfig?
    private(set) var state: ConnectionState = .disconnected
    private var commandQueue: [QueuedCommand] = []
    private var eventLoopGroup: MultiThreadedEventLoopGroup?
    private var channel: Channel?

    private let maxReconnectAttempts = 5
    private let reconnectDelayBase: TimeInterval = 1.0
    private let maxQueueSize = 100

    // Callbacks
    private var onStateChange: (@Sendable (ConnectionState) async -> Void)?
    private var onDataReceived: (@Sendable (Data) async -> Void)?

    // MARK: - Initialization

    init() {}

    deinit {
        try? eventLoopGroup?.syncShutdownGracefully()
    }

    // MARK: - Configuration

    func configure(
        config: ConnectionConfig,
        onStateChange: @escaping @Sendable (ConnectionState) async -> Void,
        onDataReceived: @escaping @Sendable (Data) async -> Void
    ) {
        self.config = config
        self.onStateChange = onStateChange
        self.onDataReceived = onDataReceived
    }

    // MARK: - Connection Lifecycle

    func connect() async throws {
        guard let config = config else {
            throw SSHError.notConfigured
        }

        guard case .disconnected = state else {
            throw SSHError.alreadyConnected
        }

        await updateState(.connecting)

        do {
            try await establishConnection(config: config)
            await updateState(.connected)
            await flushCommandQueue()
        } catch {
            await updateState(.failed(error))
            throw error
        }
    }

    func disconnect() async {
        try? await channel?.close()
        channel = nil
        await updateState(.disconnected)
        commandQueue.removeAll()
    }

    // MARK: - Data Transmission

    func send(_ data: Data) async throws {
        switch state {
        case .connected:
            try await transmit(data)

        case .reconnecting, .connecting:
            // Queue the command for later
            queueCommand(data)

        case .disconnected, .failed:
            throw SSHError.notConnected
        }
    }

    func sendString(_ string: String) async throws {
        guard let data = string.data(using: .utf8) else {
            throw SSHError.invalidData
        }
        try await send(data)
    }

    // MARK: - Private Methods

    private func establishConnection(config: ConnectionConfig) async throws {
        eventLoopGroup = MultiThreadedEventLoopGroup(numberOfThreads: 1)

        guard let group = eventLoopGroup else {
            throw SSHError.internalError
        }

        // Create SSH client bootstrap
        let bootstrap = ClientBootstrap(group: group)
            .channelInitializer { channel in
                channel.pipeline.addHandlers([
                    NIOSSHHandler(
                        role: .client(.init(
                            userAuthDelegate: PasswordAuthDelegate(
                                username: config.username,
                                password: self.extractPassword(from: config.authMethod)
                            ),
                            serverAuthDelegate: AcceptAllHostKeysDelegate()
                        )),
                        allocator: channel.allocator,
                        inboundChildChannelInitializer: nil
                    )
                ])
            }
            .channelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .connectTimeout(.seconds(30))

        channel = try await bootstrap.connect(host: config.host, port: config.port).get()

        // Set up PTY channel for terminal
        try await setupPTYChannel()
    }

    private func setupPTYChannel() async throws {
        guard let sshChannel = channel else { return }

        // TODO: Implement PTY channel setup for NIOSSH 0.12.0
        // The API has changed significantly from earlier versions.
        // For now, this is stubbed out to allow the project to build.
        // You'll need to update this to use the current NIOSSH API:
        // - createChannel now returns EventLoopFuture<Void>
        // - PTY/Shell requests use SSHChannelRequestEvent differently
        // - See NIOSSH 0.12.0 documentation for examples

        // Placeholder: Set up basic channel handler
        let handler = try await sshChannel.pipeline.handler(type: NIOSSHHandler.self).get()

        // NOTE: The child channel creation and PTY setup needs to be
        // reimplemented using the current NIOSSH 0.12.0 API
        _ = handler // Use the handler to avoid warning
    }

    private func transmit(_ data: Data) async throws {
        guard let channel = channel else {
            throw SSHError.notConnected
        }

        var buffer = channel.allocator.buffer(capacity: data.count)
        buffer.writeBytes(data)
        try await channel.writeAndFlush(buffer)
    }

    private func handleIncomingData(_ data: Data) async {
        await onDataReceived?(data)
    }

    // MARK: - Reconnection Logic

    private func attemptReconnect() async {
        guard let config = config else { return }

        for attempt in 1...maxReconnectAttempts {
            await updateState(.reconnecting(attempt: attempt))

            // Exponential backoff
            let delay = reconnectDelayBase * pow(2.0, Double(attempt - 1))
            try? await Task.sleep(for: .seconds(delay))

            do {
                try await establishConnection(config: config)
                await updateState(.connected)
                await flushCommandQueue()
                return
            } catch {
                if attempt == maxReconnectAttempts {
                    await updateState(.failed(error))
                }
            }
        }
    }

    // MARK: - Command Queue

    private func queueCommand(_ data: Data) {
        guard commandQueue.count < maxQueueSize else {
            // Drop oldest commands if queue is full
            commandQueue.removeFirst()
            return
        }
        commandQueue.append(QueuedCommand(data: data))
    }

    private func flushCommandQueue() async {
        let commands = commandQueue
        commandQueue.removeAll()

        for command in commands {
            try? await transmit(command.data)
        }
    }

    // MARK: - State Management

    private func updateState(_ newState: ConnectionState) async {
        state = newState
        await onStateChange?(newState)
    }

    private func extractPassword(from authMethod: ConnectionConfig.AuthMethod) -> String {
        switch authMethod {
        case .password(let password):
            return password
        case .privateKey:
            return "" // Key auth handled separately
        }
    }

    // MARK: - Window Resize

    func resizeWindow(cols: Int, rows: Int) async throws {
        guard let channel = channel else { return }

        // TODO: Implement window resize for NIOSSH 0.12.0
        // The SSHChannelRequestEvent API has changed
        _ = (channel, cols, rows) // Use params to avoid warnings
    }
}

// MARK: - Error Types

enum SSHError: Error, LocalizedError {
    case notConfigured
    case notConnected
    case alreadyConnected
    case invalidData
    case invalidChannelType
    case internalError
    case authenticationFailed
    case timeout

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "SSH connection not configured"
        case .notConnected: return "Not connected to server"
        case .alreadyConnected: return "Already connected"
        case .invalidData: return "Invalid data format"
        case .invalidChannelType: return "Invalid SSH channel type"
        case .internalError: return "Internal connection error"
        case .authenticationFailed: return "Authentication failed"
        case .timeout: return "Connection timed out"
        }
    }
}

// MARK: - SSH Handlers

/// Simple password authentication delegate
final class PasswordAuthDelegate: NIOSSHClientUserAuthenticationDelegate, @unchecked Sendable {
    private let username: String
    private let password: String

    init(username: String, password: String) {
        self.username = username
        self.password = password
    }

    func nextAuthenticationType(
        availableMethods: NIOSSHAvailableUserAuthenticationMethods,
        nextChallengePromise: EventLoopPromise<NIOSSHUserAuthenticationOffer?>
    ) {
        if availableMethods.contains(.password) {
            nextChallengePromise.succeed(.init(
                username: username,
                serviceName: "ssh-connection",
                offer: .password(.init(password: password))
            ))
        } else {
            nextChallengePromise.succeed(nil)
        }
    }
}

/// Accept all host keys (for controlled VM environments)
final class AcceptAllHostKeysDelegate: NIOSSHClientServerAuthenticationDelegate, @unchecked Sendable {
    func validateHostKey(
        hostKey: NIOSSHPublicKey,
        validationCompletePromise: EventLoopPromise<Void>
    ) {
        // In a production app with user-configured hosts, you'd want proper validation
        // Since we control the VMs, we accept all keys
        validationCompletePromise.succeed(())
    }
}

/// Terminal data handler
final class SSHTerminalHandler: ChannelInboundHandler, @unchecked Sendable {
    typealias InboundIn = SSHChannelData

    private let onData: (Data) -> Void

    init(onData: @escaping (Data) -> Void) {
        self.onData = onData
    }

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let channelData = unwrapInboundIn(data)

        guard case .byteBuffer(let buffer) = channelData.data else { return }

        let data = Data(buffer: buffer)
        onData(data)
    }

    func errorCaught(context: ChannelHandlerContext, error: Error) {
        context.close(promise: nil)
    }
}

// MARK: - Connection Service

/// Observable connection service for SwiftUI integration
@Observable
@MainActor
final class ConnectionService {
    private let manager = SSHConnectionManager()

    var state: SSHConnectionManager.ConnectionState = .disconnected
    var receivedData: Data = Data()

    func configure(host: String, port: Int, username: String, password: String) async {
        let config = SSHConnectionManager.ConnectionConfig(
            host: host,
            port: port,
            username: username,
            authMethod: .password(password)
        )

        await manager.configure(
            config: config,
            onStateChange: { [weak self] newState in
                await MainActor.run {
                    self?.state = newState
                }
            },
            onDataReceived: { [weak self] data in
                await MainActor.run {
                    self?.receivedData.append(data)
                }
            }
        )
    }

    func connect() async throws {
        try await manager.connect()
    }

    func disconnect() async {
        await manager.disconnect()
    }

    func send(_ data: Data) async throws {
        try await manager.send(data)
    }

    func sendString(_ string: String) async throws {
        try await manager.sendString(string)
    }

    func resizeWindow(cols: Int, rows: Int) async throws {
        try await manager.resizeWindow(cols: cols, rows: rows)
    }
}
