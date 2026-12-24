// Authentication workflows: registration, login, sessions, and profile updates.
import { Effect, Layer, Option, Schema } from "effect"
import { SecureRandom } from "effect/crypto"
import { Base64Url } from "effect/encoding"
import { NodeCrypto } from "@effect/platform-node"
import { Database, DatabaseLive } from "./database.fun"
import { AuthSession, UserRow, validateEmailText, updateRequiredText, validatePasswordText, requireEmail, requireNonBlank, requirePassword, requirePresent } from "./domain.fun"
import { SessionToken, LoginUserFields, RegisterUserFields, UpdateUserFields } from "../../common/contract.fun"
import { AppError, CryptoError, Conflict, InvalidCredentials, Unauthorized, ValidationError } from "./errors.fun"
import { PasswordHasher, PasswordHasherLive } from "./password.fun"

invalidCredentials = () => Effect.fail(InvalidCredentials({ message: "invalid" }))

updateProfileText = (value: JSNullish<String>, current: String): String =>
  match value
    | Failure(Undefined) => current
    | Failure(Null) => ""
    | Success(text) => text |> trim

export service Auth = {
  register: (fields: RegisterUserFields) => Effect<AuthSession, AppError>
  login: (fields: LoginUserFields) => Effect<AuthSession, AppError>
  requireUser: (token: Option<String>) => Effect<UserRow, AppError>
  optionalUser: (token: Option<String>) => Effect<Option<UserRow>, AppError>
  updateUser: (user: UserRow, fields: UpdateUserFields) => Effect<UserRow, AppError>
  logout: (token: String) => Effect<Void, AppError>
}

export AuthLive =
  Auth {
    effect {
      database <- Database
      passwords <- PasswordHasher
      random <- SecureRandom.SecureRandom

      newToken = () =>
        effect {
          bytes <- random.randomBytes(32)
          => token <- Schema.decodeUnknownEffect(SessionToken)(Base64Url.encode(bytes)) |> mapError(() => CryptoError({ message: "Invalid session token" }))
        }

      createSession = (user: UserRow) =>
        effect {
          token <- newToken()
          _ <- database.createSession(token, user.id)
          => { user, token }
        }

      => {
        register: (fields) =>
          effect {
            username <- requireNonBlank(fields.username, "username")
            email <- requireEmail(fields.email, "email")
            password <- requirePassword(fields.password, "password")

            takenUsername <- database.findUserByUsername(username)
            _ <- match takenUsername
              | Some(_) => Effect.fail(Conflict({
                field: "username"
                message: "has already been taken"
              }))
              | None => Effect.void

            takenEmail <- database.findUserByEmail(email)
            _ <- match takenEmail
              | Some(_) => Effect.fail(Conflict({
                field: "email"
                message: "has already been taken"
              }))
              | None => Effect.void

            passwordHash <- passwords.hash(password)
            userId <- database.insertUser(username, email, passwordHash, "", "")
            user: UserRow = {
              id: userId
              username
              email
              passwordHash
              bio: ""
              image: ""
            }
            => session <- createSession(user)
          }

        login: (fields) =>
          effect {
            email <- requireEmail(fields.email, "email")
            password <- requirePresent(fields.password, "password")
            found <- database.findUserByEmail(email)
            user <- Effect.fromOption(found, () => InvalidCredentials({ message: "invalid" }))
            valid <- passwords.verify(password, user.passwordHash)
            => session <- match valid
              | true => createSession(user)
              | false => invalidCredentials()
          }

        requireUser: (token) =>
          effect {
            value <- Effect.fromOption(token, () => Unauthorized({ message: "is missing" }))
            found <- database.findUserByToken(value)
            => user <- Effect.fromOption(found, () => Unauthorized({ message: "invalid" }))
          }

        optionalUser: (token) =>
          match token
            | None => Effect.succeed(Option.none())
            | Some(value) => database.findUserByToken(value)

        updateUser: (user, fields) =>
          effect {
            username <- updateRequiredText(fields.username, user.username, "username")
            email <- match fields.email
              | Failure(Undefined) => Effect.succeed(user.email)
              | Failure(Null) => Effect.fail(ValidationError({ field: "email", message: "can't be blank" }))
              | Success(text) => validateEmailText(text, "email")

            passwordHash <- match fields.password
              | Failure(Undefined) => Effect.succeed(user.passwordHash)
              | Failure(Null) => Effect.fail(ValidationError({
                field: "password"
                message: "can't be blank"
              }))
              | Success(text) =>
                  effect {
                    password <- validatePasswordText(text, "password")
                    => hash <- passwords.hash(password)
                  }

            bio = updateProfileText(fields.bio, user.bio)
            image = updateProfileText(fields.image, user.image)

            emailOwner <- database.findUserByEmail(email)
            _ <- match emailOwner
              | Some(other) when other.id #! user.id =>
                  Effect.fail(Conflict({
                    field: "email"
                    message: "has already been taken"
                  }))
              | _ => Effect.void

            usernameOwner <- database.findUserByUsername(username)
            _ <- match usernameOwner
              | Some(other) when other.id #! user.id =>
                  Effect.fail(Conflict({
                    field: "username"
                    message: "has already been taken"
                  }))
              | _ => Effect.void

            _ <- database.updateUser(user.id, username, email, passwordHash, bio, image)
            => {
              id: user.id
              username
              email
              passwordHash
              bio
              image
            }
          }

        logout: (token) =>
          database.deleteSession(token)
      }
    }
  }
  |> provide(Layer.mergeAll(DatabaseLive, PasswordHasherLive, NodeCrypto.layer))
