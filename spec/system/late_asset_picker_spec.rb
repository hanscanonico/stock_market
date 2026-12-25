# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Asset picker whose library comes after the page", :js do
  before do
    { "AAPL" => "Apple Inc.", "MSFT" => "Microsoft Corp." }.each do |symbol, name|
      seed_closes(create(:stock, symbol: symbol, name: name), from: 2.years.ago.to_date, to: Date.yesterday)
    end
  end

  context "without the library" do
    # Selenium reuses one browser across examples.
    after { page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: []) }

    it "leaves the plain lists to choose from", :aggregate_failures do
      page.driver.browser.execute_cdp("Network.enable")
      page.driver.browser.execute_cdp("Network.setBlockedURLs", urls: ["*tom-select*.js"])
      visit comparisons_path
      select "AAPL (Apple Inc.)", from: "First"
      select "MSFT (Microsoft Corp.)", from: "Second"
      expect(page).to have_no_css(".ts-wrapper")
      click_button "Compare"

      expect(page).to have_current_path("/compare/aapl-vs-msft")
    end
  end

  # What the script does to the plain list comes before the picker, which starts once the script is over.
  def replace_the_first_list(script)
    visit comparisons_path
    expect(page).to have_css(".ts-wrapper", count: 2)
    page.evaluate_async_script(<<~JS)
      window.failures = []
      window.addEventListener("unhandledrejection", ({ reason }) => window.failures.push(String(reason)))
      const done = arguments[0], picker = document.querySelector(".ts-wrapper"), old = picker.previousElementSibling
      const list = document.createElement("select"), place = old.parentElement
      list.append(new Option("", ""), new Option("AAPL (Apple Inc.)", "AAPL"), new Option("MSFT (Microsoft Corp.)", "MSFT"))
      Object.assign(list, { id: "first", name: "first", className: "form-select" })
      list.dataset.controller = "tom-select"
      picker.remove()
      old.replaceWith(list)
      #{script}
      setTimeout(done, 200)
    JS
  end

  it "keeps the choice made meanwhile, and the focus", :aggregate_failures do
    replace_the_first_list('list.value = "MSFT"; list.focus()')

    expect(page).to have_css("#first + .ts-wrapper.focus")
    expect(page.evaluate_script("document.activeElement.id")).to eq("first-ts-control")
    find_by_id("first-ts-control").send_keys(:tab)
    expect(page).to have_css("#first + .ts-wrapper .item", exact_text: "MSFT (Microsoft Corp.)")
  end

  it "takes the focus from nothing else" do
    replace_the_first_list('document.querySelector("main a, main input[type=submit]").focus()')

    expect(page.evaluate_script("document.activeElement.matches('.ts-wrapper *')")).to be(false)
  end

  it "starts once on a list that is moved meanwhile, and again on one moved later", :aggregate_failures do
    replace_the_first_list("queueMicrotask(() => { list.remove(); place.append(list) })")
    expect(page).to have_css(".ts-wrapper", count: 2)

    execute_script("const list = document.getElementById('first'), place = list.parentElement; list.remove(); place.append(list)")
    expect(page).to have_css("#first + .ts-wrapper").and have_css(".ts-wrapper", count: 2)
    expect(page.evaluate_script("window.failures")).to be_empty
  end

  it "doesn't start on a list that is gone", :aggregate_failures do
    replace_the_first_list("window.gone = list; queueMicrotask(() => list.remove())")

    expect(page.evaluate_script("window.gone.classList.contains('tomselected')")).to be(false)
    expect(page.evaluate_script("window.failures")).to be_empty
  end
end
