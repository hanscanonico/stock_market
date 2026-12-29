# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::ExamplesPage do
  def winners_line(*values)
    Arena::RuleTemplate.all.zip(values).each do |template, value|
      create(:arena_backtest, :example, example_key: template.key, final_value: value) if value
    end
    described_class.build.winners_line
  end

  it "says how many strategies beat holding" do
    expect(winners_line(112_000, 98_000, 98_000)).to eq("Only 1 of 3 beat simply holding.")
  end

  it "has words for none and for all of them", :aggregate_failures do
    expect(winners_line(98_000, 98_000)).to eq("None of the 2 beat simply holding.")
    I18n.with_locale(:fr) do
      expect(described_class.build.winners_line).to eq("Aucune des 2 n'a fait mieux que simplement conserver.")
    end

    Arena::Backtest.examples.delete_all
    expect(winners_line(112_000, 112_000)).to eq("All 2 beat simply holding.")
  end

  it "compares nothing while there is a single result" do
    expect(winners_line(98_000)).to be_nil
  end

  describe "#list_helped?" do
    def helped?(split, key: "golden_cross", **)
      Arena::Backtest.examples.delete_all
      create(:arena_backtest, :example, example_key: key, even_split: [["2025-03-03", 100_000.0], ["2025-04-30", split]], **)
      described_class.build.list_helped?
    end

    it "is so once all the stocks a winner chose from did better than holding too", :aggregate_failures do
      expect(helped?(105_001.0)).to be(true)
      expect(helped?(105_000.0)).to be(false)
      expect(helped?(105_001.0, final_value: 98_000)).to be(false)
      expect(helped?(105_001.0, even_split_size: 1)).to be(false)
    end

    it "speaks of stocks alone" do
      expect(helped?(105_001.0, key: "crypto_trend")).to be(false)
    end

    it "needs it of every winner" do
      helped?(105_001.0)
      create(:arena_backtest, :example, example_key: "breakout")

      expect(described_class.build.list_helped?).to be(false)
    end
  end
end
