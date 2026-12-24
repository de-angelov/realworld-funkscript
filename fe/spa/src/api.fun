import { Array as Arr, Effect, Option, Record, Schema } from "effect"
import { FetchHttpClient, HttpClientError } from "effect/http"
import { HttpApiClient } from "effect/http-api"
import { ConduitApi } from "../../../common/http.fun"
import { ErrorResponse, SessionToken } from "../../../common/contract.fun"

// Construct the client once. Its methods return lazy Effects.
client = Effect.runSync(Effect.provide(HttpApiClient.make(ConduitApi), FetchHttpClient.layer))
export api = client.conduit

export memberHeaders = (token: SessionToken) => ({ authorization: "Token {token}" })

export viewerHeaders = (token: Option<SessionToken>) =>
  match token
    | Some(value) => memberHeaders(value)
    | None => {}

export errorMessage = (cause: Unknown): String =>
  match Schema.decodeUnknownOption(ErrorResponse)(cause)
    | Some(response) => Arr.flatten(Record.values(response.errors)) |> join(", ")
    | None => match HttpClientError.isHttpClientError(cause)
      | true => "Request failed. Please try again."
      | false => "Invalid response from server."

export readStoredToken = (): Option<SessionToken> =>
  Schema.decodeUnknownOption(SessionToken)(window.localStorage.getItem("jwtToken"))

export storeToken = (token: SessionToken): Void =>
  window.localStorage.setItem("jwtToken", token)

export clearStoredToken = (): Void =>
  window.localStorage.removeItem("jwtToken")

export elementById = (id: String): Option<HTMLElement> =>
  document.getElementById(id) |> fromNullishOr
