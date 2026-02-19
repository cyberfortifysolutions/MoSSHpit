import Foundation
import NIOCore
import NIOSSH
import Crypto

/// Provides SSH authentication (password and public key).
final class SSHAuthHandler: NIOSSHClientUserAuthenticationDelegate {
    private let username: String
    private let password: String?
    private let privateKey: Curve25519.Signing.PrivateKey?
    private var attemptedPassword = false
    private var attemptedKey = false

    init(username: String, password: String) {
        self.username = username
        self.password = password
        self.privateKey = nil
    }

    init(username: String, privateKey: Curve25519.Signing.PrivateKey) {
        self.username = username
        self.password = nil
        self.privateKey = privateKey
    }

    func nextAuthenticationType(
        availableMethods: NIOSSHAvailableUserAuthenticationMethods,
        nextChallengePromise: EventLoopPromise<NIOSSHUserAuthenticationOffer?>
    ) {
        // Try public key first if available
        if let privateKey = privateKey, !attemptedKey, availableMethods.contains(.publicKey) {
            attemptedKey = true
            nextChallengePromise.succeed(
                NIOSSHUserAuthenticationOffer(
                    username: username,
                    serviceName: "ssh-connection",
                    offer: .privateKey(.init(privateKey: NIOSSHPrivateKey(ed25519Key: privateKey)))
                )
            )
            return
        }

        // Fall back to password
        if let password = password, !attemptedPassword, availableMethods.contains(.password) {
            attemptedPassword = true
            nextChallengePromise.succeed(
                NIOSSHUserAuthenticationOffer(
                    username: username,
                    serviceName: "ssh-connection",
                    offer: .password(.init(password: password))
                )
            )
            return
        }

        // No more methods to try
        nextChallengePromise.succeed(nil)
    }
}
