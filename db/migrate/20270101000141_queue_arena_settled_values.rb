# frozen_string_literal: true

# Values the holdings of rounds settled before settlement saved them (docs/adr/0054-what-decided-a-round.md), once the
# deploy is over: the app still running would not know the job.
class QueueArenaSettledValues < ActiveRecord::Migration[8.1]
  FIRST_WAIT = 15.minutes

  def up
    Arena::SettledValuesJob.set(wait: FIRST_WAIT).perform_later if Rails.env.production?
  end

  def down; end
end
