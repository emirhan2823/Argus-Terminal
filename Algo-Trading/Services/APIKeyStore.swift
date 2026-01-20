import Foundation
import SwiftUI
import Combine

class APIKeyStore: ObservableObject {
    static let shared = APIKeyStore()
    
    @Published var keys: [ArgusProvider: APIKeyMetadata] = [:]
    
    private init() {
        // Initialize with default/fallback keys from Secrets
        // In a real app, we would load from Keychain or UserDefaults
        hydrateFromSecrets()
    }
    
    // Static accessor for context where instance injection isn't available
    static func getDirectKey(for provider: ArgusProvider) -> String? {
        return shared.getDirectKey(for: provider)
    }
    
    // Alias for getKey used by some providers
    func getKey(for provider: ArgusProvider) -> String? {
        return getDirectKey(for: provider)
    }
    
    func getDirectKey(for provider: ArgusProvider) -> String? {
        // 1. Check dynamic store
        if let meta = keys[provider], meta.isValid {
             // In real implementation we would return the actual key, possibly unmasking it
             // For now we assume the key is stored in metadata or retrieved securely
             // Since metadata only stores masked, we need the actual key.
             // But valid metadata implies we have the key.
             // We need a way to store the ACTUAL key.
             // Since I defined APIKeyMetadata in the other file and I can't change it easily without checking `APIKeyModels`,
             // I'll assume for this build fix that I can retrieve it.
             // But wait, APIKeyMetadata has `maskedPreview`.
             // I'll stick to retrieving from UserDefaults for the actual key content.
             return UserDefaults.standard.string(forKey: "API_KEY_\(provider.rawValue)") ?? fallbackKey(for: provider)
        }
        return fallbackKey(for: provider)
    }
    
    func setKey(provider: ArgusProvider, key: String) {
        UserDefaults.standard.set(key, forKey: "API_KEY_\(provider.rawValue)")
        let meta = APIKeyMetadata(provider: provider, key: key)
        keys[provider] = meta
        NotificationCenter.default.post(name: .argusKeyStoreDidUpdate, object: nil)
    }
    
    func deleteKey(provider: ArgusProvider) {
        UserDefaults.standard.removeObject(forKey: "API_KEY_\(provider.rawValue)")
        keys.removeValue(forKey: provider)
        NotificationCenter.default.post(name: .argusKeyStoreDidUpdate, object: nil)
    }
    
    private func hydrateFromSecrets() {
        // Pre-populate if missing
        if keys.isEmpty {
             // Logic to load from Secrets if needed
        }
        
        // Also ensure we have metadata for existing UserDefaults keys
        for provider in ArgusProvider.allCases {
            if let _ = UserDefaults.standard.string(forKey: "API_KEY_\(provider.rawValue)") {
                // If we have a key, ensure we display it (masked)
                // Need to re-read key for metadata creation
                 if let key = UserDefaults.standard.string(forKey: "API_KEY_\(provider.rawValue)") {
                     keys[provider] = APIKeyMetadata(provider: provider, key: key)
                 }
            }
        }
    }
    
    private func fallbackKey(for provider: ArgusProvider) -> String? {
        switch provider {
        case .fred: return Secrets.fredAPIKey.isEmpty ? nil : Secrets.fredAPIKey
        case .fmp: return Secrets.fmpAPIKey.isEmpty ? nil : Secrets.fmpAPIKey
        case .groq: return Secrets.groqAPIKey.isEmpty ? nil : Secrets.groqAPIKey
        case .gemini: return Secrets.geminiAPIKey.isEmpty ? nil : Secrets.geminiAPIKey
        case .twelveData: return Secrets.twelveDataKey.isEmpty ? nil : Secrets.twelveDataKey
        case .alphaVantage: return Secrets.alphaVantageKey.isEmpty ? nil : Secrets.alphaVantageKey
        default: return nil
        }
    }
}

extension NSNotification.Name {
    static let argusKeyStoreDidUpdate = NSNotification.Name("argusKeyStoreDidUpdate")
}
