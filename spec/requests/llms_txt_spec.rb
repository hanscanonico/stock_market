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

  it "links the main public sections on the production host" do
    get "/llms.txt"

    expect(response.body).to include("(#{site}/instruments)", "(#{site}/screeners)", "(#{site}/screeners/oversold-stocks)", "(#{site}/movers)", "(#{site}/stock-splits)", "(#{site}/stock-alerts)", "(#{site}/market-dates)",
                                     "(#{site}/best-performing-stocks)", "(#{site}/most-volatile-stocks)", "(#{site}/stocks-up-every-year)", "(#{site}/biggest-stock-moves)", "(#{site}/markets)", "(#{site}/cac-40-stocks)", "(#{site}/largest-etfs)", "(#{site}/sp-500-sectors)", "(#{site}/stocks)", "(#{site}/etfs)", "(#{site}/market-statistics)", "(#{site}/index-statistics)", "(#{site}/holding-periods)", "(#{site}/monthly-investing-results)", "(#{site}/monthly-investing-day)", "(#{site}/bear-markets)", "(#{site}/stock-market-corrections)", "(#{site}/intra-year-declines)", "(#{site}/golden-death-crosses)", "(#{site}/record-highs)", "(#{site}/market-milestones)", "(#{site}/latest-sessions)", "(#{site}/best-and-worst-days)", "(#{site}/winning-and-losing-streaks)", "(#{site}/big-daily-moves)", "(#{site}/returns-by-month)", "(#{site}/returns-by-quarter)", "(#{site}/sell-in-may)", "(#{site}/returns-by-weekday)", "(#{site}/overnight-returns)", "(#{site}/turn-of-the-month)", "(#{site}/next-year-returns)", "(#{site}/january-barometer)", "(#{site}/january-effect)", "(#{site}/triple-witching-days)", "(#{site}/clock-changes)", "(#{site}/super-bowl-indicator)", "(#{site}/presidential-cycle)", "(#{site}/stocks-by-president)", "(#{site}/stocks-by-fed-chair)", "(#{site}/cac-40-elections)", "(#{site}/fed-decision-days)", "(#{site}/ecb-decision-days)", "(#{site}/when-stocks-fall)", "(#{site}/compare)",
                                     "(#{site}/alpha-arena)", "(#{site}/alpha-arena/stop-loss)",
                                     "(#{site}/alpha-arena/indicator-settings)", "(#{site}/articles)")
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
