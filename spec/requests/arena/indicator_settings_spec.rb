# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena tests of indicator settings" do
  def store(key, symbol, usual:, moved:, **)
    create(:arena_setting_result, :with_moves, example_key: key, example_symbol: symbol, final_value: usual, moved: moved, **)
  end

  def table_rows
    response.parsed_body.css("table").first.css("tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }
  end

  before do
    tests = [%w[200_day_average SPY], %w[200_day_average AAPL], %w[golden_cross SPY], %w[golden_cross AAPL]]
    allow(Arena::SettingResult).to receive(:examples).and_return(tests.map { |test| Arena::Example.find(*test) })
    store("200_day_average", "SPY", usual: 200_000, moved: [100_000, 220_000, 200_000.4, 190_000])
    store("200_day_average", "AAPL", usual: 100_000, moved: [150_000, 130_000, 90_000, 400_000])
    store("golden_cross", "SPY", usual: 100_000, moved: [90_000] * 8)
  end

  it "counts what every moved number did, and names the test that depends on them the most", :aggregate_failures do
    get arena_indicator_settings_path

    lead = response.parsed_body.at_css(".arena-lead")
    expect(lead.text).to eq("We changed one number at a time in 2 well-known strategies. Of 16 versions, 4 ended with more " \
                            "money than the original, 11 with less and 1 with the same amount.")
    expect(lead.next_element.text).to include("200-day average on Apple ended at $100,000, and between $90,000 and $400,000")
    expect(response.body).to include("on 2 assets, from Dec 21, 2016 to Dec 21, 2026")
    expect(response.body).not_to include('content="noindex')
  end

  it "shows the median change of each number at each step" do
    get arena_indicator_settings_path

    expect(table_rows).to eq(
      [["Moving average (SMA), 200 days 200-day average", "0.00% with 160", "+20.00% with 180", "-5.00% with 220",
        "+147.50% with 240", "4 of 8"],
       ["Moving average (SMA), 50 days Golden cross", *%w[40 45 55 60].map { |days| "-10.00% with #{days}" }, "0 of 4"],
       ["Moving average (SMA), 200 days Golden cross", *%w[160 180 220 240].map { |days| "-10.00% with #{days}" }, "0 of 4"]]
    )
  end

  it "waits for most of the tests, and leaves out those too old to compare", :aggregate_failures do
    get arena_examples_path
    expect(response.body).to include(arena_indicator_settings_path)

    Arena::SettingResult.where(example_key: "golden_cross").update_all(data_through: Date.new(2026, 12, 1))
    get arena_indicator_settings_path
    expect(response).to redirect_to(arena_examples_path)
    get arena_examples_path
    expect(response.body).not_to include(arena_indicator_settings_path)
  end

  it "reads well in French" do
    get "/fr/alpha-arena/indicator-settings"

    expect(response.parsed_body.at_css(".arena-lead").text)
      .to include("Sur 16 versions, 4 ont fini avec plus d'argent que l'original, 11 avec moins et 1 avec le même montant.")
    expect(response.body).not_to match(/translation missing/i)
  end

  context "with a single asset's page" do
    before { create(:arena_backtest, :example, example_key: "200_day_average", example_symbol: "AAPL") }

    it "shows what other numbers did on that asset", :aggregate_failures do
      get arena_example_path("200-day-average", "aapl")

      section = response.parsed_body.at_xpath("//h2[contains(., 'a little different')]")
      expect(section.next_element.text).to end_with("this strategy ended at $100,000. Changing one number by 10 or 20% gave " \
                                                    "between $90,000 and $400,000. 3 of the 4 versions did better.")
      expect(section.xpath("following-sibling::div[1]//tbody//td").map { |cell| cell.text.squish })
        .to eq(["$150,000 with 160 (+50.00%)", "$130,000 with 180 (+30.00%)", "$90,000 with 220 (-10.00%)", "$400,000 with 240 (+300.00%)"])
    end

    it "says nothing of a strategy whose rules no longer have a number to move" do
      allow(Arena::Setting).to receive(:all_in).and_return([])
      get arena_example_path("200-day-average", "aapl")

      expect(response.body).not_to include("a little different")
    end

    it "says nothing until its test has every number" do
      Arena::SettingResult.where(example_symbol: "AAPL", step: 10).delete_all
      get arena_example_path("200-day-average", "aapl")

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("a little different")
    end
  end
end
