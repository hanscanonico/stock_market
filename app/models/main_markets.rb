# frozen_string_literal: true

# The markets people look for first, in the order the pages list them.
module MainMarkets
  # At most LiveQuotes::PriceList::MOST symbols, or the last ones would keep their daily close.
  GROUPS = {
    us_indexes: %w[^GSPC ^DJI ^IXIC ^RUT ^VIX],
    sectors: %w[XLB XLC XLE XLF XLI XLK XLP XLRE XLU XLV XLY],
    world: %w[^FTSE ^GDAXI ^FCHI ^STOXX50E ^N225 ^HSI ^GSPTSE],
    yields: %w[^IRX ^FVX ^TNX ^TYX],
    commodities: %w[GC=F SI=F HG=F CL=F NG=F],
    currencies: %w[EURUSD=X GBPUSD=X USDJPY=X],
    crypto: %w[BTC-USD ETH-USD]
  }.freeze
  SYMBOLS = GROUPS.values.flatten.freeze
end
