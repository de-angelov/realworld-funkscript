// Browser fetch and localStorage helpers for the Conduit SPA.
import { Effect } from "effect"

export schema ApiResult = {
  ok: Boolean
  status: Number
  body: String
}

export toJson = (value: Unknown): String => ts { JSON.stringify(value) }

export encodePart = (value: String): String => ts { encodeURIComponent(value) }

export request = (method: String, path: String, token: String, bodyJson: String): Effect<ApiResult> =>
  effect {
    headers =
      match token
        | "" => { "Content-Type": "application/json" }
        | token => {
          "Content-Type": "application/json"
          "Authorization": "Token {token}"
        }
    options =
      match bodyJson
        | "" => { method: method, headers: headers }
        | body => {
          method: method
          headers: headers
          body: body
        }
    response <- js fetch(path, options)
    body <- js response.text()
    => {
      ok: response.status >= 200 and response.status < 300
      status: response.status
      body
    }
  }
  |> catch
    | JsInteropError => Effect.succeed({
      ok: false
      status: 0
      body: ""
    })

export readStoredToken = (): String =>
  window.localStorage.getItem("jwtToken") |> fromNullishOrElse("")

export storeToken = (token: String): Void =>
  window.localStorage.setItem("jwtToken", token)

export clearStoredToken = (): Void =>
  window.localStorage.removeItem("jwtToken")

export storeTokenIfPresent = (token: String): Void =>
  match token
    | "" => Void
    | present => storeToken(present)

export elementById = (id: String): Option<HTMLElement> =>
  document.getElementById(id) |> fromNullishOr
