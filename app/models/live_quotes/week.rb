# frozen_string_literal: true

module LiveQuotes
  # An asset's prices every 15 minutes over its last five days of trading, as [seconds, price]. There are none if the
  # source doesn't know the asset.
  Week = Data.define(:symbol, :points, :fetched_at) do
    def fresh?(now) = fetched_at > now - Week::FRESH_FOR
  end

  Week::FRESH_FOR = 15.minutes
end
