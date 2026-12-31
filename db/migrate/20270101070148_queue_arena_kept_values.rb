# frozen_string_literal: true

# Values the first purchases of the rounds settled before (docs/adr/0061-first-purchases-kept.md), once the deploy is
# over: the app still running would not know the job.
class QueueArenaKeptValues < ActiveRecord::Migration[8.1]
  FIRST_WAIT = 15.minutes

  def up
    Arena::KeptValuesJob.set(wait: FIRST_WAIT).perform_later if Rails.env.production?
  end

  def down; end
end
