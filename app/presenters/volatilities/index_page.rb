# frozen_string_literal: true

module Volatilities
  class IndexPage
    LISTED = 10

    Group = Data.define(:key, :date, :rows, :index, :missing_count) do
      def steadiest = rows.first(LISTED)
      def most_volatile = rows.last(LISTED).reverse
    end

    def self.build(locale: I18n.locale) = new(locale: locale)

    def initialize(locale:)
      @locale = locale
    end

    # A reader finds the stocks of their own market first.
    def groups
      @groups ||= (@locale == :fr ? [cac40, us] : [us, cac40]).select { |group| group.rows.any? }
    end

    def last_date = groups.map(&:date).max
    def members_checked_on = Cac40::CHECKED_ON

    private

    def us = group(:us, Assets::UsSession.new, "^GSPC")
    def cac40 = group(:cac40, Assets::GroupSession.new(Cac40::SYMBOLS), "^FCHI", expected: Cac40::SYMBOLS.size)

    def group(key, session, index_symbol, expected: 0)
      rows = swings(session.stocks, session.date)
      Group.new(key: key, date: session.date, rows: rows, missing_count: [expected - rows.size, 0].max,
                index: swings(Asset.where(symbol: index_symbol), session.date).first)
    end

    def swings(assets, date) = Assets::VolatilityService.call(assets: assets, date: date)
  end
end
