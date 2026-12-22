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
end
