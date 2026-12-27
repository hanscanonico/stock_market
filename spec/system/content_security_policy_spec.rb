# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Content security policy", :js do
  it "stops a script that slipped into the text of a page", :aggregate_failures do
    visit support_path
    page.execute_script(<<~JS)
      document.querySelector("main").insertAdjacentHTML("beforeend", `
        <button type="button" onclick="document.title = 'Taken over'">Slipped in</button>
      `)
    JS
    click_button "Slipped in"

    expect(page.title).not_to eq("Taken over")
    expect(page.driver.browser.logs.get(:browser).map(&:message)).to include(/inline event handler/)
  end
end
