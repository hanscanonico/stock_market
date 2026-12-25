# frozen_string_literal: true

module RecordDays
  # Stocks whose largest moves were checked one by one: in many others, the source left old splits uncorrected.
  Stock = Data.define(:symbol, :name, :from) do
    def self.find(symbol) = self::ALL.find { |stock| stock.symbol == symbol }

    def market = symbol.end_with?(".PA") ? "^FCHI" : "^GSPC"
    def new_york? = market == Markets::TradingDays::INDEX
    def market_name = new_york? ? "S&P 500" : "CAC 40"
  end

  # Before these dates, prices adjusted for splits are a few cents, too coarse for a change in tenths of a percent.
  # Those of BNP Paribas have jumps in the 1990s that no trading explains.
  Stock::PRECISE_FROM = {
    "BA" => Date.new(1980, 1, 2), "BNP.PA" => Date.new(2000, 1, 3), "DIS" => Date.new(1980, 1, 2),
    "NFLX" => Date.new(2003, 4, 1), "UNH" => Date.new(1990, 1, 2)
  }.freeze

  Stock::ALL = {
    "AAPL" => "Apple", "GOOGL" => "Alphabet (Google)", "AMZN" => "Amazon", "AMD" => "AMD", "BA" => "Boeing",
    "AVGO" => "Broadcom", "COIN" => "Coinbase", "COST" => "Costco", "DIS" => "Disney", "LLY" => "Eli Lilly",
    "INTC" => "Intel", "JPM" => "JPMorgan Chase", "META" => "Meta", "MU" => "Micron", "MSFT" => "Microsoft",
    "NFLX" => "Netflix", "NKE" => "Nike", "NVDA" => "Nvidia", "PLTR" => "Palantir", "HOOD" => "Robinhood",
    "SBUX" => "Starbucks", "MSTR" => "Strategy (MicroStrategy)", "SMCI" => "Super Micro Computer",
    "TSLA" => "Tesla", "UBER" => "Uber", "UNH" => "UnitedHealth", "V" => "Visa",
    "AIR.PA" => "Airbus", "BNP.PA" => "BNP Paribas", "RMS.PA" => "Hermès", "KER.PA" => "Kering",
    "OR.PA" => "L'Oréal", "MC.PA" => "LVMH", "SAN.PA" => "Sanofi", "GLE.PA" => "Société Générale",
    "TTE.PA" => "TotalEnergies"
  }.map { |symbol, name| Stock.new(symbol: symbol, name: name, from: Stock::PRECISE_FROM[symbol]) }.freeze
end
