# frozen_string_literal: true

require "rails_helper"

RSpec.describe AssetPickersHelper do
  def options(*assets, **) = helper.asset_picker_options(assets, **)

  let(:apple) { build_stubbed(:stock, symbol: "AAPL", name: "Apple Inc.") }

  it "names a stock by its ticker and another asset by its name, each followed by the other", :aggregate_failures do
    gold = build_stubbed(:commodity, symbol: "GC=F", name: "Gold")

    expect(options(apple, gold)).to eq([["AAPL (Apple Inc.)", "AAPL", { data: {} }], ["Gold (GC=F)", "GC=F", { data: {} }]])
    expect(options(apple, value: :id).sole.second).to eq(apple.id)
  end

  it "adds what else an asset is searched by, and nothing that its label already says", :aggregate_failures do
    google = build_stubbed(:stock, symbol: "GOOGL", name: "Alphabet Inc. Class A")
    berkshire = build_stubbed(:stock, symbol: "BRK-B", name: "Berkshire Hathaway Inc. Class B")

    expect(options(google, berkshire).map(&:third)).to eq([{ data: { aka: "google" } }, { data: { aka: "brk.b" } }])
    expect(helper.asset_picker_json([google])).to eq([{ value: "GOOGL", text: "GOOGL (Alphabet Inc. Class A)", aka: "google" }])
  end

  it "adds a form's own settings to those of every picker" do
    expect(helper.asset_picker_data(tom_select_max_items_value: 3))
      .to include(controller: "tom-select", placeholder: "Name or symbol", tom_select_max_items_value: 3)
  end
end
