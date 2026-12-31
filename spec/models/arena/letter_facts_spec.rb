# frozen_string_literal: true

require "rails_helper"

RSpec.describe Arena::LetterFacts do
  include_context "with a Claude monthly round"

  let(:facts) { described_class.new(round, purchases: purchases).to_h }

  it "writes the figures of the site's sentences as the site does, in English and in French", :aggregate_failures do
    expect(facts["month"]).to eq("en" => "December 2026", "fr" => "décembre 2026")
    expect(facts["figures"]["return"]["en"]).to eq("+7.33%")
    expect(facts["figures"]["return"]["fr"]).to match(/\A\+7,33[[:space:]]%\z/)
    expect(facts["figures"]["sp500_return"]["en"]).to eq("-0.58%")
    expect(facts["figures"]["return_without_best"]["en"]).to eq("-2.19%")
  end

  it "gives each purchase its result, what became of it and the reasons the agent gave for it", :aggregate_failures do
    expect(facts["purchases"].first).to include("role" => "best", "symbol" => "FTNT", "outcome" => "made money",
                                                "held_at_the_end" => false, "reasons" => ["Firewall demand."])
    expect(facts["purchases"].first["result"]["en"]).to eq("+$9,514")
    expect(facts["purchases"].last).to include("role" => "worst", "outcome" => "lost money", "held_at_the_end" => true)
    expect(facts["purchases"].last["result"]["fr"]).to match(/\A-2[[:space:]]185[[:space:]]\$\z/)
  end

  it "has no return without the best purchase, the best having lost money" do
    Arena::Trade.where(asset: fortinet, side: "sell").update_all(cash_delta: 19_000)
    round.update!(final_value: 96_815)

    expect(facts["figures"]).not_to have_key("return_without_best")
  end

  it "has no S&P 500 return, the round having none" do
    round.update!(benchmark_return_pct: nil)

    expect(facts["figures"]).not_to have_key("sp500_return")
  end

  it "tells a round of a single purchase once" do
    Arena::Trade.where(asset: generac).delete_all
    Arena::Position.delete_all

    expect(facts["purchases"].pluck("role")).to eq(%w[best])
  end
end
