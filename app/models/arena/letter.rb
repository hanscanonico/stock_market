# frozen_string_literal: true

module Arena
  # A Claude model's letter on a monthly round it played (docs/adr/0054-what-decided-a-round.md): the site's sentences
  # come from +facts+, the model's own words from the four text columns. Its row is made before the first request.
  class Letter < ApplicationRecord
    STATUSES = %w[writing waiting published failed].freeze
    PASSAGES = %w[reasons mistakes].freeze
    # Months that ended before the letters began have none.
    FIRST_ENDS_ON = Date.new(2026, 12, 31)
    RETRY_DAYS = 4
    STUCK_AFTER = 1.hour

    belongs_to :round, class_name: "Arena::Round", foreign_key: :arena_round_id, inverse_of: false

    enum :status, STATUSES.index_with { |s| s }, prefix: true

    validates :model, :status, presence: true
    validates :arena_round_id, uniqueness: true
    validates :reasons_en, :reasons_fr, :mistakes_en, :mistakes_fr, presence: true, if: :status_published?

    # The rounds still to write: none asked for yet, or one a passing outage left waiting.
    def self.due
      Round.status_settled.where(horizon: "month", ends_on: FIRST_ENDS_ON..).where.not(rank: nil)
           .where.not(id: where.not(status: "waiting").select(:arena_round_id))
           .joins(:agent).merge(Agent.where(user_id: nil, strategy_key: StrategyRegistry.claude_keys))
    end

    # A row left "writing" by a run that died: taken back if nothing was billed, else given up.
    def self.stuck
      status_writing.where(requests: 0).or(status_writing.where(updated_at: ...STUCK_AFTER.ago))
    end

    def self.expired = status_waiting.where(created_at: ...RETRY_DAYS.days.ago)

    scope :of_month, ->(ends_on) { joins(:round).where(arena_rounds: { horizon: "month", ends_on: ends_on }) }

    def self.months = joins(:round).group("arena_rounds.ends_on").maximum(:updated_at).transform_values(&:to_date)

    def self.month_param(ends_on) = ends_on.strftime("%Y-%m")

    def billed? = input_tokens.positive? || output_tokens.positive?

    def words(passage) = public_send("#{passage}_#{I18n.locale == :fr ? 'fr' : 'en'}")
  end
end
