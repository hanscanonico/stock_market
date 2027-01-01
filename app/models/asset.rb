# frozen_string_literal: true

class Asset < ApplicationRecord
  include SymbolsNames
  include Assets::MostTraded
  include Assets::Searchable
  include Retirable

  CATEGORIES = %w[stock crypto index foreign_exchange commodity interest_rate etf].freeze
  STALE_AFTER_DAYS = 10
  WEEKEND_TRADED_CATEGORIES = %w[crypto].freeze
  VOLATILITY_INDEX = "^VIX"

  NAMES_MODULES = {
    stock: SymbolsNames::StockNames,
    index: SymbolsNames::IndexNames,
    foreign_exchange: SymbolsNames::ForeignExchangeNames,
    crypto: SymbolsNames::CryptoNames,
    commodity: SymbolsNames::CommodityNames,
    interest_rate: SymbolsNames::InterestRateNames,
    etf: SymbolsNames::EtfNames
  }.freeze

  delegated_type :assetable,
                 types: %w[Assets::Stock Assets::Crypto Assets::Index Assets::ForeignExchange
                           Assets::Commodity Assets::InterestRate Assets::Etf],
                 dependent: :destroy

  has_many :asset_values, class_name: "Assets::Value", dependent: :destroy
  has_one :latest_asset_value, -> { order(date: :desc) },
          class_name: "Assets::Value", dependent: false, inverse_of: :asset
  has_many :asset_descriptions, dependent: :destroy
  has_many :price_alerts, dependent: :destroy
  has_many :cross_emails, dependent: :delete_all
  has_many :asset_peers, dependent: :delete_all

  validates :symbol, presence: true, uniqueness: true
  validates :name, presence: true

  scope :by_type, ->(types) { where(assetable_type: Array(types).map { "Assets::#{it.to_s.classify}" }) }
  scope :in_category, ->(category) { category.present? && category.to_s != "all" ? by_type(category) : all }
  scope :excluding_symbol, ->(symbol) { symbol.present? ? where.not(symbol: symbol) : all }
  # The values of the others are measures: a yield or a volatility is not a price to buy at.
  scope :buyable, -> { where.not(assetable_type: "Assets::InterestRate").where.not(symbol: VOLATILITY_INDEX) }
  scope :recently_priced, -> { where(current_price_date: stale_cutoff..) }
  scope :stale, -> { where(current_price_date: ...stale_cutoff) }
  # An asset that has left the category lists in config/symbols/ keeps its page but is no longer synced.
  scope :tracked, -> { where(symbol: all_symbols_by_category.values.flatten) }
  # What an Arena rule may read without trading it.
  scope :watchable, -> { where(asset_values_count: 2..).still_quoted }

  def category
    assetable_type.demodulize.underscore
  end

  def processed_name
    custom_name.presence || self.class.translated_name(symbol) || name
  end

  def recently_priced? = current_price_date.present? && current_price_date >= self.class.stale_cutoff

  # What one price of a commodity is for.
  def unit = SymbolsNames::CommodityNames::NAMES.dig(symbol, :unit)

  def name_sort_key = self.class.fold_name(processed_name)

  # NVDA and NVIDIA Corporation, but LVMH and MC.PA, Bitcoin and BTC-USD: what people call it comes first.
  def common_name = known_by_ticker? ? symbol : processed_name
  def other_name = known_by_ticker? ? processed_name : symbol
  def known_by_ticker? = category == "etf" || (category == "stock" && self.class.us_ticker?(symbol))

  # For a sentence, with the article that some need: Apple, the S&P 500 (SPY), gold.
  def name_in_text = self.class.name_in_text(symbol) || common_name

  def currency_or_usd
    currency.presence || "USD"
  end

  def description_for(locale)
    asset_descriptions.find_by(locale: locale.to_s)
  end

  def refresh_price_cache!
    latest, prior = asset_values.recent.first(2)
    update(
      current_price: latest&.close,
      current_price_date: latest&.date,
      daily_change_percent: latest&.change_percent_since(prior)
    )
  end

  def rate? = category == "interest_rate"
  def traded_by_ticker? = %w[stock etf].include?(category)

  # Nil for what pays none, and :unknown where nothing says.
  def dividends_in_returns
    return :reinvested if traded_by_ticker?

    SymbolsNames::IndexNames::NAMES.dig(symbol, :dividends)&.to_sym || :left_out if category == "index"
  end

  def leaves_out_dividends? = dividends_in_returns == :left_out

  def traded_on_an_exchange? = traded_by_ticker? || category == "index"

  # Whether the source's day is the one of our closes, which end at other hours for currencies and futures.
  def day_is_session? = traded_on_an_exchange? || category == "crypto"

  # A rate moves in points: from 4.98% to 5.01% is +0.03 point, not +0.6%.
  def daily_change
    return daily_change_percent unless rate?

    latest, prior = asset_values.recent.limit(2).pluck(:close)
    (latest - prior).round(2) if prior
  end

  def to_param
    symbol
  end

  # Nil for never-synced assets: with no invalidation signal, callers skip caching (see CachedRead).
  def cache_fingerprint
    return if last_synced_at.blank?

    "#{id}-#{last_synced_at.to_i}"
  end

  class << self
    def stale_cutoff(on: Date.current)
      on - STALE_AFTER_DAYS
    end

    # Not saved: what the lists in config/symbols say is enough to name the asset of a symbol kept in settings.
    def named(symbol)
      new(symbol: symbol, name: names_data_for_symbol(symbol)&.fetch(:name) || symbol,
          assetable_type: "Assets::#{category_for_symbol(symbol).classify}")
    end

    # Yahoo adds a suffix to the codes of the other exchanges, and writes BRK.B as BRK-B.
    def us_ticker?(symbol) = symbol.exclude?(".")

    # From the calendar alone: a market holiday makes a few assets look behind, at one request each.
    def last_session_date(category, on: Date.current)
      WEEKEND_TRADED_CATEGORIES.include?(category.to_s) ? on.yesterday : on.prev_weekday
    end

    def behind_last_session(on: Date.current)
      CATEGORIES.map { |category| by_type(category).where(current_price_date: ...last_session_date(category, on: on)) }
                .reduce(:or)
    end

    # One index probe per asset; last_synced_at is no substitute, it moves on days that bring no new bar.
    def newest_bar_dates_by_symbol
      newest_bar_date = "(SELECT date FROM asset_values WHERE asset_id = assets.id ORDER BY date DESC LIMIT 1)"
      pluck(:symbol, Arel.sql(newest_bar_date)).to_h
    end

    # From the price cache rather than a scan of asset_values, which has no index on date.
    def newest_price_date
      maximum(:current_price_date)
    end

    # PostgreSQL text can't hold a null byte: the query would raise instead of finding nothing.
    def find_by_symbol(sym)
      find_by(symbol: sym) unless sym.to_s.include?("\0")
    end

    # "aapl", "BRK.B", "VIX" or "EURUSD" for AAPL, BRK-B, ^VIX and EURUSD=X. Coins need their -USD: many share
    # their letters with a stock, such as COMP or LINK.
    def spelled_otherwise(sym)
      symbol = sym.to_s.upcase(:ascii)
      spellings = [symbol, symbol.tr(".", "-"), "^#{symbol}", "#{symbol}=X"].uniq - [sym]
      spellings.lazy.filter_map { |spelling| find_by_symbol(SymbolsNames::Successors.current(spelling)) }.first
    end

    def in_symbol_order(symbols)
      where(symbol: symbols).index_by(&:symbol).values_at(*symbols).compact
    end

    def in_name_order
      all.sort_by(&:name_sort_key)
    end

    def find_by_symbol!(sym)
      find_by_symbol(sym) || raise(ActiveRecord::RecordNotFound, "Couldn't find Asset with symbol #{sym.inspect}")
    end

    def model_class_for_category(category)
      "Assets::#{category.to_s.classify}".constantize if CATEGORIES.include?(category.to_s)
    end

    def all_defined_symbols
      result = []

      all_symbols_by_category.each do |category, symbols|
        names_module = NAMES_MODULES.fetch(category)
        symbols.each do |symbol|
          data = names_module::NAMES[symbol]
          result << {
            symbol: symbol,
            name: data[:name],
            category: category.to_s
          }
        end
      end

      result.sort_by { |s| s[:symbol] }
    end
  end
end
