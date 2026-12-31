# frozen_string_literal: true

module Arena
  # A name that a decision was offered and didn't hold yet, with the house analysts that offered it by registry key,
  # and whether the decision ranked it among the first top_n. See docs/adr/0055-arena-offers.md.
  class Offer < ApplicationRecord
    belongs_to :decision, class_name: "Arena::Decision", foreign_key: :arena_decision_id, inverse_of: :offers
    belongs_to :asset

    validates :asset_id, uniqueness: { scope: :arena_decision_id }
    validates :chosen, inclusion: { in: [true, false] }
  end
end
