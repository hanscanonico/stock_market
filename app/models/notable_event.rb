# frozen_string_literal: true

# A day the markets gave a page of the site something to say, kept so that it is emailed once
# (docs/adr/0048-notable-events.md).
class NotableEvent < ApplicationRecord
  # The rarest first, the order of an email.
  KINDS = %w[bear_market correction cross record extreme_day streak arena_round period_end].freeze
  # A price corrected later can move an event by a few sessions: it stays the one already found. Not a best or
  # worst day, which a crash brings several times in a week.
  SAME_WITHIN = 10.days
  EXACT_DAY = %w[extreme_day].freeze

  validates :kind, inclusion: { in: KINDS }
  validates :subject, :variant, :occurred_on, presence: true

  scope :pending, -> { where(emailed_on: nil) }
  scope :rarest_first, -> { in_order_of(:kind, KINDS).order(:occurred_on, :subject, :variant) }

  def self.note(kind:, subject:, variant:, occurred_on:, facts: {})
    near = EXACT_DAY.include?(kind) ? occurred_on : (occurred_on - SAME_WITHIN)..(occurred_on + SAME_WITHIN)
    return if exists?(kind: kind, subject: subject, variant: variant, occurred_on: near)

    create!(kind: kind, subject: subject, variant: variant, occurred_on: occurred_on, facts: facts)
  rescue ActiveRecord::RecordNotUnique
    nil
  end
end
