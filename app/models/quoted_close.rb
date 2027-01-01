# frozen_string_literal: true

# A stored close at the price of its day: later dividends and splits rescaled it (ADR 0009).
module QuotedClose
  # +bars+: [day, close, dividend, split], newest first. Nil without a bar up to +on+.
  def self.on(bars, on)
    undone = split = 1.0
    paid = 0
    bars.each do |day, close, dividend, stock_split|
      undone *= 1 + (paid / (close * undone)) if paid.positive?
      return close * undone * split if day <= on

      paid = dividend.to_f
      split *= stock_split.to_f if stock_split.to_f.positive?
    end
    nil
  end
end
