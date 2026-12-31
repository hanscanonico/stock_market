# frozen_string_literal: true

module Arena
  # What an agent should hold, best first, decided before the round lock and read by its strategy under it: by a
  # Claude +model+ (docs/adr/0005) or by the assistant that its owner connected under that name (docs/adr/0036).
  class Decision < ApplicationRecord
    STATUSES = %w[succeeded failed].freeze

    belongs_to :agent, class_name: "Arena::Agent", foreign_key: :arena_agent_id, inverse_of: :decisions
    has_many :offers, class_name: "Arena::Offer", foreign_key: :arena_decision_id, inverse_of: :decision,
                      dependent: :delete_all

    enum :status, STATUSES.index_with { |s| s }, prefix: true

    validates :as_of, :model, :status, presence: true
    validates :as_of, uniqueness: { scope: :arena_agent_id }

    scope :newest_first, -> { order(as_of: :desc, id: :desc) }

    # { round => the model that opened it }, for rounds of one agent. A model that never answered opened nothing, so
    # that one which can't be reached doesn't keep a round.
    def self.models_of(rounds)
      answers = status_succeeded.order(:as_of).pluck(:as_of, :model)
      rounds.index_with { |round| answers.find { |as_of, _| round.days.cover?(as_of) }&.last }.compact
    end

    # Picks sent by an assistant stand until it sends others.
    def self.in_effect_on(date) = status_succeeded.where(as_of: ..date).newest_first.first

    # Whether a pick has had a close since then. Without picks there is nothing to wait for.
    def tradeable_by?(date) = picks.empty? || Assets::Value.exists?(asset_id: pick_asset_ids, date: as_of..date)

    # For anyone but its agent's owner.
    def without_words
      readonly!
      assign_attributes(model: nil, rationale: nil, picks: picks.map { |pick| pick.slice("symbol", "asset_id") })
      self
    end

    def pick_asset_ids
      picks.pluck("asset_id")
    end
  end
end
