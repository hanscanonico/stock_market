# frozen_string_literal: true

# Works out the mix that fell as much for the tests stored before (docs/adr/0062-a-mix-that-fell-as-much.md), once the
# deploy is over: the app still running would not know the job.
class QueueArenaSameFall < ActiveRecord::Migration[8.1]
  FIRST_WAIT = 15.minutes

  def up
    Arena::SameFallJob.set(wait: FIRST_WAIT).perform_later if Rails.env.production?
  end

  def down; end
end
