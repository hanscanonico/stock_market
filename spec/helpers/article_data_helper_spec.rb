# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArticleDataHelper do
  describe "#article_trend_rule_label" do
    def label(fast, slow)
      row = Articles::TrendRulesService::Row.new(fast: fast, slow: slow, before: 1, after: 1, fall: -1)
      helper.article_trend_rule_label(row)
    end

    it "names a rule on the price, a rule on two averages, and holding the index", :aggregate_failures do
      expect(label(1, 200)).to eq("Price > 200 days")
      expect(label(50, 200)).to eq("50 > 200 days")
      expect(label(nil, nil)).to eq("Holding the index")
    end
  end

  describe "#article_level" do
    it "gives an index in points, without a currency", :aggregate_failures do
      series = Articles::SnapshotService::Series.new(symbol: "^GSPC", name: "S&P 500", currency: "USD")

      expect(helper.article_level(6834.5, series, :points)).to eq("6,834.50")
      expect(helper.article_level(6834.5, series, :price)).to eq("$6,834.50")
    end
  end

  describe "#article_year_label" do
    it "marks the year still under way" do
      labels = [true, false].map do |ytd|
        helper.article_year_label(Articles::CalendarReturnsService::Row.new(year: 2026, change: 1.0, ytd: ytd, close: nil))
      end

      expect(labels).to eq(["2026 (YTD)", "2026"])
    end
  end

  describe "#article_missed_days_label" do
    it "names the plan that missed no day" do
      labels = [0, 1, 10].map { |count| helper.article_missed_days_label(count) }

      expect(labels).to eq(["Stayed invested every day", "Missed the best day", "Missed the 10 best days"])
    end
  end

  describe "#article_recovery_label" do
    def label(recovery_date)
      helper.article_recovery_label(
        Articles::DrawdownsService::Episode.new(peak_date: Date.new(2020, 2, 19), trough_date: Date.new(2020, 3, 23),
                                                recovery_date: recovery_date, depth: -33.9)
      )
    end

    it "gives the day the peak was regained, or says it has not been", :aggregate_failures do
      expect(label(Date.new(2020, 8, 18))).to include("Aug 18, 2020")
      expect(label(nil)).to eq("Not yet")
    end
  end
end
