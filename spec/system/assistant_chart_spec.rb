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

  def answer_with(backtest, context: {}, capabilities: { openLinks: {} })
    answer = Assistant::GetBacktest.call(id: backtest.token, server_context: { user: user, assistant_name: "Spec", site: "https://example.com" })
    visit "data:text/html,<!doctype html><title>Assistant</title>"
    page.execute_script(assistant, Assistant::Chart::VIEW.contents.sole[:text], answer.to_h, context, capabilities)
  end

  def heard(method) = page.evaluate_script("heard").select { |message| message["method"] == method }.pluck("params")
  def height = page.evaluate_script("document.querySelector('iframe').clientHeight")
  def rows = find("ul").text.split("\n").each_slice(3).to_a

  it "draws the lines, and gives the amounts of the day that is pointed at", :aggregate_failures do
    answer_with(backtest)

    within_frame do
      expect(page).to have_css("h1", text: "RSI under 30").and(have_css("header", text: "Jan 1, 2024 – Jul 31, 2025"))
      expect(rows).to eq([["Custom rules", "$300,000", "+200.0%"], ["SPY buy and hold (no fees)", "$132,000", "+32.0%"]])
      expect(page).to have_css("#plot text", text: "$200K").and(have_no_css("circle"))

      find_by_id("plot").click
      page.driver.browser.action.send_keys(:home, :arrow_right).perform
      expect(page).to have_css("header", text: "Jul 1, 2024").and(have_css("circle", count: 2))
      expect(rows).to eq([["Custom rules", "$210,000", "+110.0%"], ["SPY buy and hold (no fees)", "$110,000", "+10.0%"]])
      expect(find_by_id("plot")["aria-valuetext"]).to eq("Jul 1, 2024. Custom rules: $210,000, SPY buy and hold (no fees): $110,000")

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
    page.execute_script("say({ method: 'ui/notifications/host-context-changed', params: { theme: 'light' } })")
    within_frame { expect(find("ul path", match: :first)).to match_style(stroke: "rgb(14, 92, 58)") }
  end

  it "answers the assistant's own questions" do
    answer_with(backtest)
    within_frame { expect(page).to have_css("h1") }
    page.execute_script("say({ id: 7, method: 'ping' }); say({ id: 8, method: 'other' })")

    eventually(match([include("id" => 7, "result" => {}), include("id" => 8, "error" => include("code" => -32_601))])) { page.evaluate_script("heard").last(2) }
  end
end
