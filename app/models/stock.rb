# frozen_string_literal: true

class Stock < ApplicationRecord
  has_many :stock_values, dependent: :destroy

  validates :symbol, presence: true, uniqueness: true
  validates :name, presence: true

  scope :sp500, -> { where(index: "S&P 500") }
end
