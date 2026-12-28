# frozen_string_literal: true

module Arena
  # A user's own strategy that holds the assets of a list that rose the most, and chooses again on a schedule. See
  # docs/adr/0041-rotations.md.
  class Rotation
    include Recipe

    CASH = "cash"
    MONTHS = { min: 1, max: 12, default: 6 }.freeze
    NUMBERS = %w[top_n months].freeze
    SCHEDULE = SPANS.slice("week", "month", "quarter", "year").freeze
    USUAL_SCHEDULE = "month"
    SECTORS = %w[XLB XLE XLF XLI XLK XLP XLU XLV XLY].freeze
    EXAMPLE = { "symbols" => SECTORS, "rebalance" => USUAL_SCHEDULE, "refuge" => CASH }.freeze
    FIELDS = [:rebalance, :refuge, { symbols: [] }].freeze

    attr_reader :listed, :places, :months, :rebalance, :refuge

    validates :rebalance, inclusion: { in: SCHEDULE.keys }
    validate :offers_a_choice

    # +fields+ is a submitted form or a saved config, which also has the settings that every strategy keeps there.
    def self.build(fields)
      fields = fields.to_h.stringify_keys
      new(listed: chosen_symbols(fields["symbols"]), places: fields["top_n"], months: fields["months"],
          rebalance: fields["rebalance"].presence || USUAL_SCHEDULE, refuge: refuge(fields["refuge"]))
    end

    def self.refuge(chosen) = chosen == CASH ? CASH : (current(chosen) if chosen.present?)
    private_class_method :refuge

    def initialize(listed:, places:, months:, rebalance:, refuge:)
      @listed = listed
      @places = places
      @months = months
      @rebalance = rebalance
      @refuge = refuge
    end

    # +refuge+ takes the place of a choice that fell: an asset, or cash. Without one, it holds what fell all the same.
    def symbols = listed | [refuge_symbol].compact
    def refuge_symbol = (refuge unless refuge == CASH)

    def holds_all? = places.to_i >= listed.size
    def own_numbers = NUMBERS
    # From the least to the most each can be. To hold the whole list is no choice without a refuge.
    def scales = { "top_n" => 1..(refuge ? listed.size : listed.size - 1), "months" => MONTHS[:min]..MONTHS[:max] }

    # Whether a new period, counted from +since+, began after +last+, the day it last chose.
    def due?(last, on:, since:)
      span = SCHEDULE.fetch(rebalance)
      Calendar.spans_between(span, since, on) > Calendar.spans_between(span, since, last)
    end

    def to_config = { "symbols" => listed, "rebalance" => rebalance, "refuge" => refuge }.compact

    private

    def offers_a_choice
      return errors.add(:base, :nothing_to_choose_from) if listed.empty?

      errors.add(:base, :always_the_same) if refuge.nil? && holds_all?
    end
  end
end
