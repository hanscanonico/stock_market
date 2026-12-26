# frozen_string_literal: true

# What a user's AI assistants asked in a day, on either plan (ADR 0035).
class AssistantUsage < ApplicationRecord
  belongs_to :user

  def self.today(user) = find_by(user: user, used_on: Date.current)&.calls.to_i

  # Counts one more call of today. False if the user has none left, also for calls made at once.
  def self.spend(user)
    today = find_or_create_by!(user: user, used_on: Date.current)
    today.with_lock do
      next false unless Entitlement.within_limit?(Entitlement.daily_assistant_call_limit(user), today.calls)

      today.update!(calls: today.calls + 1)
    end
  end
end
