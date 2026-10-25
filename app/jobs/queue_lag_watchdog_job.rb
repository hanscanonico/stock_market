# frozen_string_literal: true

# Alerts when a lane stops draining (July–Sept 2026: the bulk lanes sat unserved for 8 weeks, unnoticed).
# Runs on critical, whose dedicated pool survives a dead bulk pool.
class QueueLagWatchdogJob < ApplicationJob
  include HealthAlerting

  queue_as :critical

  DEFAULT_THRESHOLD = 1.hour
  # The nightly fan-out queues ~770 imports from 02:00 behind two bulk threads; it must drain inside this.
  THRESHOLDS = { "imports" => 4.hours }.freeze

  def perform
    lagging = oldest_ready_ages.select { |queue, age| age > THRESHOLDS.fetch(queue, DEFAULT_THRESHOLD) }.sort.to_h
    return if lagging.empty?

    alert("ready jobs stopped draining on #{lagging.keys.join(', ')}",
          extra: lagging.transform_values { |age| in_minutes(age) })
  end

  private

  def oldest_ready_ages
    now = Time.current
    SolidQueue::ReadyExecution.group(:queue_name).minimum(:created_at).transform_values { |at| now - at }
  end

  def in_minutes(age)
    ActiveSupport::Duration.build(age.to_i / 60 * 60).inspect
  end
end
