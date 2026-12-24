// Public profiles and follow relationships.
import { UserId } from "../../common/ids.fun"
import { Effect, Option } from "effect"
import { Database, DatabaseLive } from "./database.fun"
import { ProfileRecord } from "./domain.fun"
import { requireResource, AppError } from "./errors.fun"

fromRow = (username: String, bio: String, image: String, following: Number): ProfileRecord => ({
  username
  bio
  image
  following: following #! 0
})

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
          |> map((row) => fromRow(row.username, row.bio, row.image, row.following))
        follow: (username, viewerId) =>
          effect {
            target <- requireProfile(username, Option.some(viewerId))
            _ <- database.followUser(viewerId, target.id)
            => fromRow(target.username, target.bio, target.image, 1)
          }

        unfollow: (username, viewerId) =>
          effect {
            target <- requireProfile(username, Option.some(viewerId))
            _ <- database.unfollowUser(viewerId, target.id)
            => fromRow(target.username, target.bio, target.image, 0)
          }
      }
    }
  }
  |> provide(DatabaseLive)
