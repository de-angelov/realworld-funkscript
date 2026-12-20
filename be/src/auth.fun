// Authentication workflows: registration, login, sessions, and profile updates.
import { Effect, Layer, Option } from "effect"
import { SecureRandom } from "effect/crypto"
import { Base64Url } from "effect/encoding"
import { NodeCrypto } from "@effect/platform-node"
import { Database, DatabaseLive } from "./database.fun"
import { AuthSession, UserRow, validateEmailText, validateNonBlank, validatePasswordText, requireEmail, requireNonBlank, requirePassword, requirePresent } from "./domain.fun"
import { LoginUserFields, RegisterUserFields, UpdateUserFields } from "../../common/contract.fun"
import { AppError, Conflict, InvalidCredentials, Unauthorized, ValidationError } from "./errors.fun"
import { PasswordHasher, PasswordHasherLive } from "./password.fun"

invalidCredentials = () => Effect.fail(InvalidCredentials({ message: "invalid" }))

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
          => Base64Url.encode(bytes)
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
            session <- createSession(user)
            => session
          }

        login: (fields) =>
          effect {
            email <- requireEmail(fields.email, "email")
            password <- requirePresent(fields.password, "password")
            found <- database.findUserByEmail(email)
            user <- match found
              | None => invalidCredentials()
              | Some(row) => Effect.succeed(row)
            valid <- passwords.verify(password, user.passwordHash)
            session <- match valid
              | true => createSession(user)
              | false => invalidCredentials()
            => session
          }

        requireUser: (token) =>
          match token
            | None => Effect.fail(Unauthorized({ message: "is missing" }))
            | Some(value) =>
                effect {
                  found <- database.findUserByToken(value)
                  user <- match found
                    | None => Effect.fail(Unauthorized({ message: "invalid" }))
                    | Some(row) => Effect.succeed(row)
                  => user
                }

        optionalUser: (token) =>
          match token
            | None => Effect.succeed(Option.none())
            | Some(value) => database.findUserByToken(value)

        updateUser: (user, fields) =>
          effect {
            usernameField: JSNullish<String> = fields.username
            emailField: JSNullish<String> = fields.email
            passwordField: JSNullish<String> = fields.password
            bioField: JSNullish<String> = fields.bio
            imageField: JSNullish<String> = fields.image

            username <- match usernameField
              | Failure(Undefined) => Effect.succeed(user.username)
              | Failure(Null) => Effect.fail(ValidationError({
                field: "username"
                message: "can't be blank"
              }))
              | Success(text) => validateNonBlank(text, "username")

            email <- match emailField
              | Failure(Undefined) => Effect.succeed(user.email)
              | Failure(Null) => Effect.fail(ValidationError({ field: "email", message: "can't be blank" }))
              | Success(text) => validateEmailText(text, "email")

            passwordHash <- match passwordField
              | Failure(Undefined) => Effect.succeed(user.passwordHash)
              | Failure(Null) => Effect.fail(ValidationError({
                field: "password"
                message: "can't be blank"
              }))
              | Success(text) =>
                  effect {
                    password <- validatePasswordText(text, "password")
                    hash <- passwords.hash(password)
                    => hash
                  }

            bio <- match bioField
              | Failure(Undefined) => Effect.succeed(user.bio)
              | Failure(Null) => Effect.succeed("")
              | Success(text) => Effect.succeed(text |> trim)

            image <- match imageField
              | Failure(Undefined) => Effect.succeed(user.image)
              | Failure(Null) => Effect.succeed("")
              | Success(text) => Effect.succeed(text |> trim)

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
