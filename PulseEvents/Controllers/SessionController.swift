import FirebaseAuth
import FirebaseDatabase
import Foundation
import Observation

@Observable
final class SessionController {
    var isAuthenticated = false
    var role: UserRole?
    var userId: String?
    var displayName: String?
    var buyerBirthDate: Date?
    var buyerInterests: [String] = []
    var sellerOrganizationName: String?
    var sellerDescription: String?
    var sellerCategory: String?
    var errorMessage: String?

    private let database: DatabaseReference
    private let defaults: UserDefaults
    private var authHandle: AuthStateDidChangeListenerHandle?

    init(
        database: DatabaseReference = Database.database().reference(),
        defaults: UserDefaults = .standard
    ) {
        self.database = database
        self.defaults = defaults

        if let currentUser = Auth.auth().currentUser {
            userId = currentUser.uid
            isAuthenticated = true
            role = cachedRole(for: currentUser.uid)
            displayName = cachedDisplayName(for: currentUser.uid)
        }

        authHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { await self?.handleAuthState(user) }
        }
    }

    deinit {
        if let authHandle {
            Auth.auth().removeStateDidChangeListener(authHandle)
        }
    }

    func signIn(email: String, password: String) async {
        do {
            let authResult = try await signInWithEmail(email: email, password: password)
            await handleAuthState(authResult.user)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signUpBuyer(email: String, password: String, name: String, birthDate: Date, interests: [String]) async {
        do {
            let authResult = try await createUser(email: email, password: password)
            let uid = authResult.user.uid
            let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanedInterests = BuyerInterestCatalog.normalized(interests)
            let payload: [String: Any] = [
                "email": email,
                "role": UserRole.buyer.rawValue,
                "displayName": cleanedName,
                "birthDate": birthDate.timeIntervalSince1970,
                "interests": cleanedInterests,
                "createdAt": Date().timeIntervalSince1970,
                "updatedAt": Date().timeIntervalSince1970
            ]
            try await setValue(payload, at: "users/\(uid)")
            await handleAuthState(authResult.user)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signUpSeller(email: String, password: String, organizationName: String, description: String, category: String) async {
        do {
            let authResult = try await createUser(email: email, password: password)
            let uid = authResult.user.uid
            let payload: [String: Any] = [
                "email": email,
                "role": UserRole.seller.rawValue,
                "displayName": organizationName,
                "sellerProfile": [
                    "organizationName": organizationName,
                    "description": description,
                    "category": category
                ],
                "createdAt": Date().timeIntervalSince1970,
                "updatedAt": Date().timeIntervalSince1970
            ]
            try await setValue(payload, at: "users/\(uid)")
            await handleAuthState(authResult.user)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() {
        do {
            let signedOutUserId = userId
            try Auth.auth().signOut()
            isAuthenticated = false
            role = nil
            userId = nil
            displayName = nil
            buyerBirthDate = nil
            buyerInterests = []
            sellerOrganizationName = nil
            sellerDescription = nil
            sellerCategory = nil
            if let signedOutUserId {
                clearCachedSession(for: signedOutUserId)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handleAuthState(_ user: User?) async {
        guard let user else {
            isAuthenticated = false
            role = nil
            userId = nil
            displayName = nil
            buyerBirthDate = nil
            buyerInterests = []
            sellerOrganizationName = nil
            sellerDescription = nil
            sellerCategory = nil
            return
        }

        userId = user.uid
        isAuthenticated = true
        role = cachedRole(for: user.uid)
        displayName = cachedDisplayName(for: user.uid)

        do {
            let snapshot = try await getData(at: "users/\(user.uid)")
            guard let data = snapshot.value as? [String: Any] else {
                return
            }
            let roleValue = data["role"] as? String
            let resolvedRole = UserRole(rawValue: roleValue ?? "") ?? role
            role = resolvedRole

            let resolvedDisplayName = data["displayName"] as? String ?? displayName
            displayName = resolvedDisplayName
            isAuthenticated = true
            if let resolvedRole {
                cacheRole(resolvedRole, for: user.uid)
            }
            if let resolvedDisplayName {
                cacheDisplayName(resolvedDisplayName, for: user.uid)
            }

            if let seller = data["sellerProfile"] as? [String: Any] {
                sellerOrganizationName = seller["organizationName"] as? String
                sellerDescription = seller["description"] as? String
                sellerCategory = seller["category"] as? String
            } else {
                sellerOrganizationName = nil
                sellerDescription = nil
                sellerCategory = nil
            }

            if resolvedRole == .buyer {
                if let birthTimestamp = data["birthDate"] as? TimeInterval {
                    buyerBirthDate = Date(timeIntervalSince1970: birthTimestamp)
                } else {
                    buyerBirthDate = nil
                }

                let interests = (data["interests"] as? [Any] ?? [])
                    .compactMap { $0 as? String }
                buyerInterests = BuyerInterestCatalog.normalized(interests)
            } else {
                buyerBirthDate = nil
                buyerInterests = []
            }
        } catch {
            errorMessage = error.localizedDescription
            isAuthenticated = true
        }
    }

    func updateSellerProfile(description: String, category: String) async {
        guard let userId else { return }
        do {
            let updates: [String: Any] = [
                "sellerProfile/description": description,
                "sellerProfile/category": category,
                "updatedAt": Date().timeIntervalSince1970
            ]
            try await updateChildValues(updates, at: "users/\(userId)")
            sellerDescription = description
            sellerCategory = category
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateBuyerProfile(name: String, birthDate: Date, interests: [String]) async {
        guard let userId else { return }
        do {
            let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanedInterests = BuyerInterestCatalog.normalized(interests)
            let updates: [String: Any] = [
                "displayName": cleanedName,
                "birthDate": birthDate.timeIntervalSince1970,
                "interests": cleanedInterests,
                "updatedAt": Date().timeIntervalSince1970
            ]
            try await updateChildValues(updates, at: "users/\(userId)")
            displayName = cleanedName
            buyerBirthDate = birthDate
            buyerInterests = cleanedInterests
            cacheDisplayName(cleanedName, for: userId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func signInWithEmail(email: String, password: String) async throws -> AuthDataResult {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<AuthDataResult, Error>) in
            Auth.auth().signIn(withEmail: email, password: password) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let result {
                    continuation.resume(returning: result)
                } else {
                    continuation.resume(throwing: NSError(domain: "PulseEvents", code: -1))
                }
            }
        }
    }

    private func createUser(email: String, password: String) async throws -> AuthDataResult {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<AuthDataResult, Error>) in
            Auth.auth().createUser(withEmail: email, password: password) { result, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let result {
                    continuation.resume(returning: result)
                } else {
                    continuation.resume(throwing: NSError(domain: "PulseEvents", code: -1))
                }
            }
        }
    }

    private func setValue(_ value: Any, at path: String) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            database.child(path).setValue(value) { error, _ in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private func getData(at path: String) async throws -> DataSnapshot {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<DataSnapshot, Error>) in
            database.child(path).getData { error, snapshot in
                if let error {
                    continuation.resume(throwing: error)
                } else if let snapshot {
                    continuation.resume(returning: snapshot)
                } else {
                    continuation.resume(throwing: NSError(domain: "PulseEvents", code: -1))
                }
            }
        }
    }

    private func updateChildValues(_ values: [String: Any], at path: String) async throws {
        let payload: [AnyHashable: Any] = values.reduce(into: [:]) { result, pair in
            result[pair.key] = pair.value
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            database.child(path).updateChildValues(payload) { error, _ in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    private func cacheRole(_ role: UserRole, for userId: String) {
        defaults.set(role.rawValue, forKey: roleCacheKey(for: userId))
    }

    private func cachedRole(for userId: String) -> UserRole? {
        guard let raw = defaults.string(forKey: roleCacheKey(for: userId)) else { return nil }
        return UserRole(rawValue: raw)
    }

    private func cacheDisplayName(_ displayName: String, for userId: String) {
        defaults.set(displayName, forKey: displayNameCacheKey(for: userId))
    }

    private func cachedDisplayName(for userId: String) -> String? {
        defaults.string(forKey: displayNameCacheKey(for: userId))
    }

    private func clearCachedSession(for userId: String) {
        defaults.removeObject(forKey: roleCacheKey(for: userId))
        defaults.removeObject(forKey: displayNameCacheKey(for: userId))
    }

    private func roleCacheKey(for userId: String) -> String {
        "session.role.\(userId)"
    }

    private func displayNameCacheKey(for userId: String) -> String {
        "session.displayName.\(userId)"
    }
}
