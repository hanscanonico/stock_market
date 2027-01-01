# frozen_string_literal: true

module Maintenance
  class RetentionJob < ApplicationJob
    queue_as :maintenance

    # Small batches keep each DELETE's locks short on the 1GB host.
    BATCH_SIZE = 1_000

    SYNC_RUN_RETENTION = 90.days
    EXPIRED_SYNC_RUNS = ->(cutoff) { AssetSyncRun.status_completed.where(created_at: ...cutoff) }

    Policy = Data.define(:period, :expired)

    POLICIES = {
      # Ages by created_at (when we resolved it), not event_created_at; see docs/adr/0004-stripe-webhook-ordering.md.
      "stripe_events" => Policy.new(period: 90.days, expired: ->(cutoff) { StripeEvent.where(created_at: ...cutoff) }),
      # A NULL processed_at never matches the range, so pending events are safe.
      "outbox_events" => Policy.new(period: 30.days, expired: lambda { |cutoff|
        OutboxEvent.where(processed_at: ...cutoff)
      }),
      # Must run before asset_sync_runs: the foreign key has no cascade.
      "asset_sync_attempts" => Policy.new(period: SYNC_RUN_RETENTION, expired: lambda { |cutoff|
        AssetSyncAttempt.where(run: EXPIRED_SYNC_RUNS.call(cutoff))
                        .or(AssetSyncAttempt.where(run: nil, created_at: ...cutoff))
      }),
      "asset_sync_runs" => Policy.new(period: SYNC_RUN_RETENTION, expired: EXPIRED_SYNC_RUNS),
      "screener_usages" => Policy.new(period: 7.days, expired: lambda { |cutoff|
        ScreenerUsage.where(scan_date: ...cutoff)
      }),
      "assistant_usages" => Policy.new(period: 90.days, expired: lambda { |cutoff|
        AssistantUsage.where(used_on: ...cutoff)
      }),
      "oauth_access_grants" => Policy.new(period: 1.day, expired: lambda { |cutoff|
        Doorkeeper::AccessGrant.where(created_at: ...cutoff)
      }),
      "oauth_access_tokens" => Policy.new(period: 90.days, expired: lambda { |cutoff|
        Doorkeeper::AccessToken.where(revoked_at: ...cutoff)
      }),
      "unconfirmed_cross_emails" => Policy.new(period: CrossEmail::UNCONFIRMED_LIFE, expired: lambda { |cutoff|
        CrossEmail.unconfirmed.where(created_at: ...cutoff)
      }),
      "cross_emails" => Policy.new(period: CrossEmail::CONFIRMED_LIFE, expired: lambda { |cutoff|
        CrossEmail.where(confirmed_at: ...cutoff)
      }),
      "cross_email_mailboxes" => Policy.new(period: CrossEmailMailbox::MEMORY, expired: lambda { |cutoff|
        CrossEmailMailbox.where(created_at: ...cutoff)
      }),
      # Must run after the tokens and grants: an assistant is kept while it has one, to connect again under its name.
      "oauth_applications" => Policy.new(period: 90.days, expired: lambda { |cutoff|
        Doorkeeper::Application.where(created_at: ...cutoff).where.missing(:access_tokens, :access_grants)
      }),
      "unconfirmed_letters" => Policy.new(period: Letter::UNCONFIRMED_LIFE, expired: lambda { |cutoff|
        Letter.unconfirmed.where(created_at: ...cutoff)
      }),
      "held_letters" => Policy.new(period: Letter::HELD_LIFE, expired: ->(cutoff) { Letter.where(held_at: ...cutoff) }),
      "letter_mailboxes" => Policy.new(period: LetterMailbox::MEMORY, expired: lambda { |cutoff|
        LetterMailbox.where(created_at: ...cutoff)
      }),
      # Their players go with them, through the foreign key.
      "contests" => Policy.new(period: Contest::KEPT_AFTER_END, expired: lambda { |cutoff|
        Contest.where(ends_on: ...cutoff.to_date)
      })
    }.freeze

    UNCONFIRMED_USER_RETENTION = 7.days

    def perform
      # One clock per sweep, or a run expiring between two policies keeps its attempts and fails the FK.
      now = Time.current
      deleted = POLICIES.transform_values { |policy| prune(policy, now) }
      deleted["unconfirmed_users"] = destroy_unconfirmed_users(now)
      Rails.logger.info("Retention sweep deleted #{deleted.map { |table, count| "#{table}=#{count}" }.join(' ')}")
    end

    private

    # destroy, not delete_all: dependents hang off User through callbacks, not cascading foreign keys.
    def destroy_unconfirmed_users(now)
      User.where(confirmed_at: nil, created_at: ...UNCONFIRMED_USER_RETENTION.before(now)).find_each.count(&:destroy)
    end

    def prune(policy, now)
      policy.expired.call(policy.period.before(now)).in_batches(of: BATCH_SIZE).delete_all
    end
  end
end
