# frozen_string_literal: true

# One row per day and event of the letters to oneself: how many, never whose (docs/adr/0049-letters-to-yourself.md).
class LetterTally < ApplicationRecord
  EVENTS = %w[written confirmed changed deleted arrival reminder].freeze
  # Resend's free plan sends 100 emails a day, members' included. Counted apart, so that forms posted all morning
  # never hold a letter back.
  CONFIRMATIONS_PER_DAY = 8
  LETTERS_PER_DAY = 17
  INCREMENT = Arel.sql("count = letter_tallies.count + 1, updated_at = EXCLUDED.updated_at")

  def self.record(event)
    raise ArgumentError, "unknown letter event: #{event.inspect}" unless EVENTS.include?(event)

    upsert({ day: Date.current, event: event, count: 1 }, unique_by: %i[day event], on_duplicate: INCREMENT)
  end

  def self.confirmations_left_today = left_today(%w[written], CONFIRMATIONS_PER_DAY)

  def self.letters_left_today = left_today(%w[arrival reminder], LETTERS_PER_DAY)

  def self.left_today(events, limit) = [limit - where(day: Date.current, event: events).sum(:count), 0].max

  private_class_method :left_today
end
