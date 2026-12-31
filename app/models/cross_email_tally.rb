# frozen_string_literal: true

# One row per day and event of the emails at the next cross: how many, never who (ADR 0047).
class CrossEmailTally < ApplicationRecord
  EVENTS = %w[requested confirmed stopped sent renewed].freeze
  # Resend's free plan sends 100 emails a day, members' emails included: this feature takes 45 of them, and the
  # confirmations can't eat into what the emails at a cross need.
  CONFIRMATIONS_PER_DAY = 15
  CROSSES_PER_DAY = 30
  INCREMENT = Arel.sql("count = cross_email_tallies.count + 1, updated_at = EXCLUDED.updated_at")

  scope :since, ->(day) { where(day: day..) }

  def self.record(event)
    raise ArgumentError, "unknown cross email event: #{event.inspect}" unless EVENTS.include?(event)

    upsert({ day: Date.current, event: event, count: 1 }, unique_by: %i[day event], on_duplicate: INCREMENT)
  end

  def self.confirmations_left_today = left_today("requested", CONFIRMATIONS_PER_DAY)

  def self.crosses_left_today = left_today("sent", CROSSES_PER_DAY)

  def self.left_today(event, limit) = [limit - where(day: Date.current, event: event).sum(:count), 0].max

  def self.by_day
    days = Hash.new { |hash, day| hash[day] = EVENTS.index_with(0) }
    group(:day, :event).sum(:count).each { |(day, event), count| days[day][event] = count }
    days.sort.reverse.to_h
  end

  private_class_method :left_today
end
