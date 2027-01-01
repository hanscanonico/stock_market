# frozen_string_literal: true

module Arena
  # One replay of an agent's rules over a past window (docs/adr/0013-arena-backtest-engine.md), viewable by
  # anyone holding its token. A finished run is never recomputed: it keeps the prices it saw (data_through).
  class Backtest < ApplicationRecord
    include LevelWithHolding
    include Ruled

    STATUSES = %w[queued running succeeded failed].freeze
    HORIZONS = Agent::ALL_HORIZONS
    SERIES = %w[equity benchmark even_split untouched late_starts].freeze
    # A worker killed mid-run (deploy, OOM) leaves its row running: past this, it no longer blocks its owner.
    STALLED_AFTER = 3.hours
    MIN_CLOSED_TRADES = 5 # for a win rate and averages
    LONGEST_NAME = 80
    LAST_TRADE_SQL = <<~SQL.squish
      (SELECT traded.trades -> -1 FROM arena_backtest_rounds traded
       WHERE traded.arena_backtest_id = arena_backtests.id AND jsonb_array_length(traded.trades) > 0
       ORDER BY traded.position DESC LIMIT 1) AS last_trade
    SQL

    belongs_to :user, optional: true # an example has none
    belongs_to :origin, class_name: "Arena::Backtest", optional: true # the test this one was changed from
    belongs_to :kept_for, class_name: "Arena::Backtest", optional: true # the test whose kept years this one shows
    has_many :rounds, -> { order(:position) }, class_name: "Arena::BacktestRound", foreign_key: :arena_backtest_id,
                                               inverse_of: :backtest, dependent: :delete_all
    has_one :settings_check, class_name: "Arena::SettingsCheck", foreign_key: :arena_backtest_id,
                             inverse_of: :backtest, dependent: :delete

    has_secure_token :token, length: 24
    enum :status, STATUSES.index_with { |status| status }, prefix: true

    scope :in_progress, lambda {
      where(status: %w[queued running])
        .where("COALESCE(arena_backtests.started_at, arena_backtests.created_at) >= ?", STALLED_AFTER.ago)
    }
    scope :reusable, -> { status_succeeded.or(in_progress) }
    # One stored result per RuleTemplate, one per Classic, and one per Example on a single asset.
    scope :examples, -> { status_succeeded.where(example_key: RuleTemplate.every.map(&:key), example_symbol: nil) }
    scope :classics, ->(kind = Classic) { status_succeeded.where(example_key: kind.all.map(&:id)) }
    scope :asset_examples, -> { status_succeeded.where.not(example_symbol: nil) }
    scope :books, -> { status_succeeded.where(example_key: Book.keys, example_symbol: nil) }
    scope :single_asset_tests, -> { asset_examples.where(example_key: RuleTemplate.all.map(&:key), example_symbol: Example::ASSETS) }
    scope :without_series, -> { select(column_names - SERIES) }
    # Read with the row: a renewal between two queries would pair the old result with the new trade.
    scope :with_last_trade, -> { select(LAST_TRADE_SQL) }
    scope :created_since, ->(time) { where(created_at: time..) }
    scope :saved, -> { where.not(name: nil) } # under a name of its owner's
    # Stored before the mix that fell as much was: docs/adr/0062-a-mix-that-fell-as-much.md.
    scope :same_fall_due, lambda {
      status_succeeded.where(same_fall_share_pct: nil)
                      .where("benchmark_max_drawdown_pct < 0 AND max_drawdown_pct > benchmark_max_drawdown_pct")
    }
    scope :saved_first, -> { order(Arel.sql("arena_backtests.name IS NULL"), created_at: :desc) }

    before_save :note_version, if: -> { new_record? || config_changed? }

    normalizes :name, with: ->(name) { name.squish if name.match?(/[\p{L}\p{N}\p{P}\p{S}]/) }

    validates :user, presence: true, unless: :example_key?
    validates :strategy_key, inclusion: { in: ->(_) { StrategyRegistry.replayable.keys.map(&:to_s) } }, on: :create
    validates :horizon, inclusion: { in: HORIZONS }, on: :create
    validates :starts_on, :ends_on, :fingerprint, presence: true
    validates :name, length: { maximum: LONGEST_NAME }
    validate :window_spans_a_round, on: :create
    validate :tests_a_year_before_the_kept_ones, on: :create, if: :kept_until?

    STAKE = Round::STARTING_CASH
    USUAL_YEARS = 10
    KEPT_YEARS = 3

    def self.return_pct(value, stake = STAKE)
      value && ((value - stake) / stake * 100).round(4)
    end

    def self.fingerprint_for(strategy_key:, horizon:, config:, starts_on:, ends_on:, data_through:)
      Digest::SHA256.hexdigest([strategy_key, horizon, config.to_h.sort, starts_on, ends_on, data_through].to_json)
    end

    # Moves once one of the relation's tests is renewed.
    def self.renewal_fingerprint = Digest::SHA256.hexdigest(order(:id).pluck(:id, :finished_at).to_json)

    def agent
      Agent.new(strategy_key: strategy_key, horizon: horizon, config: config, public: true)
    end

    def continuous?
      Calendar.continuous?(horizon)
    end

    def finished?
      status_succeeded? || status_failed?
    end

    def stalled?
      !finished? && (started_at || created_at) < STALLED_AFTER.ago
    end

    def display_status
      stalled? ? "failed" : status
    end

    def strategy_label = (template || classic)&.name || super

    def frictionless?
      config["frictionless"].present?
    end

    # What this is the stored result of, unless it belongs to a user.
    def example
      template && Example.new(template: template, symbol: example_symbol)
    end

    def template
      RuleTemplate.find(example_key) if example_key
    end

    def classic
      Classic.find(example_key) if example_key
    end

    def beat_holding?
      benchmark_return_pct.present? && total_return_pct > benchmark_return_pct
    end

    def fell_less?
      benchmark_max_drawdown_pct.present? && max_drawdown_pct > benchmark_max_drawdown_pct
    end

    def lost? = total_return_pct.negative?

    # Drawn again from the stored share, beside a test that made less than holding and fell less.
    def same_fall
      return @same_fall if defined?(@same_fall)

      @same_fall = (SameFall.mix(benchmark, share_pct: same_fall_share_pct) if same_fall_verdict)
    end

    # Left for Arena::SameFallJob, as in the scope of the same name.
    def same_fall_due?
      same_fall_share_pct.nil? && benchmark_max_drawdown_pct&.negative? && fell_less?
    end

    # Only beside a test whose page compares it with the mix.
    def shown_same_fall_value = (same_fall_value if same_fall_verdict)

    def same_fall_verdict
      SameFall.verdict(value: final_value, held_value: benchmark_value, fall_pct: max_drawdown_pct,
                       held_fall_pct: benchmark_max_drawdown_pct, mix_value: same_fall_value,
                       days: (ends_on - starts_on).to_i)
    end

    def benchmark_value
      benchmark_return_pct && (STAKE * (1 + (benchmark_return_pct / 100)))
    end

    # Nil for a run in rounds of a fixed length.
    def trade_record
      TradeRecord.new(**slice(*TradeRecord.members).symbolize_keys) if closed_trades_count
    end

    # Nil for a test of nobody's, or of assets its author tried no other rules on over years that overlap it.
    def versions = Versions.of(self)

    # Nil unless it's a run on one asset with enough trades.
    def random_dates
      RandomDates.new(**slice(*RandomDates.members).symbolize_keys) if random_beaten_pct
    end

    # The final amount, in percent of what holding left.
    def share_of_holding_pct
      benchmark_return_pct && ((100 + total_return_pct) * 100 / (100 + benchmark_return_pct))
    end

    def years
      ((ends_on - starts_on) / 365.25).round(1)
    end

    def to_param
      token
    end

    private

    # Kept in order, so that the same list written in another order is the same assets.
    def note_version
      self.traded_symbols = universe_symbols.sort.join(" ").presence
      self.rules_key = Versions.rules_key(strategy_key: strategy_key, horizon: horizon, config: config)
    end

    def tests_a_year_before_the_kept_ones
      return if starts_on.blank? || ends_on.blank? || ends_on >= starts_on >> 12

      errors.add(:base, :too_short_to_keep, years: KEPT_YEARS)
    end

    def window_spans_a_round
      return if starts_on.blank? || ends_on.blank? || HORIZONS.exclude?(horizon)

      shortest = continuous? ? "month" : horizon
      return if ends_on >= Calendar.one_round_after(shortest, starts_on)

      errors.add(:ends_on, continuous? ? :shorter_than_a_month : :shorter_than_a_round,
                 horizon: I18n.t("arena.horizons.#{horizon}"))
    end
  end
end
