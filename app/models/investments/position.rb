# frozen_string_literal: true

module Investments
  # Shares bought for an amount in all, valued at one price.
  Position = Data.define(:invested, :shares, :price) do
    def figures
      { total_invested: invested, final_value: value, gain_loss: gain, gain_loss_percent: gain_percent }
    end

    private

    def value = (shares * price).round(2)
    def gain = (value - invested).round(2)
    def gain_percent = ((gain / invested) * 100).round(2)
  end
end
