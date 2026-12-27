# frozen_string_literal: true

module Arena
  # A user's own strategy without a rule: assets held at set percentages, and brought back to them on a schedule. What
  # the percentages leave stays in cash. See docs/adr/0040-fixed-mixes.md.
  class Mix
    include Recipe

    PERCENTS = 1..100
    SCHEDULE = { "year" => 12, "quarter" => 3, "month" => 1 }.transform_values { |months| Calendar::Span.new(:month, months) }
                                                             .merge("never" => nil).freeze
    FIELDS = [:rebalance, { mix: %i[symbol percent] }].freeze
    # The one that the guide on rebalancing follows.
    EXAMPLE = { "mix" => [{ "symbol" => "VTI", "percent" => 60 }, { "symbol" => "BND", "percent" => 40 }] }.freeze

    Part = Data.define(:symbol, :percent) do
      def valid? = symbol.present? && sized?
      def sized? = percent.is_a?(Float) && PERCENTS.cover?(percent)
      def size = sized? ? percent.to_d : 0.to_d
    end

    attr_reader :parts, :rebalance

    validates :rebalance, inclusion: { in: SCHEDULE.keys }
    validate :holds_something
    validate :parts_are_complete
    validate :holds_each_asset_once
    validate :fits_in_the_whole

    # +fields+ is a submitted form or a saved config; rows left empty are dropped.
    def self.build(fields)
      fields = fields.to_h.stringify_keys
      parts = rows_in(fields["mix"]).map do |row|
        Part.new(symbol: row["symbol"].presence && current(row["symbol"]), percent: percent(row["percent"]))
      end
      new(parts: parts.reject { |part| part.symbol.nil? && part.percent.nil? },
          rebalance: fields["rebalance"].presence || SCHEDULE.keys.first)
    end

    def initialize(parts:, rebalance:)
      @parts = parts
      @rebalance = rebalance
    end

    def symbols = parts.filter_map(&:symbol)
    def cash_percent = 100 - total

    # Whether its percentages can move away from what was asked.
    def drifts? = parts.many? || cash_percent.positive?
    def rebalances? = drifts? && SCHEDULE.fetch(rebalance).present?

    # Whether a new month, quarter or year began since +last+, the day it was last brought back.
    def due?(last, on:)
      span = SCHEDULE.fetch(rebalance)
      span.present? && last.present? && Calendar.block_start(span, on) > Calendar.block_start(span, last)
    end

    # The largest first, so the same mix written in another order is the same test.
    def to_config
      { "mix" => parts.sort_by { |part| [-part.size, part.symbol.to_s] }.map { |part| part.to_h.stringify_keys },
        "rebalance" => rebalance }
    end

    private

    def total = parts.sum(0.to_d, &:size)

    def holds_something
      errors.add(:base, :nothing_to_hold) if parts.empty?
    end

    def parts_are_complete
      parts.reject(&:valid?).each do |part|
        next errors.add(:base, :percent_without_asset, percent: written(part.percent)) if part.symbol.nil?

        errors.add(:base, :percent_out_of_range, symbol: part.symbol)
      end
    end

    def holds_each_asset_once
      twice = symbols.tally.select { |_symbol, count| count > 1 }.keys
      errors.add(:base, :asset_twice, symbols: twice.to_sentence) if twice.any?
    end

    def fits_in_the_whole
      errors.add(:base, :over_the_whole, total: written(total)) if total > 100
    end

    def written(percent)
      ActiveSupport::NumberHelper.number_to_rounded(percent, precision: 2, strip_insignificant_zeros: true)
    end
  end
end
