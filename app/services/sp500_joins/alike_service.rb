# frozen_string_literal: true

module Sp500Joins
  # For each new member counted a year after, the members already in whose rise over the year before stood near its own
  # among theirs, and how they did over its year after (ADR 0065).
  class AlikeService
    # Within 10 percentiles of the new member's place among the members' rises.
    BAND = 0.1
    KEY = IndexPage::ANSWER

    # Each member priced on a start's three days: its rise over the year before, and its growth over the year after.
    GROWTHS = <<~SQL.squish
      WITH starts AS (
             SELECT * FROM unnest(ARRAY[:ids]::int[], ARRAY[:befores]::date[], ARRAY[:firsts]::date[],
                                  ARRAY[:lasts]::date[]) AS w (id, before_day, first_day, last_day)),
           #{ResultsService::SPANS_AND_BARS}
      SELECT starts.id, first_bar.close / before_bar.close, last_bar.close / first_bar.close
      FROM starts
      JOIN spans ON spans.joined_on <= starts.first_day AND spans.left_on > starts.first_day
      JOIN bars before_bar ON before_bar.asset_id = spans.asset_id AND before_bar.date = starts.before_day
      JOIN bars first_bar ON first_bar.asset_id = spans.asset_id AND first_bar.date = starts.first_day
      JOIN bars last_bar ON last_bar.asset_id = spans.asset_id AND last_bar.date = starts.last_day
    SQL

    Member = Data.define(:place, :growth)

    def self.call(additions, span_binds) = new(additions, span_binds).call

    def initialize(additions, span_binds)
      @found = additions.select { it.before && it.after[KEY] }
      @span_binds = span_binds
    end

    def call
      return {} if @found.empty?

      @found.each_with_object({}) do |found, by|
        alike = alike(found)
        by[[found.symbol, found.start]] = alike if alike
      end
    end

    private

    def alike(found)
      run_ups, members = members_at(found.start)
      return unless members

      own = place(run_ups, found.before.stock)
      growths = members.filter_map { it.growth if (it.place - own).abs <= BAND }
      return if growths.empty?

      index = found.after[KEY].index
      ResultsService::Earlier.new(count: growths.size, rose: growths.count { it > 1 }.to_f / growths.size,
                                  ahead: growths.count { it > index }.to_f / growths.size, middle: Median.of(growths))
    end

    # [the members' sorted rises, each Member with its place among them] on a start.
    def members_at(start)
      @members_at ||= growths.group_by(&:first).to_h do |id, rows|
        run_ups = rows.map(&:second).sort
        [starts[id].start, [run_ups, rows.map { |_, run_up, growth| Member.new(place(run_ups, run_up), growth) }]]
      end
      @members_at[start]
    end

    # The share of the rises below +run_up+.
    def place(run_ups, run_up) = (run_ups.bsearch_index { it >= run_up } || run_ups.size).to_f / run_ups.size

    def growths
      Assets::Value.connection.select_rows(ActiveRecord::Base.sanitize_sql_array([GROWTHS, binds]))
                   .map { |id, run_up, growth| [id.to_i, run_up.to_f, growth.to_f] }
    end

    # One new member for each day some joined: the days are the same for all of them.
    def starts = @starts ||= @found.uniq(&:start)

    def binds
      befores = starts.map { it.before.from }
      lasts = starts.map { it.after[KEY].to }
      { ids: (0...starts.size).to_a, befores: befores, firsts: starts.map(&:start), lasts: lasts,
        days: [*befores, *starts.map(&:start), *lasts].uniq, **@span_binds }
    end
  end
end
