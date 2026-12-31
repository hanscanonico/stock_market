# frozen_string_literal: true

# One row per day and event of the letters to oneself: how many, never whose (docs/adr/0049-letters-to-yourself.md).
class LetterTally < ApplicationRecord
  EVENTS = %w[written confirmed changed deleted arrival reminder].freeze
  MAILING_EVENTS = %w[written arrival reminder].freeze
  # Resend's free plan sends 100 emails a day, those to members and the emails at a cross included.
  MAIL_PER_DAY = 25
  INCREMENT = Arel.sql("count = letter_tallies.count + 1, updated_at = EXCLUDED.updated_at")

  def self.record(event)
    raise ArgumentError, "unknown letter event: #{event.inspect}" unless EVENTS.include?(event)

    upsert({ day: Date.current, event: event, count: 1 }, unique_by: %i[day event], on_duplicate: INCREMENT)
  end

  def self.mail_left_today = [MAIL_PER_DAY - where(day: Date.current, event: MAILING_EVENTS).sum(:count), 0].max
end
