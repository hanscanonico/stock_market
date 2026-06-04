# frozen_string_literal: true

module Arena
  # Daily USD-normalized total value of a round's basket, for equity curves.
  class Snapshot < ApplicationRecord
    belongs_to :round, class_name: "Arena::Round", foreign_key: :arena_round_id, inverse_of: :snapshots

    validates :date, :total_value, presence: true
  end
end
