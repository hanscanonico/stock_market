# frozen_string_literal: true

module Arena
  # The seam between the Claude API and the engine: written before the round lock, read by
  # Arena::Strategies::Claude under it. See docs/adr/0005-claude-arena-decisions.md.
  class Decision < ApplicationRecord
    STATUSES = %w[succeeded failed].freeze

    belongs_to :agent, class_name: "Arena::Agent", foreign_key: :arena_agent_id, inverse_of: :decisions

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

    def pick_asset_ids
      picks.pluck("asset_id")
    end
  end
end
