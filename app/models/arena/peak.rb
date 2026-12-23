# frozen_string_literal: true

module Arena
  # The highest close since a purchase, read off the bars each time and never saved: one that comes late or is
  # corrected then counts as it stands, for the live engine as for a replay. See docs/adr/0025-exit-limits.md.
  Peak = Data.define(:close, :on) do
    def self.at_purchase(position)
      new(close: position.entry_price, on: position.entry_priced_on || position.entry_date)
    end

    # +bars+ are the asset's, oldest first, from the day already covered: that one only serves to judge the next.
    def raised_by(bars, asset)
      closes = [nil, *bars].each_cons(2).filter_map do |prior, bar|
        bar.close if bar.date > on && Quotes.believable?(asset, bar, prior)
      end
      with(close: [close, *closes].max, on: [on, bars.last&.date].compact.max)
    end
  end
end
