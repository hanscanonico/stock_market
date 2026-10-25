# frozen_string_literal: true

# Runs on critical, whose dedicated pool survives a dead bulk pool.
class QueueLagWatchdogJob < ApplicationJob
  include HealthAlerting

  queue_as :critical

  DEFAULT_THRESHOLD = 1.hour
  # The nightly fan-out (~770 imports from 02:00) drained within 7 minutes all October 2026. Solid Queue claims
  # a worker's queues in listed order, so every lane after imports in config/queue.yml waits on it too.
  FAN_OUT_THRESHOLD = 2.hours
  THRESHOLDS = %w[imports maintenance default arena].index_with(FAN_OUT_THRESHOLD).freeze

  def perform
    lagging = oldest_ready_ages.select { |queue, age| age > THRESHOLDS.fetch(queue, DEFAULT_THRESHOLD) }.sort.to_h
    return if lagging.empty?

    alert("ready jobs stopped draining on #{lagging.keys.join(', ')}",
          extra: lagging.transform_values { |age| to_the_minute(age) })
  end

  private

  def oldest_ready_ages
    now = Time.current
    SolidQueue::ReadyExecution.group(:queue_name).minimum(:created_at).transform_values { |at| now - at }
  end

  def to_the_minute(age)
    ActiveSupport::Duration.build(age.to_i / 60 * 60).inspect
  end
end
