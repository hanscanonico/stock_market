# frozen_string_literal: true

module Arena
  # One contest round for an agent: $100k allocated at the start of a shared
  # calendar window, marked-to-market and settled at the window's end.
  class Round < ApplicationRecord
    STATUSES = %w[open settled].freeze
    STARTING_CASH = 100_000
    RETURN_PCT_LIMIT = BigDecimal("99999999.9999") # numeric(12,4) bound; settlement must never raise RangeError

    belongs_to :agent, class_name: "Arena::Agent", foreign_key: :arena_agent_id, inverse_of: :rounds
    has_many :positions, class_name: "Arena::Position", foreign_key: :arena_round_id,
                         inverse_of: :round, dependent: :destroy
    has_many :trades, class_name: "Arena::Trade", foreign_key: :arena_round_id,
                      inverse_of: :round, dependent: :destroy
    has_many :snapshots, class_name: "Arena::Snapshot", foreign_key: :arena_round_id,
                         inverse_of: :round, dependent: :destroy

    enum :status, STATUSES.index_with { |s| s }, prefix: true

    validates :horizon, :started_on, :starting_cash, :status, presence: true
    validates :ends_on, presence: true, unless: -> { horizon == Arena::Agent::CONTINUOUS }

    # An owner can delete an agent: those ranked behind it move up, so a round's ranks stay 1 to n.
    after_destroy -> { Round.rank_cohort!(horizon: horizon, ends_on: ends_on) }, if: :rank?

    scope :beat_benchmark, -> { where("return_pct > benchmark_return_pct") }

    # The finished rounds that every page counts in a record: only those played from the first day of their calendar
    # block, or a week that began late would count as a full one.
    def self.on_record
      finished = status_settled.where.not(return_pct: nil).where.not(benchmark_return_pct: nil)
      windows = finished.unscope(:order, :limit, :offset, :group).distinct.pluck(:horizon, :ends_on)
      first_days = windows.map do |horizon, ends_on|
        [horizon, Calendar.window_for(horizon, ends_on)[:started_on]]
      end
      first_days.empty? ? none : finished.where(%i[horizon started_on] => first_days)
    end

    # Against the benchmark over each round's own days, as on the leaderboard, so one opened late is ranked with
    # the others. Rounds end together but don't all start together.
    def self.rank_cohort!(horizon:, ends_on:)
      where(horizon: horizon, ends_on: ends_on, status: "settled")
        .order(Arel.sql("COALESCE(return_pct - benchmark_return_pct, return_pct) DESC"), :id)
        .each.with_index(1) do |round, rank|
          round.update_columns(rank: rank, updated_at: Time.current) unless round.rank == rank
        end
    end

    def self.opening_attributes(horizon:, on:)
      { horizon: horizon, started_on: on, ends_on: Arena::Calendar.window_for(horizon, on)[:ends_on],
        starting_cash: STARTING_CASH, cash_balance: STARTING_CASH, status: "open" }
    end

    def days = started_on..ends_on

    def return_pct_at(value)
      return nil if value.nil? || starting_cash.to_d.zero?

      Backtest.return_pct(value, starting_cash)
    end

    # Over the round's own days. Pass +benchmark+ to share its closes between rounds.
    def benchmark_return_pct_on(date, benchmark: Benchmark.new(from: started_on, to: date))
      benchmark.live_return_pct(from: started_on, to: date)
    end

    # The first day of the calendar block that a round of this length fills when nothing delays it.
    def due_on = Calendar.window_for(horizon, ends_on)[:started_on]

    def whole? = started_on == due_on

    def monkey_place = (MonkeyPlace.new(beaten: monkeys_beaten) if monkeys_beaten)

    def edge_pct
      return_pct - benchmark_return_pct if return_pct && benchmark_return_pct
    end

    def settle!(final_value:)
      apply_settlement(final_value: final_value)
      save!
    end

    # Mark-to-market settlement: return is net of fees (already charged on trades).
    def apply_settlement(final_value:)
      pct = return_pct_at(final_value) || 0
      assign_attributes(final_value: final_value, return_pct: pct.to_d.clamp(-RETURN_PCT_LIMIT, RETURN_PCT_LIMIT),
                        status: "settled")
    end

    def record_trade!(**trade)
      transaction do
        book_trade(**trade)
        save!
      end
    end

    # Every executed trade must adjust cash, fees, and the trade count together;
    # this is the only sanctioned way to book one.
    def book_trade(asset:, side:, shares:, price:, cash_delta:, fee:, executed_on:)
      trades.build(asset: asset, side: side, shares: shares, price: price,
                   cash_delta: cash_delta, fee: fee, executed_on: executed_on)
      assign_attributes(cash_balance: (cash_balance || 0) + cash_delta, fees_paid: fees_paid + fee,
                        trades_count: trades_count + 1)
    end
  end
end
