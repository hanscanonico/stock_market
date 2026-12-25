# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The order of a screener's matches", :js do
  before do
    { "AAA" => 3.0, "BBB" => 1.0, "CCC" => 2.0 }.each do |symbol, step|
      stock = create(:stock, symbol: symbol, name: "#{symbol} Inc.", current_price: 100 + step)
      seed_asset_values(stock, Array.new(30) { |i| (35 - i).days.ago.to_date }) { |_date, i| { close: 100.0 + (i * step) } }
    end
    login_as(create(:user, :pro), scope: :user)
    accept_cookie_consent
    visit screeners_path(indicator_kind: "rsi", period: 14, output: "value", comparator: "is_above", threshold: 1)
  end

  def matches = all("#screener_results tbody .instrument-name span:first-child").map(&:text)
  def have_order(heading) = have_css("th[aria-sort]", count: 1).and(have_css("th[aria-sort=ascending] a[aria-current=true]", text: heading))

  it "is said by the heading and by the menu, and stays for the next scan", :aggregate_failures do
    expect(page).to have_order("Symbol").and have_select("Sort by", selected: "Symbol")

    click_link "Price"
    expect(page).to have_order("Price").and have_select("Sort by", selected: "Price")
    expect(matches).to eq(%w[BBB CCC AAA])

    fill_in "threshold", with: "2"
    click_button "Scan"
    expect(page).to have_link("Price", href: /threshold=2/)
    expect(page).to have_order("Price")
    expect(matches).to eq(%w[BBB CCC AAA])
  end

  it "leaves the menu alone for a heading opened in a new tab" do
    new_tab = RUBY_PLATFORM.include?("darwin") ? :meta : :control
    window_opened_by { find_link("Price").click(new_tab) }.close

    expect(page).to have_select("Sort by", selected: "Symbol")
  end

  it "leaves the keyboard on the heading pressed, or on the first one after a change of page", :aggregate_failures do
    visit "#{current_url}&items=2"
    find_link("Price").send_keys(:enter)
    expect(page).to have_css("a#screener-order-current_price[aria-current=true]:focus")

    find_link("2", exact: true).send_keys(:enter)
    expect(page).to have_css("#screener_results tbody tr", count: 1).and have_css("a#screener-order-symbol:focus")
  end
end
