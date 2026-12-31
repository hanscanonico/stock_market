# frozen_string_literal: true

# Gives the finished rounds their monkeys (docs/adr/0046-arena-monkeys.md) once the deploy is over: the app still
# running would not know the job.
class QueueArenaMonkeys < ActiveRecord::Migration[8.1]
  FIRST_WAIT = 15.minutes

  def up
    Arena::MonkeysJob.set(wait: FIRST_WAIT).perform_later if Rails.env.production?
  end

  def down; end
end
