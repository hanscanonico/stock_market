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

  it "stops a script in the HTML that Turbo adds to a page", :aggregate_failures do
    visit support_path
    page.execute_script(<<~JS)
      Turbo.renderStreamMessage(`<turbo-stream action="append" target="main"><template>
        <script id="added">window.takenOver = true</script>
      </template></turbo-stream>`)
    JS

    expect(page).to have_css("#added", visible: :all)
    expect(page.evaluate_script("window.takenOver")).to be_nil
  end

  # As Cloudflare does with the one that shows the email addresses it has hidden in a page.
  it "runs a script of our own address that was added to the text of a page" do
    visit support_path
    answer = page.evaluate_async_script(<<~JS)
      const [done] = arguments
      const { imports } = JSON.parse(document.querySelector("script[type=importmap]").textContent)
      document.addEventListener("securitypolicyviolation", () => done("stopped"))
      document.write(`<script src="${imports["chart.js"]}"><${""}/script>`)
      setInterval(() => window.Chart && done("ran"), 50)
    JS

    expect(answer).to eq("ran")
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
