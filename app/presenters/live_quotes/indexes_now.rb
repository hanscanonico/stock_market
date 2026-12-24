# frozen_string_literal: true

module LiveQuotes
  # Where some indexes stand now, above their history on daily closes.
  class IndexesNow
    MOST = 4

    Level = Data.define(:live, :record) do
      delegate :asset, to: :live

      # In %, negative below the record.
      def from_record = ((live.price.to_f / record.close) - 1) * 100
    end

    def initialize(symbols)
      @list = PriceList.new(Asset.where(symbol: symbols.first(MOST)))
    end

    delegate :symbols, :stale_symbols, :next_update, to: :@list

    def level_of(symbol) = levels(@list.prices.select { |live| live.asset.symbol == symbol }).first
    def known_levels = levels(@list.known_prices)

    private

    def levels(prices)
      prices.filter_map do |live|
        record = Assets::RecordCloseService.call(asset: live.asset)
        Level.new(live: live, record: record) if record && live.price
      end
    end
  end
end
