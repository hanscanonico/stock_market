# frozen_string_literal: true

# The level of a consumer price index in one month, as its statistics office published it, or none if it never did
# (ADR 0052).
class ConsumerPrice < ApplicationRecord
  validates :series_id, :month, presence: true
  validates :level, numericality: { greater_than: 0 }, allow_nil: true
  validates :month, uniqueness: { scope: :series_id }
end
