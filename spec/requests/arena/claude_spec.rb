# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena Claude page" do
  let(:html) { response.parsed_body }
  let(:opus) { create(:arena_agent, strategy_key: "claude_opus", horizon: "week", name: "Claude Opus") }
  let(:monkey) { create(:arena_agent, strategy_key: "random_monkey", horizon: "week", name: "Random Monkey") }

  def description = html.at("meta[name=description]")["content"]

  def finish(agent, made)
    create(:arena_round, agent: agent, horizon: "week", status: "settled", started_on: Date.new(2026, 11, 2),
                         ends_on: Date.new(2026, 11, 8), return_pct: made, benchmark_return_pct: 1)
  end

  context "with a finished round" do
    before do
      finish(opus, 0)
      finish(monkey, 2)
    end

    it "opens its search description with the answer" do
      get "/alpha-arena/claude"

      expect(description).to eq(
        "So far, no. Since Nov 2, 2026, the Claude models have finished 1 round of trading with fake money and " \
        "beaten the S&P 500 in 0. Over the same time, an agent that picks at random beat it in 1 of its 1."
      )
      expect(html.at("meta[name=robots]")&.[]("content").to_s).not_to include("noindex")
      expect(html.css("tbody th").map { |row| row.text.squish }).to eq(["Claude Opus 1 week", "Random Monkey 1 week"])
    end

    it "names the versions that open the next rounds" do
      get "/alpha-arena/claude"

      expect(html.css(".arena-rulebook li").map(&:text)).to include(
        "Each round is played to its end by one version of the model. Rounds that start now are played by " \
        "Claude Haiku 5.5, Claude Sonnet 5.6, and Claude Opus 5.6. The results count every version, and an agent's " \
        "page names the one that played each round."
      )
    end

    it "answers in French" do
      get "/fr/alpha-arena/claude"

      expect(description).to start_with("Pour l'instant, non. Depuis le 2 novembre 2026, les modèles Claude")
      expect(html.at("h1").text).to eq("Claude peut-il battre le S&P 500\u00a0?")
      expect(html.at("a[href='/fr/articles/agents-ia-trading']")).to be_present
    end
  end

  context "with the guide's comparison of published tests" do
    before { finish(opus, 0) }

    def page = response.parsed_body

    def published_tests(path)
      get path
      get page.at("a[href$='#published-tests']")["href"]
      section = page.at("h2#published-tests").xpath("following-sibling::*").take_while { |node| node.name != "h2" }
      { sources: section.flat_map { |node| node.css("a[href^=http]").pluck("href") },
        figures: section.map(&:text).join(" ").tr(",−", ".-").scan(/[+-]?\d+\.\d(?=[[:space:]]?%)/) }
    end

    it "leads to the same sources and figures in both languages, beside its own record", :aggregate_failures do
      english = published_tests("/alpha-arena/claude")
      expect(page.at("h2#published-tests ~ p a[href='/alpha-arena/claude']").parent.text).to include("So far, no.")

      expect(english[:sources].size).to eq(9)
      expect(published_tests("/fr/alpha-arena/claude")).to eq(english)
      expect(page.at("h2#published-tests ~ p a[href='/fr/alpha-arena/claude']").parent.text)
        .to include("Pour l'instant, non.")
    end
  end

  context "with purchases" do
    let(:rising) { create(:stock, symbol: "PANW") }
    let(:falling) { create(:stock, symbol: "NET") }

    before do
      close(create(:etf, symbol: "SPY"), 0 => 100, 2 => 101)
      close(rising, 0 => 50, 2 => 55)
      close(falling, 0 => 50, 2 => 40)
    end

    def close(asset, closes)
      closes.each { |day, price| create(:stock_value, asset: asset, date: Date.new(2026, 11, 2) + day, base_price: price) }
      asset.update!(current_price_date: Date.new(2026, 11, 4))
    end

    def buy(agent, asset)
      round = create(:arena_round, agent: agent, horizon: "week", started_on: Date.new(2026, 11, 2),
                                   ends_on: Date.new(2026, 11, 8))
      create(:arena_position, round: round, asset: asset, entry_date: Date.new(2026, 11, 2))
    end

    def section = html.at("#purchases")

    it "lists what Claude bought most and how it did against the S&P 500", :aggregate_failures do
      buy(opus, rising)
      buy(monkey, falling)
      get "/alpha-arena/claude"

      expect(section.at("p").text).to eq(
        "Since Nov 2, 2026, the Claude models have made 1 purchase. 1 has a later closing price to judge it by. " \
        "1 of those (100%) did better than the S&P 500 over the same days. The average change was +10.00%, against " \
        "+1.00% for the S&P 500. In the same rounds, 0% of the purchases made at random did better."
      )
      expect(section.css("tbody tr").map { |row| row.css("td").map(&:text) }).to eq([["1", "+10.00%", "+1.00%"]])
      expect(section.at("tbody th a")["href"]).to eq("/instruments/PANW")
    end

    it "says in French that none did better" do
      buy(opus, falling)
      get "/fr/alpha-arena/claude"

      expect(section.at("p").text).to include("ont fait 1 achat.", "Aucun n'a fait mieux que le S&P 500")
    end

    it "agrees in French with the number that did better" do
      buy(opus, falling)
      buy(create(:arena_agent, strategy_key: "claude_haiku", horizon: "week"), rising)
      get "/fr/alpha-arena/claude"

      expect(section.at("p").text).to include("2 d'entre eux ont déjà", "1 (50\u00A0%) a fait mieux que le S&P 500")
    end

    it "leaves the section out until a purchase has a later close" do
      buy(opus, create(:stock, symbol: "NEW"))
      get "/alpha-arena/claude"

      expect(section).to be_nil
    end
  end

  it "stays out of search until a round has finished" do
    get "/alpha-arena/claude"

    expect(response).to have_http_status(:ok)
    expect(html.at("meta[name=robots]")["content"]).to include("noindex")
    expect(html.css("table")).to be_empty
  end

  it "keeps its address from an agent of the same name" do
    expect(create(:arena_agent, name: "Claude", slug: nil).slug).to eq("claude-agent")
  end

  context "with enough cases held by one model and by all of them" do
    let(:first_day) { Date.new(2026, 9, 1) }
    let(:rounds) do
      Arena::StrategyRegistry.claude_keys.map do |key|
        create(:arena_round, agent: create(:arena_agent, strategy_key: key, horizon: "month"))
      end
    end
    let(:up) { create(:stock, symbol: "PANW") }
    let(:down) { create(:stock, symbol: "NET") }

    before do
      spy = create(:etf, symbol: "SPY")
      (0..20).each do |day|
        close(spy, day, 100)
        close(up, day, 50 + day)
        close(down, day, 50 - day)
      end
    end

    def close(asset, day, price)
      create(:stock_value, asset: asset, date: first_day + day, base_price: price)
    end

    # Each position lasts a day, so nobody still holds it at the next purchase.
    def buy(asset, day, by:)
      by.each do |round|
        create(:arena_position, round: round, asset: asset, entry_date: first_day + day, entry_price: 1, status: "closed",
                                exit_date: first_day + day + 1, exit_price: 1)
      end
    end

    def rows = html.css("#agreement tbody tr").map { |row| row.text.squish }

    context "with every shared purchase ahead of the index and no other" do
      before do
        20.times do |day|
          buy(up, day, by: rounds)
          buy(down, day, by: rounds.first(1))
        end
      end

      it "gives both shares, and does not call the gap chance", :aggregate_failures do
        get "/alpha-arena/claude"

        expect(html.at("#agreement p").text).to eq(
          "When a Claude model bought an instrument and all 3 models held it that evening, it went on to do better than " \
          "the S&P 500 in 100% of cases. When no other model held it, the share was 0%."
        )
        expect(rows).to match([start_with("1 model 20 0% -"), start_with("All 3 models 20 100% +")])
      end

      it "stays silent with fewer than twenty cases" do
        Arena::Position.where(entry_date: first_day).delete_all

        get "/alpha-arena/claude"
        expect(html.at("#agreement")).to be_nil
      end
    end

    context "with the same share of both ahead of the index" do
      before do
        10.times do |day|
          [up, down].each do |asset|
            buy(asset, day, by: rounds)
            buy(asset, day + 10, by: rounds.first(1))
          end
        end
      end

      it "says that chance could explain it" do
        get "/alpha-arena/claude"

        expect(html.at("#agreement p").text).to end_with(
          "in 50% of cases. When no other model held it, the share was 50%. So far, agreeing makes no difference that " \
          "chance couldn't explain."
        )
      end

      it "speaks French", :aggregate_failures do
        get "/fr/alpha-arena/claude"

        expect(html.at("#agreement h2").text).to eq("Les modèles font-ils mieux quand ils sont d'accord\u00a0?")
        expect(html.at("#agreement p").text).to end_with(
          "dans 50\u00a0% des cas. Quand aucun autre modèle ne le détenait, cette part est de 50\u00a0%. Pour l'instant, " \
          "leur accord ne change rien que le hasard ne puisse expliquer."
        )
        expect(rows).to match([start_with("1 modèle 20"), start_with("Les 3 modèles 20")])
      end
    end
  end
end
