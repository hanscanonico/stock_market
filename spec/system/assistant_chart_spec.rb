# frozen_string_literal: true

require "rails_helper"

# The spec plays the assistant, as the specification of MCP Apps has it: docs/adr/0042-charts-in-the-conversation.md.
RSpec.describe "The chart in an assistant's conversation", :js do
  let(:user) { create(:user) }
  let(:assistant) do
    <<~JS
      const [html, answer, hostContext, hostCapabilities] = arguments
      const frame = document.body.appendChild(document.createElement("iframe"))
      window.heard = []
      window.say = (message) => frame.contentWindow.postMessage({ jsonrpc: "2.0", ...message }, "*")
      addEventListener("message", ({ data }) => {
        heard.push(data)
        if (data.method === "ui/initialize") say({ id: data.id, result: { protocolVersion: "2026-01-26", hostContext, hostCapabilities } })
        if (data.method === "ui/notifications/initialized") say({ method: "ui/notifications/tool-result", params: answer })
        if (data.method === "ui/notifications/size-changed") frame.height = data.params.height
      })
      frame.width = 600
      frame.height = 0
      frame.sandbox = "allow-scripts"
      frame.srcdoc = html.replace("<head>", `<head><meta http-equiv="Content-Security-Policy" content="
        default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; connect-src 'none'">`)
    JS
  end

  before { driven_by(:selenium_chrome_headless) }

  def backtest(**)
    create(:arena_backtest, :own_rules, user: user, name: "RSI under 30", benchmark_symbol: "SPY",
                                        equity: [["2024-01-01", 100_000.0], ["2024-07-01", 210_000.0], ["2025-07-31", 300_000.0]],
                                        benchmark: [["2024-01-01", 100_000.0], ["2024-07-01", 110_000.0], ["2025-07-31", 132_000.0]], **)
  end

  def answer_about(backtest)
    Assistant::GetBacktest.call(id: backtest.token, server_context: { user: user, assistant_name: "Spec", site: "https://example.com" }).to_h
  end

  def answer_with(backtest, context: {}, capabilities: { openLinks: {} })
    answer = answer_about(backtest)
    visit "data:text/html,<!doctype html><title>Assistant</title>"
    page.execute_script(assistant, Assistant::Chart::VIEW.contents.sole[:text], answer, context, capabilities)
  end

  def tell(method, params) = page.execute_script("say({ method: `ui/notifications/${arguments[0]}`, params: arguments[1] })", method, params)

  def heard(method) = page.evaluate_script("heard").select { |message| message["method"] == method }.pluck("params")
  def height = page.evaluate_script("document.querySelector('iframe').clientHeight")
  def rows = find("ul").text.gsub(/[[:blank:]]/, " ").split("\n").each_slice(3).to_a
  def press(*keys) = page.driver.browser.action.send_keys(*keys).perform

  # In one go: the page draws its line anew when the frame changes size.
  def drawn(selector, property)
    page.evaluate_script("[...document.querySelectorAll(arguments[0])].map((element) => element[arguments[1]] ?? element.getAttribute(arguments[1]))", selector, property)
  end

  it "draws the lines, and gives the amounts of the day that is pointed at", :aggregate_failures do
    answer_with(backtest)

    within_frame do
      expect(page).to have_css("h1", text: "RSI under 30").and(have_css("header", text: "Jan 1, 2024 – Jul 31, 2025"))
      expect(rows).to eq([["Custom rules", "$300,000", "+200.0%"], ["SPY buy and hold (no fees)", "$132,000", "+32.0%"]])
      expect(page).to have_css("#plot text", text: "$200K").and(have_no_css("circle"))

      find_by_id("plot").click
      press(:home, :arrow_right)
      expect(page).to have_css("header", text: "Jul 1, 2024").and(have_css("circle", count: 2))
      expect(rows).to eq([["Custom rules", "$210,000", "+110.0%"], ["SPY buy and hold (no fees)", "$110,000", "+10.0%"]])
      expect(find_by_id("plot")["aria-valuetext"]).to eq("Jul 1, 2024. Custom rules: $210,000, SPY buy and hold (no fees): $110,000")
      press(:arrow_up)
      expect(page).to have_css("header", text: "Jul 31, 2025").and(have_no_css("header", text: "–"))
      press(:arrow_down)
      expect(page).to have_css("header", text: "Jul 1, 2024")

      find("h1").click
      expect(page).to have_css("header", text: "Jan 1, 2024 – Jul 31, 2025")
      find_by_id("plot").hover
      expect(page).to have_css("header", text: "Jul 1, 2024")
    end
    expect(height).to be > 300
  end

  it "takes no room without a chart", :aggregate_failures do
    answer_with(backtest(status: "running"))

    eventually(eq([{ "width" => 600, "height" => 0 }])) { heard("ui/notifications/size-changed") }
    expect(height).to eq(0)
  end

  it "opens the site's page through the assistant, where that can be done", :aggregate_failures do
    shown = backtest
    answer_with(shown)
    within_frame { click_on "Open on VantageLedger" }
    eventually(eq([{ "url" => "https://example.com/alpha-arena/backtests/#{shown.token}" }])) { heard("ui/open-link") }

    answer_with(shown, capabilities: {})
    within_frame { expect(page).to have_css("h1").and(have_no_link) }
  end

  it "wears the colours of the conversation, and follows them", :aggregate_failures do
    answer_with(backtest, context: { theme: "dark", styles: { variables: { "--color-text-primary": "rgb(1, 2, 3)" } } })

    within_frame do
      expect(find("h1")).to match_style(color: "rgba(1, 2, 3, 1)")
      expect(find("ul path", match: :first)).to match_style(stroke: "rgb(61, 166, 121)")
    end
    tell("host-context-changed", theme: "light")
    within_frame { expect(find("ul path", match: :first)).to match_style(stroke: "rgb(14, 92, 58)") }
  end

  it "fills the screen once it is given all of it", :aggregate_failures do
    answer_with(backtest)
    within_frame { expect(find_by_id("plot")[:height]).to eq("220") }
    page.execute_script("document.querySelector('iframe').height = 700")
    tell("host-context-changed", displayMode: "fullscreen")

    within_frame { eventually(be > 450) { find_by_id("plot")[:height].to_i } }
    expect(height).to eq(700)
  end

  it "counts from the stake, and says nothing of a day whose newest amount is old", :aggregate_failures do
    days = %w[2024-01-01 2024-01-04 2024-01-08 2024-02-08 2024-03-08]
    answer_with(backtest(equity: days.zip([99_500.0, 99_600.0, 99_700.0, 99_800.0, 99_900.0]), benchmark: [], even_split_size: 4,
                         even_split: [["2024-01-01", 100_000.0], ["2024-01-08", 101_000.0], ["2024-03-08", 102_000.0]]))

    within_frame do
      eventually(eq(%w[MLLLL MLM])) { drawn("#plot path.line", "d").map { |line| line.delete("^A-Z") } }
      find_by_id("plot").click
      press(:home, :arrow_right)
      expect(rows).to eq([["Custom rules", "$99,600", "-0.4%"], ["Equal split of its list (4)", "$100,000", "0.0%"]])
      press(:arrow_right, :arrow_right)
      expect(find_by_id("plot")["aria-valuetext"]).to eq("Feb 8, 2024. Custom rules: $99,800, Equal split of its list (4): –")
      expect(page).to have_css("circle", count: 1)
    end
  end

  context "with a line that covers" do
    def dates_under(first, last)
      answer_with(backtest(equity: [[first, 100_000.0], [last, 101_000.0]], benchmark: []))
      within_frame do
        expect(page).to have_css("#plot path.line")
        drawn("#plot text", "textContent").grep_v(/\$/)
      end
    end

    it "two days, writes each of them once" do
      expect(dates_under("2026-12-22", "2026-12-23")).to eq(["Dec 22", "Dec 23"])
    end

    it "some weeks, writes days too" do
      expect(dates_under("2026-10-20", "2026-12-24")).to eq(["Oct 20", "Dec 24"])
    end

    it "some months, writes the first of each" do
      expect(dates_under("2026-01-10", "2026-07-29")).to eq(["Feb 2026", "Mar 2026", "Apr 2026", "May 2026", "Jun 2026", "Jul 2026"])
    end

    it "many years, writes as many as there is room for" do
      expect(dates_under("2007-01-01", "2026-12-24")).to eq(%w[2008 2012 2016 2020 2024])
    end
  end

  it "speaks the language of the answer", :aggregate_failures do
    I18n.with_locale(:fr) { answer_with(backtest) }

    within_frame do
      expect(page).to have_css("html[lang=fr]").and(have_css("header", text: "1 janv. 2024 – 31 juil. 2025"))
      expect(rows.first).to eq(["Règles personnalisées", "300 000 $", "+200,0 %"])
    end
  end

  it "takes the next answer in the place of the last one", :aggregate_failures do
    answer_with(backtest)
    within_frame { find_by_id("plot").hover && expect(page).to(have_css("circle")) }
    tell("tool-result", answer_about(backtest(name: "Momentum")))
    within_frame { expect(page).to have_css("h1", text: "Momentum").and(have_no_css("circle")) }

    tell("tool-result", answer_about(backtest(status: "running")))
    eventually(eq(0)) { height }
  end

  it "hears the assistant only", :aggregate_failures do
    answer_with(backtest)
    within_frame { expect(page).to have_css("h1") }
    page.execute_script(<<~JS)
      const other = document.body.appendChild(document.createElement("iframe"))
      other.hidden = true
      other.srcdoc = `<script>
        parent.frames[0].postMessage({ jsonrpc: "2.0", method: "ui/notifications/tool-result", params: {} }, "*")
        parent.postMessage({ method: "sent" }, "*")
      </script>`
    JS
    eventually(include("sent")) { page.evaluate_script("heard.map(({ method }) => method)") }
    page.execute_script("say({ id: 7, method: 'ping' })")
    eventually(include("id" => 7, "result" => {}, "jsonrpc" => "2.0")) { page.evaluate_script("heard") }

    within_frame { expect(page).to have_css("h1") }
    tell("tool-result", {})
    within_frame { expect(page).to have_no_css("h1") }
  end

  it "answers the assistant's own questions" do
    answer_with(backtest)
    within_frame { expect(page).to have_css("h1") }
    page.execute_script("say({ id: 7, method: 'ping' }); say({ id: 8, method: 'other' })")

    eventually(match([include("id" => 7, "result" => {}), include("id" => 8, "error" => include("code" => -32_601))])) { page.evaluate_script("heard").last(2) }
  end
end
