# frozen_string_literal: true

# One row per day and choice: how many visitors answered the cookie banner, never who (docs/adr/0008-funnel-events.md).
class ConsentTally < ApplicationRecord
  CHOICES = %w[accepted refused].freeze
  INCREMENT = Arel.sql("count = consent_tallies.count + 1, updated_at = EXCLUDED.updated_at")

  scope :since, ->(day) { where(day: day..) }

  def self.record(choice)
    raise ArgumentError, "unknown consent choice: #{choice.inspect}" unless CHOICES.include?(choice)

    upsert({ day: Date.current, choice: choice, count: 1 }, unique_by: %i[day choice], on_duplicate: INCREMENT)
  end

  def self.split
    ConsentSplit.from(group(:choice).sum(:count))
  end

  def self.splits_by_day
    days = Hash.new { |hash, day| hash[day] = {} }
    group(:day, :choice).sum(:count).each { |(day, choice), count| days[day][choice] = count }
    days.transform_values { |counts| ConsentSplit.from(counts) }
  end
end
