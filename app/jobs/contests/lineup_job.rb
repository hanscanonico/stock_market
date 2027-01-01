# frozen_string_literal: true

module Contests
  # Queued by Arena::DailyJob, once the day's turns are done.
  class LineupJob < ApplicationJob
    queue_as :arena

    def perform
      LineupService.due(Arena::Snapshot.maximum(:date)).find_each { LineupService.call(it) }
    end
  end
end
