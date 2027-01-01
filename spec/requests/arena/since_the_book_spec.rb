# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Arena famous strategies since their book" do
  def text(css) = response.parsed_body.at_css(css).text.squish
  def rows = response.parsed_body.css("#since_the_book_table tbody tr").map { |row| row.css("th, td").map { |cell| cell.text.squish } }

  it "sends visitors to the tested strategies until every book has its test" do
    store_book_test(Arena::Book.find("book_ivy"))

    get arena_since_the_book_path

    expect(response).to redirect_to(arena_examples_path)
  end

  context "with every book's test" do
    before do
      store_book_tests({ "ivy" => { since: 12 }, "ninety_ten" => { since: 10.2, before: 9 } }, from: Date.new(2004, 6, 30))
    end

    it "counts those ahead of the S&P 500 since their text and before it, for visitors and for search engines", :aggregate_failures do
      get arena_since_the_book_path

      answer = "Since the book, letter or article that made each one known, 1 of these 8 famous strategies has done " \
               "better than the S&P 500, and 1 about as well. Before it, 1 of the 4 with five years of prices or more had, " \
               "and 3 had done about as well."
      expect(text("#since_the_book_answer")).to eq(answer)
      expect(response.parsed_body.at_css("meta[name=description]")["content"]).to eq(answer)
      expect(response.body).not_to include('content="noindex')
      expect(response.parsed_body.at_css("meta[property='og:image']")["content"]).to include("/share/since_the_book-en.png")
    end

    it "gives each strategy before and since, its worst fall and the plain mix that fell as much", :aggregate_failures do
      get arena_since_the_book_path

      expect(rows.first).to eq(["Permanent portfolio 1987", "Its funds came later", "+5.0% S&P 500 +10.0%",
                                "-10% S&P 500 -30%", rows.first.last])
      expect(rows.first.last).to match(/\A\+\d+\.\d% \d+% in stocks\z/)
      expect(rows.second.second).to eq("Too short to say")
      expect(rows.find { |row| row.first.start_with?("Buffett") }.take(3)).to eq(["Buffett's 90/10 2014", "+9.0% S&P 500 +8.0%", "+10.2% S&P 500 +10.0%"])
    end

    it "links each date to the book, letter or article, and each strategy to its own page", :aggregate_failures do
      get arena_since_the_book_path

      Arena::Book.all.to_a.each do |book|
        expect(response.parsed_body.at_css("##{book.id} cite").ancestors("a").first["href"]).to eq(book.source.url)
      end
      expect(response.parsed_body.at_css("#all_weather_title a")["href"]).to eq("/alpha-arena/portfolios/all-weather")
      expect(response.parsed_body.at_css("#rsi_2_title a")["href"]).to eq("/alpha-arena/examples/rsi-2/spy")
    end

    it "says why publication isn't the cause, and credits those that fell less", :aggregate_failures do
      get arena_since_the_book_path

      expect(text("#since_the_book_limits")).to include("Being published isn't the cause.",
                                                        "8 of the 8 fell less than the index since their text.")
      expect(text(".container.mt-6")).not_to match(/failed|debunked/i)
      expect(text("#since_the_book_mixes")).to start_with("Since then,")
    end

    it "draws each strategy over the S&P 500 with the day its text became known, for a screen reader too", :aggregate_failures do
      get arena_since_the_book_path

      labels = response.parsed_body.css(".book-chart svg").map { |svg| svg.attr("aria-label") }
      expect(labels.size).to eq(8)
      expect(labels.last).to start_with("Golden butterfly against the S&P 500 from June 2004:").and include("When its text came out:")
      expect(response.parsed_body.css(".book-chart-mark").size).to eq(7)
    end

    it "speaks French", :aggregate_failures do
      get arena_since_the_book_path(locale: :fr)

      expect(text("#since_the_book_answer")).to start_with("Depuis le livre, la lettre ou l'article qui l'a fait connaître, 1 de ces 8 stratégies célèbres")
      expect(text("#since_the_book_limits")).to include("La parution n'en est pas la cause.")
      expect(rows.first.third).to eq("+5,0 % S&P 500 +10,0 %")
    end

    it "is given a line on each strategy's own page", :aggregate_failures do
      create(:arena_backtest, :classic, example_key: "all_weather")
      create(:arena_backtest, :example, example_key: "rsi_2", example_symbol: "SPY")

      get arena_portfolio_path(Arena::Classic.find("all_weather").slug)
      expect(text("#since_the_book_line")).to eq("Since Money: Master the Game came out, in November 2014: +5.0% a year, " \
                                                 "against +10.0% for the S&P 500. Famous strategies before and since their book")
      expect(response.parsed_body.at_css("#since_the_book_line a")["href"]).to eq(arena_since_the_book_path)

      get arena_example_path(slug: "rsi-2", asset: "spy")
      expect(text("#since_the_book_line")).to start_with("Since Short Term Trading Strategies That Work came out, in November 2008:")
    end

    it "gives a strategy whose funds came after its text the months it was measured on" do
      create(:arena_backtest, :classic, example_key: "permanent")

      get arena_portfolio_path(Arena::Classic.find("permanent").slug)

      expect(text("#since_the_book_line")).to start_with("Why the Best-Laid Investment Plans Usually Go Wrong came out in " \
                                                         "November 1987, before its funds did. Since July 2004: +5.0% a year")
    end

    it "gives no line to a strategy without a text" do
      create(:arena_backtest, :classic, example_key: "sixty_forty")

      get arena_portfolio_path(Arena::Classic.find("sixty_forty").slug)

      expect(response.parsed_body.at_css("#since_the_book_line")).to be_nil
    end
  end
end
