import { Effect, Option, Record, Schema } from "effect"
import { FetchHttpClient, HttpClientError } from "effect/http"
import { HttpApiClient } from "effect/http-api"
import { ConduitApi } from "../../../common/http.fun"
import { ErrorResponse, SessionToken } from "../../../common/contract.fun"

export makeClient =
  HttpApiClient.make(ConduitApi)
  |> provide(FetchHttpClient.layer)
  |> map((client) => client.conduit)

export schema ConduitClient = Effect.Success<typeof makeClient>

export callApi = <A, E, Ok, Fail>(run: (api: ConduitClient) => Effect<A, E>, onSuccess: (response: A) => Ok, onFailure: (message: String) => Fail): Effect<Ok | Fail> =>
  effect {
    api <- makeClient
    outcome <- run(api) |> result
    => match outcome
      | Success({ success }) => onSuccess(success)
      | Failure({ failure }) => onFailure(errorMessage(failure))
  }

export memberHeaders = (token: SessionToken) => ({ authorization: "Token {token}" })

export viewerHeaders = (token: Option<SessionToken>) =>
  match token
    | Some(value) => memberHeaders(value)
    | None => {}

export errorMessage = (cause: Unknown): String =>
  match Schema.decodeUnknownOption(ErrorResponse)(cause)
    | Some(response) => Record.values(response.errors) |> flatten |> join(", ")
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
