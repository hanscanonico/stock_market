# frozen_string_literal: true

module Arena
  # A deploy at the wrong moment stops the daily run or skips it (docs/adr/0012-nightly-sync-schedule.md): a day
  # some agent has no value for is run again. Deactivated agents have no turns and never settle their last round.
  class HealthCheckJob < ApplicationJob
    include HealthAlerting

    queue_as :maintenance

    def perform
      today = UniverseService.newest_price_date
      return if today.nil?

      stuck = Arena::Round.status_open
                          .joins(:agent).merge(Arena::Agent.active)
                          .where(ends_on: ...today).count
      alert("#{stuck} rounds still open past ends_on") if stuck.positive?
      run_again(today)
    end

    private

    def run_again(today)
      valued = Arena::Round.status_open.joins(:snapshots).where(arena_snapshots: { date: today })
      missed = Arena::Agent.active.where.not(id: valued.select(:arena_agent_id))
                           .count { |agent| agent.current_round || agent.strategy.ready_on?(today) }
      return if missed.zero?

      alert("#{missed} agents have no value for #{today}, running the day again")
      Arena::DailyJob.perform_later
    end
  end
end
