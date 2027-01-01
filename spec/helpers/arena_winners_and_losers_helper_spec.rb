# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaWinnersAndLosersHelper do
  let(:from) { Date.new(2026, 10, 29) }

  def paid(kind, mean: 4.6, low: 2.4, high: 6.7, last_on: from + 34, blocks: 6)
    Arena::WinnersAndLosers::Paid.new(kind: kind, mean: mean, low: low, high: high, days: 27, blocks: blocks, kept: 147,
                                      sold: 167, first_on: from, last_on: last_on)
  end

  def row(group, winners_pct, losers_pct)
    Arena::WinnersAndLosers::Row.new(group: group, winners: 100, winners_sold: winners_pct, losers: 100,
                                     losers_sold: losers_pct)
  end

  def sales(*versions) = Arena::WinnersAndLosers.new(versions: versions, rules: [], bands: [], paid: nil)

  describe "#arena_sales_found" do
    it "names a lone ready version, and the way round it sells" do
      expect(helper.arena_sales_found(sales(row("claude-opus-5-5", 30, 10)))).to eq(
        "On the days Claude Opus 5.5 sold something, it sold 30% of its winning positions and 10% of its losing ones, " \
        "as people tend to."
      )
    end

    context "when both shares round alike" do
      it "says so" do
        expect(helper.arena_sales_found(sales(row("claude-opus-5-5", 20, 20)))).to end_with("and as many of its losing ones.")
      end
    end

    it "says it is too early while the only version with 50 positions has no winning one" do
      losers_only = Arena::WinnersAndLosers::Row.new(group: "claude-opus-5-5", winners: 0, winners_sold: 0, losers: 60,
                                                     losers_sold: 30)

      expect(helper.arena_sales_found(sales(losers_only))).to start_with("No Claude version has yet held 50 positions")
    end

    it "says it is too early without a version ready" do
      too_new = Arena::WinnersAndLosers::Row.new(group: "claude-opus-5-6", winners: 1, winners_sold: 0, losers: 1,
                                                 losers_sold: 1)

      expect(helper.arena_sales_found(sales(too_new))).to start_with("No Claude version has yet held 50 positions")
    end
  end

  describe "#arena_sales_bars" do
    it "gives each side's bar to a tenth of a percent, and its share written out" do
      row = Arena::WinnersAndLosers::Row.new(group: "claude-opus-5-5", winners: 3, winners_sold: 1, losers: 0,
                                             losers_sold: 0)

      expect(helper.arena_sales_bars(row)).to eq([[:winners, 33.3, "33% (1 of 3)"], [:losers, 0.0, "—"]])
    end
  end

  describe "#arena_sales_band" do
    it "names each band by its edges" do
      labels = Arena::WinnersAndLosers::BAND_STARTS.zip([*Arena::WinnersAndLosers::BAND_STARTS.drop(1), nil])
                                                   .values_at(0, 1, 3, 4, 7)
                                                   .map { |from, to| Arena::WinnersAndLosers::Band.new(from:, to:, positions: 1, sold: 0) }

      expect(labels.map { |band| helper.arena_sales_band(band) })
        .to eq(["Loss of 10% or more", "Loss of 5% to 10%", "Loss of up to 2%", "Gain of up to 2%", "Gain of 10% or more"])
    end
  end

  describe "#arena_sales_too_few" do
    def one(winners, losers)
      Arena::WinnersAndLosers::Row.new(group: "claude-opus-5-6", winners:, winners_sold: 0,
                                       losers:, losers_sold: 0)
    end

    it "gives the count it takes, then the side that is missing", :aggregate_failures do
      expect(helper.arena_sales_too_few(one(0, 10))).to eq("Too few positions yet: 10 of the 50 it takes.")
      expect(helper.arena_sales_too_few(one(0, 60))).to eq("No winning position yet to set its losing ones against.")
      expect(helper.arena_sales_too_few(one(60, 0))).to eq("No losing position yet to set its winning ones against.")
    end
  end

  describe "#arena_sales_paid" do
    it "says it is too early while the days measured cover under six months, with the gap and its range" do
      expect(helper.arena_sales_paid(paid(:early))).to eq(
        "Too early to say: the days measured run from October 29, 2026 to December 2, 2026 so far, and it takes six " \
        "months, in six four-week stretches or more. Over the four weeks after each day with a sale, the winning " \
        "positions it kept did 4.6 points better against the S&P 500 than the losing ones it sold. Each day's outcome " \
        "spans four weeks, so the 27 days are taken in the 6 four-week stretches they fall in. Drawing those stretches " \
        "again at random, with repeats, shows how much the gap hangs on which weeks came: it gives 2.4 to 6.7 points " \
        "in 9 draws out of 10."
      )
    end

    it "gives no range under six four-week stretches" do
      expect(helper.arena_sales_paid(paid(:early, blocks: 5))).to end_with("than the losing ones it sold.")
    end

    it "says a few four-week stretches make the difference once they cover six months" do
      expect(helper.arena_sales_paid(paid(:unclear, low: -1, last_on: from >> 6)))
        .to start_with("Too early to say: a few four-week stretches make the difference.")
        .and include("gives -1.0 to 6.7 points")
    end

    it "calls a gap held by every draw likely" do
      expect(helper.arena_sales_paid(paid(:likely, last_on: from >> 7)))
        .to end_with("That is likely, not proven: it holds with any one of the 6 four-week stretches left out, and " \
                     "drawing those stretches again at random, with repeats, gives 2.4 to 6.7 points in 9 draws out of 10.")
    end

    it "says the winners kept did worse" do
      expect(helper.arena_sales_paid(paid(:likely, mean: -3, low: -5, high: -1, last_on: from >> 7)))
        .to include("did 3.0 points worse")
    end

    it "says they did about as well under a tenth of a point" do
      expect(helper.arena_sales_paid(paid(:early, mean: 0.04))).to include("did about as well against the S&P 500")
    end

    it "says so before any day with a sale is four weeks old" do
      expect(helper.arena_sales_paid(nil)).to eq("Too early to say: no day with a sale is four weeks old yet.")
    end

    context "in French" do
      around { |example| I18n.with_locale(:fr) { example.run } }

      it "puts point in the singular under 2" do
        expect(helper.arena_sales_paid(paid(:early, mean: 1.5, low: -0.5, high: 1.9)))
          .to include("fait 1,5\u00A0point de mieux").and include("de -0,5 à 1,9\u00A0point dans 9 tirages sur 10")
      end

      it "puts it in the plural from 2 once rounded" do
        expect(helper.arena_sales_paid(paid(:early, mean: 1.96, low: -0.5, high: 1.94)))
          .to include("fait 2,0\u00A0points de mieux").and include("à 1,9\u00A0point dans")
      end

      it "rounds a range's end between 1.95 and 1.99 to 2,0 points" do
        ends = [1.95, 1.97, 1.99].map { |high| helper.arena_sales_paid(paid(:early, high: high))[/à [\d,]+\u00A0points? dans/] }

        expect(ends).to all(eq("à 2,0\u00A0points dans"))
      end
    end
  end
end
