# frozen_string_literal: true

module Arena
  # What users write to make a strategy of their own, a Rulebook, a Mix or a Rotation, kept in an agent's or a
  # backtest's config.
  module Recipe
    extend ActiveSupport::Concern

    include ActiveModel::Validations

    MAX_SYMBOLS = 10
    SPANS = { **Calendar::SPANS.slice("week", "month", "year"), "quarter" => Calendar::Span.new(:month, 3) }.freeze

    included do
      validate :symbols_can_be_traded
    end

    class_methods do
      private

      # The filled rows of a submitted form, where they are numbered, or of a saved config.
      def rows_in(submitted)
        submitted = submitted.values if submitted.respond_to?(:values)
        Array(submitted).grep(Hash).map(&:stringify_keys)
      end

      # What isn't a number stays as typed, for the form to show with its error.
      def percent(value)
        number = Float(value.to_s.tr(",", "."), exception: false)
        number&.finite? ? number : value.presence
      end

      def current(symbol) = SymbolsNames::Successors.current(symbol.to_s)

      # In order, so the same list written in another one is the same test.
      def chosen_symbols(submitted)
        Array(submitted).map(&:to_s).compact_blank.map { |symbol| current(symbol) }.uniq.sort
      end
    end

    # What the user chose, all of its #symbols unless it says otherwise.
    def listed = symbols

    # The strategy's numbers that are part of it, and so given by its sentences.
    def own_numbers = []

    # Among its #symbols.
    def untradeable_symbols = symbols - UniverseService.assets.where(symbol: symbols).pluck(:symbol)

    private

    def symbols_can_be_traded
      return if symbols.empty?
      return errors.add(:base, :too_many_symbols, count: MAX_SYMBOLS) if listed.size > MAX_SYMBOLS

      refused = untradeable_symbols
      errors.add(:base, :untradeable_symbols, symbols: refused.to_sentence) if refused.any?
    end
  end
end
