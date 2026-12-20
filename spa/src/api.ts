import { Effect } from "effect";

export interface ApiResult {
  readonly ok: boolean;
  readonly status: number;
  readonly body: string;
}

export const request = (
  method: string,
  path: string,
  token = "",
  payload?: unknown
): Effect.Effect<ApiResult> =>
  Effect.tryPromise({
    try: async () => {
      const headers: Record<string, string> = { "Content-Type": "application/json" };
      if (token !== "") headers.Authorization = `Token ${token}`;
      const init: RequestInit = { method, headers };
      if (payload !== undefined) init.body = JSON.stringify(payload);
      const response = await fetch(path, init);
      const body = await response.text();
      return { ok: response.ok, status: response.status, body };
    },
    catch: (error) => error
  }).pipe(
    Effect.match({
      onFailure: (): ApiResult => ({ ok: false, status: 0, body: "" }),
      onSuccess: (result) => result
    })
  );

export const readStoredToken = (): string => {
  try {
    return window.localStorage.getItem("jwtToken") ?? "";
  } catch {
    return "";
  }
};

export const storeToken = (token: string): void => {
  try {
    if (token === "") window.localStorage.removeItem("jwtToken");
    else window.localStorage.setItem("jwtToken", token);
  } catch {
    // Storage may be unavailable; the in-memory session still works.
  }
};
