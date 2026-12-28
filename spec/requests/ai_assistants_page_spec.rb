# frozen_string_literal: true

require "rails_helper"

RSpec.describe "The public page on AI assistants" do
  def main_text = response.parsed_body.at_css("main").text.squish

  { "/ai-assistants" => ["Create a free account", "Calls a day from your AI assistants 50", "Arena agents, on your rules or your AI's picks 1", "Strategy tests in 24 hours 10", "one strategy test at a time"],
    "/fr/ai-assistants" => ["Créer un compte gratuit", "Appels par jour de vos assistants IA 50", "un test de stratégie à la fois"] }.each do |path, texts|
    it "tells a visitor how to connect the main assistants, and what each plan has, on #{path}", :aggregate_failures do
      get path

      expect(main_text).to include("http://example.com/mcp", *texts)
      expect(main_text).to include("claude mcp add --transport http vantage-ledger http://example.com/mcp", "codex mcp add vantage-ledger --url http://example.com/mcp")
      expect(response.parsed_body.css("main h2").map(&:text)).to include("Claude", "ChatGPT", "Claude Code", "Codex", "Cursor")
      expect(response.body).not_to match(/yahoo/i)
    end
  end

  it "is where search engines and assistants find it", :aggregate_failures do
    get "/llms.txt"
    expect(response.body).to include("https://vantage-ledger.com/ai-assistants")

    get "/sitemap.xml"
    expect(response.body).to include("<loc>https://vantage-ledger.com/fr/ai-assistants</loc>")
  end
end
