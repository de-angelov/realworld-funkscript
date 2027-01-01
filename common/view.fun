// Shared view and input formatting helpers used by both SSR and SPA frontends.

export schema FeedTab =
  | GlobalFeed
  | FollowingFeed
  | TagFeed

export schema EmptyFeedMode =
  | FollowingEmpty
  | DefaultEmpty

export avatarSrc = (image: String): String =>
  absolute = (image |> startsWith("http://")) or (image |> startsWith("https://"))
  local = image |> startsWith("/")
  => match absolute or local
    | true => image
    | false => "/default-avatar.svg"

export favoriteLabel = (favorited: Boolean, label: String): String =>
  match favorited
    | true => "Unfavorite {label}"
    | false => "Favorite {label}"

export parseTags = (raw: String): Array<String> =>
  raw
  |> split(/[,\s]+/)
  |> map((tag) => tag |> trim)
  |> filter((tag) => tag #! "")
