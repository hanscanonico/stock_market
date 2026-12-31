# frozen_string_literal: true

# The level of a consumer price index in one month, as its statistics office published it (ADR 0052).
class ConsumerPrice < ApplicationRecord
  validates :series_id, :month, :level, presence: true
  validates :level, numericality: { greater_than: 0 }
  validates :month, uniqueness: { scope: :series_id }
end
