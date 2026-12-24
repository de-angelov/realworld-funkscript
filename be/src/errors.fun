import { Effect } from "effect"

// Recoverable domain errors. The HTTP layer maps these to RealWorld error responses.
export error ValidationError = {
  field: String
  message: String
}
export error Conflict = {
  field: String
  message: String
}
export error Unauthorized = {
  message: String
}
export error InvalidCredentials = {
  message: String
}
export error NotFound = {
  resource: String
}
export error Forbidden = {
  resource: String
}
export error DatabaseError = {
  message: String
}
export error CryptoError = {
  message: String
}

export schema AppError = ValidationError | Conflict | Unauthorized | InvalidCredentials | NotFound | Forbidden | DatabaseError | CryptoError

export requireResource = (resource: String) =>
  NotFound({ resource }) |>> Effect.fromOption
