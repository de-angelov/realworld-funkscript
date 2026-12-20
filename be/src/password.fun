// Password hashing through Effect's crypto services (PBKDF2-SHA256).
import { Effect } from "effect"
import { Digest, Kdf, SecureRandom } from "effect/crypto"
import { NodeCrypto } from "@effect/platform-node"
import { Hex } from "effect/encoding"
import { CryptoError } from "./errors.fun"

pbkdf2 = Kdf.pbkdf2({ hash: Digest.sha256, iterations: 120000 })

encodeUtf8 = (value: String) => TextEncoder().encode(value)

decodeHex = (value: String) =>
  Hex.decode(value)
  |> getSuccess
  |> getOrElse(() => Uint8Array.of())

export service PasswordHasher = {
  hash: (password: String) => Effect<String, CryptoError>
  verify: (password: String, stored: String) => Effect<Boolean, CryptoError>
}

export PasswordHasherLive =
  PasswordHasher {
    effect {
      kdf <- Kdf.Kdf
      random <- SecureRandom.SecureRandom
      => {
        hash: (password) =>
          effect {
            salt <- random.randomBytes(16)
            secret = encodeUtf8(password)
            derived <- kdf.derive(pbkdf2, secret, { salt, length: 32 })
            => "{Hex.encode(salt)}:{Hex.encode(derived)}"
          }
          |> mapError(() => CryptoError({ message: "Could not hash the password." }))
        verify: (password, stored) =>
          effect {
            parts = stored |> split(":")
            salt =
              parts[0]
              |> getOrElse(() => "")
              |> decodeHex
            expected = parts[1] |> getOrElse(() => "")
            secret = encodeUtf8(password)
            derived <- kdf.derive(pbkdf2, secret, { salt, length: 32 })
            => (derived |> Hex.encode) #= expected
          }
          |> mapError(() => CryptoError({ message: "Could not verify the password." }))
      }
    }
  }
  |> provide(NodeCrypto.layer)
