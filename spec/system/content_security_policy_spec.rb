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

  it "lets PostHog's recording start its worker, which it makes from a blob" do
    visit support_path
    answer = page.evaluate_async_script(<<~JS)
      const [done] = arguments
      const worker = new Worker(URL.createObjectURL(new Blob(["postMessage('started')"])))
      worker.onmessage = ({ data }) => done(data)
      worker.onerror = () => done("stopped")
    JS

    expect(answer).to eq("started")
  end
end
