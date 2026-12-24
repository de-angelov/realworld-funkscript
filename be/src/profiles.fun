// Public profiles and follow relationships.
import { Effect } from "effect"
import { Database, DatabaseLive } from "./database.fun"
import { UserId, ProfileRecord } from "./domain.fun"
import { AppError, NotFound } from "./errors.fun"

fromRow = (username: String, bio: String, image: String, following: Number): ProfileRecord => ({
  username
  bio
  image
  following: following #! 0
})

export service Profiles = {
  get: (username: String, viewerId: Number) => Effect<ProfileRecord, AppError>
  follow: (username: String, viewerId: UserId) => Effect<ProfileRecord, AppError>
  unfollow: (username: String, viewerId: UserId) => Effect<ProfileRecord, AppError>
}

export ProfilesLive =
  Profiles {
    effect {
      database <- Database

      loadProfile = (username: String, viewerId: Number) =>
        effect {
          found <- database.findProfileByUsername(username, viewerId)
          => profile <- match found
            | None => Effect.fail(NotFound({ resource: "profile" }))
            | Some(row) => Effect.sync(() => fromRow(row.username, row.bio, row.image, row.following))
        }

      loadTargetId = (username: String, viewerId: UserId) =>
        effect {
          found <- database.findProfileByUsername(username, viewerId)
          => target <- match found
            | None => Effect.fail(NotFound({ resource: "profile" }))
            | Some(row) => Effect.succeed(row)
        }

      => {
        get: (username, viewerId) => loadProfile(username, viewerId)
        follow: (username, viewerId) =>
          effect {
            target <- loadTargetId(username, viewerId)
            _ <- database.followUser(viewerId, target.id)
            => fromRow(target.username, target.bio, target.image, 1)
          }

        unfollow: (username, viewerId) =>
          effect {
            target <- loadTargetId(username, viewerId)
            _ <- database.unfollowUser(viewerId, target.id)
            => fromRow(target.username, target.bio, target.image, 0)
          }
      }
    }
  }
  |> provide(DatabaseLive)
