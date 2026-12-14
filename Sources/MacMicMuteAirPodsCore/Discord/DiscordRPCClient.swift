import Foundation
import AppKit
import Darwin

public struct DiscordCredentials {
    public var clientID: String
    public var token: String?
    public var refreshToken: String?
    public var tokenExpiry: Date?

    public init(clientID: String, token: String?, refreshToken: String?, tokenExpiry: Date?) {
        self.clientID = clientID
        self.token = token
        self.refreshToken = refreshToken
        self.tokenExpiry = tokenExpiry
    }
}

public enum DiscordRPCError: Error, LocalizedError {
    case notConfigured
    case notAuthenticated
    case socketNotFound
    case connectionFailed
    case disconnected
    case timeout
    case commandFailed(code: Int, message: String)
    case http(status: Int, message: String)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .notConfigured: return "Discord is not configured"
        case .notAuthenticated: return "Discord is not authorized"
        case .socketNotFound: return "Discord RPC socket not found"
        case .connectionFailed: return "Could not connect to Discord"
        case .disconnected: return "Discord disconnected"
        case .timeout: return "Discord did not respond"
        case .commandFailed(let code, let message):
            switch code {
            case 4007: return "Invalid Discord client ID"
            case 4009: return "Discord authorization expired"
            case 5000: return "Discord authorization was cancelled"
            default: return "Discord error \(code): \(message)"
            }
        case .http(let status, let message):
            if status == 401 { return "Discord authorization failed" }
            return "Discord HTTP \(status): \(message)"
        case .invalidResponse: return "Unexpected response from Discord"
        }
    }
}

public enum DiscordApp {
    /// Stable, PTB and Canary builds all expose the same RPC socket.
    public static let bundleIDs = [
        "com.hnc.Discord",
        "com.hnc.Discord.ptb",
        "com.hnc.Discord.canary"
    ]

    public static var isRunning: Bool {
        bundleIDs.contains {
            !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty
        }
    }

    /// True when a Discord desktop build is installed, whether or not it runs.
    public static var isInstalled: Bool {
        bundleIDs.contains {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
        }
    }

    /// Brings a running Discord to the front, or launches it. Falls back to the
    /// download page when Discord is not installed.
    public static func open(runningOnly: Bool = false) {
        if let running = bundleIDs.lazy
            .compactMap({ NSRunningApplication.runningApplications(withBundleIdentifier: $0).first })
            .first {
            running.activate()
            return
        }
        if let url = bundleIDs.lazy.compactMap({
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)
        }).first {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            return
        }
        guard !runningOnly else { return }
        if let download = URL(string: "https://discord.com/download") {
            NSWorkspace.shared.open(download)
        }
    }
}

/// Native Discord RPC client. Talks to the Discord desktop app over its local
/// Unix socket, authorizes through OAuth2, and keeps voice mute state in sync.
public final class DiscordRPCClient {
    public var onStateChange: ((DiscordState) -> Void)?
    public var onVoiceSettingsChanged: ((_ mute: Bool?, _ deaf: Bool?) -> Void)?
    public var onMuteChanged: ((Bool) -> Void)?
    public var onDeafenChanged: ((Bool) -> Void)?
    public var onVoiceConnectionChanged: ((Bool) -> Void)?
    public var onTokenUpdated: ((_ token: String, _ refreshToken: String?, _ expiry: Date) -> Void)?
    public var onTokenInvalid: (() -> Void)?

    private let queue = DispatchQueue(label: "com.macmicmuteairpods.discord", qos: .utility)
    private let scopes = ["rpc", "rpc.voice.read", "rpc.voice.write", "identify"]

    private var fd: Int32 = -1
    private var readSource: DispatchSourceRead?
    private var readBuffer = Data()
    private var pending: [String: (Result<[String: Any], Error>) -> Void] = [:]
    private var timeouts: [String: DispatchWorkItem] = [:]
    private var reconnectWork: DispatchWorkItem?

    private var shouldRun = false
    private var clientID = ""
    private var accessToken: String?
    private var refreshToken: String?
    private var tokenExpiry: Date?
    private var pkceVerifier: String?
    private var refreshing = false
    private var authenticated = false
    private var authenticating = false
    private var inVoice = false

    private var lastMute: Bool?
    private var lastDeaf: Bool?
    private var suppressMuteValue: Bool?
    private var suppressMuteUntil: Date?
    private var suppressDeafenValue: Bool?
    private var suppressDeafenUntil: Date?
    private var initialSyncDone = false
    private var retryDelay: TimeInterval = 1
    /// Last socket path that connected successfully; tried first on reconnect
    /// instead of re-scanning every candidate every cycle.
    private var lastGoodSocketPath: String?
    private var lastAuthorizeAt: Date?
    /// A freshly started Discord takes a moment to create its socket; a couple
    /// of quiet retries are better than flashing an error at the user.
    private var socketFailures = 0

    public init() {}

    // MARK: - Lifecycle

    public func start(credentials: DiscordCredentials) {
        queue.async {
            self.shouldRun = true
            self.clientID = credentials.clientID.trimmingCharacters(in: .whitespacesAndNewlines)
            self.accessToken = credentials.token
            self.refreshToken = credentials.refreshToken
            self.tokenExpiry = credentials.tokenExpiry
            self.pkceVerifier = nil
            self.refreshing = false
            self.authenticated = false
            self.authenticating = false
            self.retryDelay = 1
            self.closeSocket()
            self.setState(.connecting)

            guard !self.clientID.isEmpty else {
                self.shouldRun = false
                self.setState(.notConfigured)
                return
            }
            self.connect()
        }
    }

    public func stop() {
        queue.async {
            self.shouldRun = false
            self.reconnectWork?.cancel()
            self.reconnectWork = nil
            self.closeSocket()
            // Callers own the visible state: stop() is also used while
            // switching to "not configured", where .disabled would be wrong.
        }
    }

    public func reconnectIfNeeded() {
        queue.async {
            guard self.shouldRun, self.fd < 0 else { return }
            self.connect()
        }
    }

    public func restart(credentials: DiscordCredentials) {
        queue.async {
            self.shouldRun = false
            self.reconnectWork?.cancel()
            self.reconnectWork = nil
            self.closeSocket()
        }
        start(credentials: credentials)
    }

    // MARK: - Commands

    public func setMuted(_ muted: Bool, completion: ((Error?) -> Void)? = nil) {
        queue.async {
            guard self.authenticated else {
                DispatchQueue.main.async { completion?(DiscordRPCError.notAuthenticated) }
                return
            }
            self.suppressMuteValue = muted
            self.suppressMuteUntil = Date().addingTimeInterval(2)
            self.request(cmd: "SET_VOICE_SETTINGS", args: ["mute": muted], timeout: 5) { result in
                switch result {
                case .success(let frame):
                    let actual = (frame["data"] as? [String: Any])?["mute"] as? Bool
                    self.lastMute = actual ?? muted
                    DispatchQueue.main.async { completion?(nil) }
                case .failure(let error):
                    self.suppressMuteValue = nil
                    self.suppressMuteUntil = nil
                    DispatchQueue.main.async { completion?(error) }
                }
            }
        }
    }

    public func setDeafened(_ deafened: Bool, completion: ((Error?) -> Void)? = nil) {
        queue.async {
            guard self.authenticated else {
                DispatchQueue.main.async { completion?(DiscordRPCError.notAuthenticated) }
                return
            }
            self.suppressDeafenValue = deafened
            self.suppressDeafenUntil = Date().addingTimeInterval(2)
            self.request(cmd: "SET_VOICE_SETTINGS", args: ["deaf": deafened], timeout: 5) { result in
                switch result {
                case .success:
                    self.lastDeaf = deafened
                    DispatchQueue.main.async { completion?(nil) }
                case .failure(let error):
                    self.suppressDeafenValue = nil
                    self.suppressDeafenUntil = nil
                    DispatchQueue.main.async { completion?(error) }
                }
            }
        }
    }

    // MARK: - Connection

    private func connect() {
        guard shouldRun, fd < 0 else { return }

        guard DiscordApp.isInstalled else {
            setState(.discordNotInstalled)
            scheduleReconnect(delay: 30)
            return
        }

        guard DiscordApp.isRunning else {
            setState(.discordNotRunning)
            scheduleReconnect(delay: 30)
            return
        }

        let found = Self.findSocketPaths()
        let candidates: [String]
        if let lastGoodSocketPath, found.contains(lastGoodSocketPath) {
            candidates = [lastGoodSocketPath] + found.filter { $0 != lastGoodSocketPath }
        } else {
            candidates = found
        }
        guard !candidates.isEmpty else {
            setState(.discordNotRunning)
            scheduleReconnect()
            return
        }

        // A socket file in a shared temp dir could belong to another local
        // user/process squatting the well-known name. Only talk to sockets
        // owned by the current user (Discord runs as the same user).
        var opened: (fd: Int32, path: String)?
        for path in candidates {
            guard let candidate = Self.openSocket(path: path) else { continue }
            if Self.isOwnedByCurrentUser(candidate) {
                opened = (candidate, path)
                break
            }
            Log.discord.error("Rejecting Discord socket owned by another user at \(path, privacy: .public)")
            Darwin.close(candidate)
        }

        guard let (newFD, path) = opened else {
            socketFailures += 1
            Log.discord.error("Could not open a verified Discord socket (tried \(candidates, privacy: .public))")
            if socketFailures >= 3 {
                setState(.error("Could not open Discord's local socket — restart Discord and try again."))
            } else {
                setState(.connecting)
            }
            scheduleReconnect()
            return
        }

        socketFailures = 0
        lastGoodSocketPath = path
        fd = newFD
        readBuffer.removeAll(keepingCapacity: false)
        Log.discord.info("Connected to Discord socket at \(path, privacy: .public)")

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in self?.readAvailable() }
        source.resume()
        readSource = source

        let handshake: [String: Any] = ["v": 1, "client_id": clientID]
        guard let payload = try? JSONSerialization.data(withJSONObject: handshake),
              sendFrame(opcode: 0, payload: payload) else {
            closeSocket()
            scheduleReconnect()
            return
        }

        setState(.connecting)
        retryDelay = 1
    }

    private func disconnect(message: String? = nil) {
        closeSocket()
        authenticated = false
        authenticating = false
        inVoice = false

        if let message {
            setState(.error(message))
        } else if shouldRun {
            if !DiscordApp.isInstalled {
                setState(.discordNotInstalled)
            } else {
                setState(DiscordApp.isRunning ? .connecting : .discordNotRunning)
            }
        }

        if shouldRun {
            scheduleReconnect()
        }
    }

    private func scheduleReconnect(delay overrideDelay: TimeInterval? = nil) {
        guard shouldRun, reconnectWork == nil else { return }
        let delay = overrideDelay ?? retryDelay
        retryDelay = min(retryDelay * 2, 15)
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.reconnectWork = nil
            self.connect()
        }
        reconnectWork = work
        queue.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func closeSocket() {
        if let source = readSource {
            source.cancel()
            readSource = nil
        }
        if fd >= 0 {
            Darwin.close(fd)
            fd = -1
        }
        readBuffer.removeAll(keepingCapacity: false)
        failPending(DiscordRPCError.disconnected)
    }

    private func failPending(_ error: Error) {
        let callbacks = pending
        pending.removeAll()
        timeouts.values.forEach { $0.cancel() }
        timeouts.removeAll()
        for callback in callbacks.values {
            callback(.failure(error))
        }
    }

    // MARK: - Authentication

    private func handleReady() {
        guard !authenticated, !authenticating else { return }
        authenticating = true

        if let token = accessToken {
            if let expiry = tokenExpiry, expiry <= Date().addingTimeInterval(60),
               refreshToken != nil {
                refreshAccessToken()
            } else if tokenExpiry == nil || tokenExpiry! > Date().addingTimeInterval(60) {
                authenticate(token: token)
            } else {
                authorize()
            }
            return
        }

        if refreshToken != nil {
            refreshAccessToken()
            return
        }

        authorize()
    }

    private func authorize(force: Bool = false) {
        if !force, let lastAuthorizeAt, Date().timeIntervalSince(lastAuthorizeAt) < 60 {
            Log.discord.info("Throttling AUTHORIZE (previous attempt <60s ago); waiting for the reconnect cycle")
            setState(.connecting)
            scheduleReconnect()
            return
        }
        lastAuthorizeAt = Date()
        setState(.authorizing)

        // PKCE: Discord treats this as a public client, so no client secret
        // is needed at any point of the flow.
        let pkce = DiscordPKCE.generate()
        pkceVerifier = pkce.verifier
        accessToken = nil
        tokenExpiry = nil

        let args: [String: Any] = [
            "client_id": clientID,
            "scopes": scopes,
            "code_challenge": pkce.challenge,
            "code_challenge_method": "S256"
        ]
        request(cmd: "AUTHORIZE", args: args, timeout: 300) { result in
            switch result {
            case .success(let frame):
                guard let data = frame["data"] as? [String: Any],
                      let code = data["code"] as? String else {
                    self.fail(DiscordRPCError.invalidResponse)
                    return
                }
                self.exchangeCode(code)
            case .failure(let error):
                self.fail(error)
            }
        }
    }

    private func tokenRequest(_ items: [URLQueryItem], completion: @escaping (Result<[String: Any], Error>) -> Void) {
        var components = URLComponents()
        components.queryItems = items

        var request = URLRequest(url: URL(string: "https://discord.com/api/oauth2/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)

        URLSession.shared.dataTask(with: request) { data, response, error in
            self.queue.async {
                if let error {
                    completion(.failure(DiscordRPCError.http(status: 0, message: error.localizedDescription)))
                    return
                }
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
                guard (200...299).contains(status), let json,
                      json["access_token"] is String else {
                    let body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                    completion(.failure(DiscordRPCError.http(status: status, message: body)))
                    return
                }
                completion(.success(json))
            }
        }.resume()
    }

    private func storeTokens(_ json: [String: Any], token: String) {
        let expiresIn = json["expires_in"] as? TimeInterval ?? 604_800
        let expiry = Date().addingTimeInterval(expiresIn)
        accessToken = token
        tokenExpiry = expiry
        if let newRefresh = json["refresh_token"] as? String {
            refreshToken = newRefresh
        }
        pkceVerifier = nil
        let refresh = refreshToken
        DispatchQueue.main.async { self.onTokenUpdated?(token, refresh, expiry) }
    }

    private func exchangeCode(_ code: String) {
        guard let verifier = pkceVerifier else {
            fail(DiscordRPCError.invalidResponse)
            return
        }

        // The RPC AUTHORIZE flow hands the code back over IPC, but Discord
        // still stamps it with the application's registered redirect URI, so
        // the token exchange must repeat it.
        let items = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "grant_type", value: "authorization_code"),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "code_verifier", value: verifier),
            URLQueryItem(name: "redirect_uri", value: "http://localhost")
        ]

        tokenRequest(items) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let json):
                guard let token = json["access_token"] as? String else {
                    self.fail(DiscordRPCError.invalidResponse)
                    return
                }
                self.storeTokens(json, token: token)
                self.authenticate(token: token)
            case .failure(let error):
                self.fail(error)
            }
        }
    }

    private func refreshAccessToken() {
        guard !refreshing, let refreshToken else {
            authorize()
            return
        }
        refreshing = true

        // `none` client authentication + PKCE. Discord accepts this for the
        // code exchange always, and for refresh tokens when the application
        // is marked as a public client. Otherwise the user simply authorizes
        // again; the refresh token is kept either way.
        let items = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "grant_type", value: "refresh_token"),
            URLQueryItem(name: "refresh_token", value: refreshToken)
        ]

        tokenRequest(items) { [weak self] result in
            guard let self else { return }
            self.refreshing = false
            switch result {
            case .success(let json):
                guard let token = json["access_token"] as? String else {
                    self.authorize()
                    return
                }
                self.storeTokens(json, token: token)
                self.authenticate(token: token)
            case .failure(let error):
                self.accessToken = nil
                self.tokenExpiry = nil
                // Only a definitive invalid_grant means the stored refresh
                // token is dead. Transient failures (offline, 5xx) keep the
                // stored credentials so the next launch can retry refresh
                // instead of forcing a full re-authorization.
                if case DiscordRPCError.http(_, let message) = error,
                   message.contains("invalid_grant") {
                    DispatchQueue.main.async { self.onTokenInvalid?() }
                    self.refreshToken = nil
                }
                self.authorize(force: true)
            }
        }
    }

    private func authenticate(token: String) {
        request(cmd: "AUTHENTICATE", args: ["access_token": token], timeout: 15) { result in
            switch result {
            case .success(let frame):
                let data = frame["data"] as? [String: Any]
                let user = (data?["user"] as? [String: Any])?["username"] as? String ?? "Discord"
                self.authenticated = true
                self.authenticating = false
                self.retryDelay = 1
                self.setState(.connected(user: user))
                Log.discord.info("Authenticated with Discord as \(user, privacy: .public)")
                self.subscribe()
            case .failure(let error):
                self.authenticating = false
                if case DiscordRPCError.commandFailed(let code, _) = error, code == 4009 {
                    // Expired access token: refresh first. Stored credentials
                    // are only wiped if Discord definitively rejects the
                    // refresh token (see refreshAccessToken), never just
                    // because we momentarily cannot reach it.
                    self.accessToken = nil
                    self.tokenExpiry = nil
                    if self.refreshToken != nil {
                        self.refreshAccessToken()
                    } else {
                        self.authorize()
                    }
                } else {
                    self.fail(error)
                }
            }
        }
    }

    private func subscribe() {
        initialSyncDone = false
        queue.asyncAfter(deadline: .now() + 2) { [weak self] in
            self?.initialSyncDone = true
        }
        request(cmd: "SUBSCRIBE", evt: "VOICE_SETTINGS_UPDATE", timeout: 5) { _ in }
        request(cmd: "SUBSCRIBE", evt: "VOICE_CONNECTION_STATUS", timeout: 5) { _ in }
        request(cmd: "SUBSCRIBE", evt: "VOICE_CHANNEL_SELECT", timeout: 5) { _ in }

        request(cmd: "GET_VOICE_SETTINGS", args: [String](), timeout: 5) { result in
            guard case .success(let frame) = result else { return }
            // The first settings fetch is a snapshot, not a user action.
            self.handleVoiceSettings(frame["data"] as? [String: Any], initial: true)
            self.initialSyncDone = true
        }
        request(cmd: "GET_SELECTED_VOICE_CHANNEL", args: [String](), timeout: 5) { result in
            guard case .success(let frame) = result else { return }
            if let data = frame["data"] as? [String: Any], data["id"] != nil {
                self.setInVoice(true)
            } else {
                self.setInVoice(false)
            }
        }
    }

    // MARK: - Incoming frames

    private func readAvailable() {
        guard fd >= 0 else { return }
        var chunk = [UInt8](repeating: 0, count: 4096)

        while true {
            let count = recv(fd, &chunk, chunk.count, MSG_DONTWAIT)
            if count > 0 {
                readBuffer.append(contentsOf: chunk[0..<count])
            } else if count == 0 {
                disconnect(message: nil)
                return
            } else {
                if errno == EINTR { continue }
                if errno == EAGAIN || errno == EWOULDBLOCK { break }
                disconnect(message: nil)
                return
            }
        }

        parseFrames()
    }

    private func parseFrames() {
        guard let frames = DiscordFrame.drain(from: &readBuffer) else {
            disconnect(message: "Unexpected reply from Discord — restart Discord and try again.")
            return
        }
        for frame in frames {
            handle(opcode: frame.opcode, payload: frame.payload)
        }
    }

    private func handle(opcode: UInt32, payload: Data) {
        switch opcode {
        case 3: // PING
            _ = sendFrame(opcode: 4, payload: payload)
        case 2: // CLOSE
            let message = (try? JSONSerialization.jsonObject(with: payload) as? [String: Any])
                .flatMap { $0?["message"] as? String }
            disconnect(message: message ?? "Discord closed the connection — try reconnecting.")
        case 0, 1:
            handleFrame(payload)
        default:
            break
        }
    }

    private func handleFrame(_ payload: Data) {
        guard let frame = try? JSONSerialization.jsonObject(with: payload) as? [String: Any] else {
            Log.discord.error("Malformed Discord frame")
            return
        }

        let event = frame["evt"] as? String
        let nonce = frame["nonce"] as? String

        if let nonce, let callback = pending.removeValue(forKey: nonce) {
            timeouts.removeValue(forKey: nonce)?.cancel()
            if event == "ERROR" {
                let data = frame["data"] as? [String: Any]
                let code = data?["code"] as? Int ?? 0
                let message = data?["message"] as? String ?? "unknown error"
                callback(.failure(DiscordRPCError.commandFailed(code: code, message: message)))
            } else {
                callback(.success(frame))
            }
            return
        }

        switch event {
        case "READY":
            handleReady()
        case "VOICE_SETTINGS_UPDATE":
            handleVoiceSettings(frame["data"] as? [String: Any])
        case "VOICE_CONNECTION_STATUS":
            let state = (frame["data"] as? [String: Any])?["state"] as? String
            setInVoice(state == "VOICE_CONNECTED")
        case "VOICE_CHANNEL_SELECT":
            let channel = (frame["data"] as? [String: Any])?["channel_id"]
            setInVoice(channel != nil && !(channel is NSNull))
        case "ERROR":
            let data = frame["data"] as? [String: Any]
            let code = data?["code"] as? Int ?? 0
            let message = data?["message"] as? String ?? "unknown error"
            Log.discord.error("Discord event error \(code): \(message, privacy: .public)")
        default:
            break
        }
    }

    private func handleVoiceSettings(_ data: [String: Any]?, initial: Bool = false) {
        guard let data else { return }
        if let mute = data["mute"] as? Bool {
            let muted = isSuppressed(suppressMuteValue, until: suppressMuteUntil)
            if !(muted && mute != suppressMuteValue) {
                lastMute = mute
            }
            if muted {
                // Our own change echoed back, or a stale event from before it.
                if mute == suppressMuteValue {
                    suppressMuteValue = nil
                    suppressMuteUntil = nil
                }
            } else {
                suppressMuteValue = nil
                suppressMuteUntil = nil
                if !initial, initialSyncDone {
                    notifyMain { self.onMuteChanged?(mute) }
                }
            }
        }
        if let deaf = data["deaf"] as? Bool {
            let deafened = isSuppressed(suppressDeafenValue, until: suppressDeafenUntil)
            if !(deafened && deaf != suppressDeafenValue) {
                lastDeaf = deaf
            }
            if deafened {
                if deaf == suppressDeafenValue {
                    suppressDeafenValue = nil
                    suppressDeafenUntil = nil
                }
            } else {
                suppressDeafenValue = nil
                suppressDeafenUntil = nil
                if !initial, initialSyncDone {
                    notifyMain { self.onDeafenChanged?(deaf) }
                }
            }
        }
        notifyMain { self.onVoiceSettingsChanged?(self.lastMute, self.lastDeaf) }
    }

    private func setInVoice(_ value: Bool) {
        guard inVoice != value else { return }
        inVoice = value
        notifyMain { self.onVoiceConnectionChanged?(value) }
    }

    // MARK: - Requests

    private func request(
        cmd: String,
        args: Any? = nil,
        evt: String? = nil,
        timeout: TimeInterval = 10,
        completion: @escaping (Result<[String: Any], Error>) -> Void
    ) {
        let nonce = "sync;\(UUID().uuidString)"
        var payload: [String: Any] = ["cmd": cmd, "nonce": nonce]
        if let args { payload["args"] = args }
        if let evt { payload["evt"] = evt }

        guard let data = try? JSONSerialization.data(withJSONObject: payload) else {
            completion(.failure(DiscordRPCError.invalidResponse))
            return
        }

        pending[nonce] = completion
        let work = DispatchWorkItem { [weak self] in
            guard let self, let callback = self.pending.removeValue(forKey: nonce) else { return }
            self.timeouts.removeValue(forKey: nonce)
            callback(.failure(DiscordRPCError.timeout))
        }
        timeouts[nonce] = work
        queue.asyncAfter(deadline: .now() + timeout, execute: work)

        if !sendFrame(opcode: 1, payload: data) {
            pending.removeValue(forKey: nonce)
            timeouts.removeValue(forKey: nonce)?.cancel()
            completion(.failure(DiscordRPCError.disconnected))
        }
    }

    private func sendFrame(opcode: UInt32, payload: Data) -> Bool {
        guard fd >= 0 else { return false }
        let frame = DiscordFrame.encode(opcode: opcode, payload: payload)

        var offset = 0
        return frame.withUnsafeBytes { raw -> Bool in
            guard let base = raw.baseAddress else { return false }
            while offset < raw.count {
                let written = Darwin.write(fd, base.advanced(by: offset), raw.count - offset)
                if written > 0 {
                    offset += written
                } else if written < 0 && errno == EINTR {
                    continue
                } else {
                    return false
                }
            }
            return true
        }
    }

    private func isSuppressed(_ value: Bool?, until: Date?) -> Bool {
        guard value != nil, let until else { return false }
        return Date() < until
    }

    private func fail(_ error: Error) {
        let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        Log.discord.error("Discord failure: \(message, privacy: .public)")
        setState(.error(message))
        closeSocket()
        authenticated = false
        authenticating = false
        if shouldRun { scheduleReconnect() }
    }

    private func setState(_ state: DiscordState) {
        notifyMain { self.onStateChange?(state) }
    }

    private func notifyMain(_ block: @escaping () -> Void) {
        DispatchQueue.main.async(execute: block)
    }

    // MARK: - Socket helpers

    private static func findSocketPaths() -> [String] {
        let bases = [NSTemporaryDirectory(), "/var/tmp/", "/tmp/"]
        var paths: [String] = []
        for base in bases {
            for index in 0..<10 {
                let path = base + "discord-ipc-\(index)"
                if access(path, F_OK) == 0 { paths.append(path) }
            }
        }
        return paths
    }

    private static func isOwnedByCurrentUser(_ descriptor: Int32) -> Bool {
        var info = stat()
        guard fstat(descriptor, &info) == 0 else { return false }
        return info.st_uid == getuid()
    }

    private static func openSocket(path: String) -> Int32? {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { return nil }

        // Darwin.write() to a peer-closed socket raises SIGPIPE, whose
        // default action kills the process. SO_NOSIGPIPE makes it return
        // EPIPE instead, which sendFrame already handles as a disconnect.
        var noSigPipe: Int32 = 1
        _ = withUnsafePointer(to: &noSigPipe) {
            setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, $0,
                       socklen_t(MemoryLayout<Int32>.size))
        }
        // Bounded send so a wedged peer cannot stall the RPC queue forever.
        var sendTimeout = timeval(tv_sec: 2, tv_usec: 0)
        _ = withUnsafePointer(to: &sendTimeout) {
            setsockopt(descriptor, SOL_SOCKET, SO_SNDTIMEO, $0,
                       socklen_t(MemoryLayout<timeval>.size))
        }

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let pathCapacity = MemoryLayout.size(ofValue: address.sun_path)

        path.utf8CString.withUnsafeBufferPointer { source in
            withUnsafeMutableBytes(of: &address.sun_path) { destination in
                let count = min(source.count, pathCapacity - 1)
                destination.copyBytes(from: UnsafeRawBufferPointer(source).prefix(count))
            }
        }

        let result = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        guard result == 0 else {
            Darwin.close(descriptor)
            return nil
        }
        return descriptor
    }
}
