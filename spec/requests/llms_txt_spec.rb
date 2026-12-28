# frozen_string_literal: true

require "rails_helper"

RSpec.describe "llms.txt" do
  let(:site) { "https://vantage-ledger.com" }

  it "serves plain UTF-8 text to anonymous visitors" do
    get "/llms.txt"

    expect(response).to have_http_status(:ok)
    expect(response.headers["Content-Type"]).to eq("text/plain; charset=utf-8")
    expect(response.headers["Cache-Control"]).to include("public")
  end

  it "opens with the site name and a summary" do
    get "/llms.txt"

    expect(response.body.lines.first(3)).to eq(["# VantageLedger\n", "\n", "> #{I18n.t('seo.llms_txt.summary')}\n"])
  end

  it "names and describes every page" do
    get "/llms.txt"

    expect(response.body).not_to match(/translation missing/i)
    expect(response.body).to include("Pro for €5 a month")
  end

  # The spec on public pages finds the others by itself.
  it "links the markets of the year, which are at another address, and the ready-made screens" do
    get "/llms.txt"

    expect(response.body).to include("(#{site}/markets)", "(#{site}/screeners/oversold-stocks)", "(#{site}/screeners/overbought-stocks)")
  end

  it "lists an article in both languages with its title and description" do
    article = Article.find("rsi-indicator")

    get "/llms.txt"

    expect(response.body).to include(
      "- [#{article.title(:en)}](#{site}/articles/rsi-indicator): #{article.description(:en)}",
      "- [#{article.title(:fr).squish}](#{site}/fr/articles/indicateur-rsi): #{article.description(:fr).squish}"
    )
  end

  it "lists every article under the English and French sections" do
    get "/llms.txt"

    english, french = response.body.split("## Investing guides in French")
    expect(english).to include(*Article.all.map { |article| "(#{article.url(:en)})" })
    expect(french).to include(*Article.all.map { |article| "(#{article.url(:fr)})" })
  end

  it "is not disallowed for crawlers" do
    disallowed = RobotsTxtController::RULES.read.scan(/^Disallow: (.+)$/).flatten

    expect(disallowed).not_to include(a_string_starting_with("/llms"))
  end
end
