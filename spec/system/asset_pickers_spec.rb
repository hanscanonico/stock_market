# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Choosing an asset in a list", :js do
  before do
    driven_by(:selenium_chrome_headless)
    accept_cookie_consent
    { "MU" => ["Micron", 100], "META" => ["Meta Platforms Inc.", 200], "MSFT" => ["Microsoft Corp.", 900],
      "AMD" => ["Advanced Micro Devices", 5_000] }.each do |symbol, (name, volume)|
      stock = create(:stock, symbol: symbol, name: name, currency: "USD")
      seed_asset_values(stock, [1.day.ago.to_date]) { { close: 100, volume: volume } }
    end
  end

  # Tom Select takes the focus again just after it opens, which would undo an Escape pressed before.
  def open_list
    find("#first + .ts-wrapper .ts-control").click
    find("#first + .ts-wrapper .option", match: :first)
    page.evaluate_async_script("setTimeout(arguments[0], 10)")
  end

  def type(*keys) = find_by_id("first-ts-control").send_keys(*keys)
  def have_chosen(name) = have_css("#first + .ts-wrapper .item", exact_text: name)

  # And leave the list the time to follow.
  def press(*keys) = page.driver.browser.action.send_keys(*keys).pause(duration: 0.5).perform

  it "finds it by ticker, name or nickname, and takes it on an Enter faster than the list", :aggregate_failures do
    visit comparisons_path
    { "msft" => "MSFT (Microsoft Corp.)", "devices" => "AMD (Advanced Micro Devices)", "facebook" => "META (Meta Platforms Inc.)" }
      .each do |typed, name|
      open_list
      type(typed, :enter)
      expect(page).to have_chosen(name)
    end
  end

  it "lists the names that start with what is typed first, the most traded of them before the others", :aggregate_failures do
    visit comparisons_path
    open_list
    expect(page).to have_css(".ts-dropdown .option:nth-child(2)", text: "AMD")

    type("micro")
    expect(page).to have_css(".ts-dropdown .option", count: 3)
    expect(all(".ts-dropdown .option").map { it.text[/\w+/] }).to eq(%w[MSFT MU AMD])
    type(*Array.new(5, :backspace), "c")
    expect(page).to have_css(".ts-dropdown .option:last-child", text: "Choose a stock or ETF")
  end

  it "glides through its list, but not for who asks for less motion", :aggregate_failures, :motion do
    visit comparisons_path
    open_list
    scrolling = -> { page.evaluate_script("getComputedStyle(document.querySelector('.ts-dropdown-content')).scrollBehavior") }
    expect(scrolling.call).to eq("smooth")

    allow_motion("reduce")
    expect(scrolling.call).to eq("auto")
  end

  it "points Enter at the closest asset, not at the one already chosen", :aggregate_failures do
    visit comparisons_path(first: "AMD")
    open_list
    type("micro")
    expect(page).to have_css(".ts-dropdown .option.active", text: "MSFT")

    type(:enter)
    expect(page).to have_chosen("MSFT (Microsoft Corp.)")
  end

  it "doesn't open again once closed or left before it caught up", :aggregate_failures do
    visit comparisons_path
    open_list
    press("micro", :escape)
    expect(page).to have_no_css(".ts-wrapper.dropdown-active")

    press("micro", :tab)
    press("msft", :enter)
    expect(page).to have_css("#second + .ts-wrapper .item", exact_text: "MSFT (Microsoft Corp.)")
  end

  it "keeps the choice while what was typed is erased" do
    visit comparisons_path(first: "MSFT")
    open_list
    type("k", :backspace, :backspace, :escape)

    expect(page).to have_chosen("MSFT (Microsoft Corp.)")
  end

  it "says what to type and that nothing was found, in the language of the page", :aggregate_failures do
    visit comparisons_path(locale: :fr)
    open_list
    field = find_by_id("first-ts-control")
    expect(field["placeholder"]).to eq("Nom ou symbole")
    expect(find_by_id(field["aria-describedby"])).to have_css(".item", visible: :all)

    type("zzz")
    expect(page).to have_css(".ts-dropdown .no-results", text: "Aucun résultat")
  end
end
