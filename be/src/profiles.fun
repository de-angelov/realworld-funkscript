// Public profiles and follow relationships.
import { UserId } from "../../common/ids.fun"
import { Option } from "effect"
import { Database, DatabaseLive } from "./database.fun"
import { ProfileRecord, profileFromRow } from "./domain.fun"
import { requireResource, AppError } from "./errors.fun"

export service Profiles = {
  get: (username: String, viewerId: Option<UserId>) => Effect<ProfileRecord, AppError>
  follow: (username: String, viewerId: UserId) => Effect<ProfileRecord, AppError>
  unfollow: (username: String, viewerId: UserId) => Effect<ProfileRecord, AppError>
}

export ProfilesLive =
  Profiles {
    effect {
      database <- Database

      requireProfile = (username: String, viewerId: Option<UserId>) =>
        effect {
          found <- database.findProfileByUsername(username, viewerId)
          => row <- found |> requireResource("profile")
        }

      => {
        get: (username, viewerId) =>
          requireProfile(username, viewerId)
          |> map((row) => profileFromRow(row.username, row.bio, row.image, row.following))
        follow: (username, viewerId) =>
          effect {
            target <- requireProfile(username, Option.some(viewerId))
            _ <- database.followUser(viewerId, target.id)
            => profileFromRow(target.username, target.bio, target.image, 1)
          }

        unfollow: (username, viewerId) =>
          effect {
            target <- requireProfile(username, Option.some(viewerId))
            _ <- database.unfollowUser(viewerId, target.id)
            => profileFromRow(target.username, target.bio, target.image, 0)
          }
      }
    }
  }
  |> provide(DatabaseLive)
