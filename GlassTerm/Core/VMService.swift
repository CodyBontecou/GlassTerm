import Foundation

// MARK: - VM Service Protocol

/// Protocol for external VM service integration
/// Implement this with your specific VM provider (exe.dev, etc.)
protocol VMServiceProtocol: Sendable {
    func getActiveVM() async throws -> VMInstance
    func provisionVM() async throws -> VMInstance
    func terminateVM(id: String) async throws
    func getSSHCredentials(vmId: String) async throws -> SSHCredentials
}

// MARK: - VM Models

struct VMInstance: Codable, Sendable {
    let id: String
    let host: String
    let port: Int
    let status: VMStatus
    let createdAt: Date
    let expiresAt: Date?

    enum VMStatus: String, Codable, Sendable {
        case provisioning
        case running
        case stopped
        case terminated
    }
}

struct SSHCredentials: Codable, Sendable {
    let username: String
    let authMethod: AuthMethod

    enum AuthMethod: Codable, Sendable {
        case password(String)
        case privateKey(keyData: Data, passphrase: String?)
    }
}

// MARK: - VM Service Implementation

/// Concrete implementation for your VM service
/// Replace the placeholder API calls with your actual service
actor VMService: VMServiceProtocol {
    private let baseURL: URL
    private let apiKey: String
    private let urlSession: URLSession

    private var cachedVM: VMInstance?
    private var cachedCredentials: SSHCredentials?

    init(baseURL: URL, apiKey: String) {
        self.baseURL = baseURL
        self.apiKey = apiKey

        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = [
            "Authorization": "Bearer \(apiKey)",
            "Content-Type": "application/json"
        ]
        self.urlSession = URLSession(configuration: config)
    }

    // MARK: - Public Methods

    func getActiveVM() async throws -> VMInstance {
        // Return cached VM if still valid
        if let cached = cachedVM, cached.status == .running {
            return cached
        }

        // Fetch from API
        let url = baseURL.appendingPathComponent("vms/active")
        let (data, response) = try await urlSession.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw VMServiceError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200:
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let vm = try decoder.decode(VMInstance.self, from: data)
            cachedVM = vm
            return vm

        case 404:
            // No active VM, provision a new one
            return try await provisionVM()

        default:
            throw VMServiceError.apiError(statusCode: httpResponse.statusCode)
        }
    }

    func provisionVM() async throws -> VMInstance {
        let url = baseURL.appendingPathComponent("vms/provision")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        // Add any provisioning parameters
        let params: [String: Any] = [
            "image": "ubuntu-22.04",
            "size": "small"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: params)

        let (data, response) = try await urlSession.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 201 else {
            throw VMServiceError.provisioningFailed
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let vm = try decoder.decode(VMInstance.self, from: data)
        cachedVM = vm
        return vm
    }

    func terminateVM(id: String) async throws {
        let url = baseURL.appendingPathComponent("vms/\(id)")

        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"

        let (_, response) = try await urlSession.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw VMServiceError.terminationFailed
        }

        cachedVM = nil
        cachedCredentials = nil
    }

    func getSSHCredentials(vmId: String) async throws -> SSHCredentials {
        // Return cached credentials if available
        if let cached = cachedCredentials {
            return cached
        }

        let url = baseURL.appendingPathComponent("vms/\(vmId)/credentials")
        let (data, response) = try await urlSession.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw VMServiceError.credentialsFetchFailed
        }

        let decoder = JSONDecoder()
        let credentials = try decoder.decode(SSHCredentials.self, from: data)
        cachedCredentials = credentials
        return credentials
    }

    // MARK: - Convenience

    /// Connect to the user's VM, provisioning if needed
    func connectToUserVM() async throws -> (VMInstance, SSHCredentials) {
        let vm = try await getActiveVM()

        // Wait for VM to be ready if still provisioning
        if vm.status == .provisioning {
            try await waitForVMReady(vmId: vm.id)
        }

        let credentials = try await getSSHCredentials(vmId: vm.id)
        return (vm, credentials)
    }

    private func waitForVMReady(vmId: String, maxAttempts: Int = 30) async throws {
        for _ in 0..<maxAttempts {
            try await Task.sleep(for: .seconds(2))

            let url = baseURL.appendingPathComponent("vms/\(vmId)/status")
            let (data, _) = try await urlSession.data(from: url)

            struct StatusResponse: Decodable {
                let status: VMInstance.VMStatus
            }

            let status = try JSONDecoder().decode(StatusResponse.self, from: data)

            if status.status == .running {
                return
            } else if status.status == .terminated {
                throw VMServiceError.vmTerminated
            }
        }

        throw VMServiceError.vmProvisioningTimeout
    }
}

// MARK: - Errors

enum VMServiceError: Error, LocalizedError {
    case invalidResponse
    case apiError(statusCode: Int)
    case provisioningFailed
    case terminationFailed
    case credentialsFetchFailed
    case vmTerminated
    case vmProvisioningTimeout
    case notConfigured

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Invalid response from VM service"
        case .apiError(let code):
            return "API error: \(code)"
        case .provisioningFailed:
            return "Failed to provision VM"
        case .terminationFailed:
            return "Failed to terminate VM"
        case .credentialsFetchFailed:
            return "Failed to fetch SSH credentials"
        case .vmTerminated:
            return "VM was terminated unexpectedly"
        case .vmProvisioningTimeout:
            return "VM provisioning timed out"
        case .notConfigured:
            return "VM service not configured"
        }
    }
}

// MARK: - App Integration

/// Observable wrapper for SwiftUI integration
@Observable
@MainActor
final class VMConnectionCoordinator {
    private var vmService: VMService?
    private var connectionService: ConnectionService?

    var isConnected: Bool = false
    var isConnecting: Bool = false
    var errorMessage: String?
    var vmInfo: VMInstance?

    func configure(baseURL: URL, apiKey: String) {
        vmService = VMService(baseURL: baseURL, apiKey: apiKey)
        connectionService = ConnectionService()
    }

    func connect() async {
        guard let vmService = vmService,
              let connectionService = connectionService else {
            errorMessage = "Service not configured"
            return
        }

        isConnecting = true
        errorMessage = nil

        do {
            let (vm, credentials) = try await vmService.connectToUserVM()
            vmInfo = vm

            // Extract password from credentials
            let password: String
            switch credentials.authMethod {
            case .password(let pwd):
                password = pwd
            case .privateKey:
                // For key-based auth, you'd need to handle this differently
                throw VMServiceError.credentialsFetchFailed
            }

            await connectionService.configure(
                host: vm.host,
                port: vm.port,
                username: credentials.username,
                password: password
            )

            try await connectionService.connect()
            isConnected = true

        } catch {
            errorMessage = error.localizedDescription
            isConnected = false
        }

        isConnecting = false
    }

    func disconnect() async {
        await connectionService?.disconnect()
        isConnected = false
    }
}
