# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiStockPicksHelper do
  let(:summary) { AiStockPicks::IndexPage::Summary }
  let(:year) { summary.new(key: 12, count: 18, stock: 1.35, index: 1.21, nasdaq: 1.27, ahead: 12, ahead_of_nasdaq: 11) }
  let(:now) { summary.new(key: :now, count: 22, stock: 1.53, index: 1.43, nasdaq: 1.54, ahead: 12, ahead_of_nasdaq: 13) }
  let(:recent) { summary.new(key: :recent, count: 4, stock: 0.97, index: 0.98, nasdaq: 0.93, ahead: 0, ahead_of_nasdaq: 1) }
  let(:page) do
    instance_double(AiStockPicks::IndexPage, summary_of: nil, recent_summary: recent, trend: :fewer, list_count: 24,
                                             most_named: AiStockPicks::IndexPage::Name.new("NVDA", 16),
                                             name_in_text: "Nvidia")
  end

  before do
    allow(page).to receive(:summary_of).with(12).and_return(year)
    allow(page).to receive(:summary_of).with(:now).and_return(now)
  end

  def texts = helper.ai_pick_answer(page).map { CGI.unescapeHTML(strip_tags(it)) }

  it "weighs each period against the S&P 500 and the Nasdaq 100 in one sentence, and the recent lists against the year",
     :aggregate_failures do
    expect(texts[0]).to eq("In their first year, on average, they beat the S&P 500 and beat the Nasdaq 100. The 18 " \
                           "lists at least a year old made +35% on average, against +21% for the S&P 500 and +27% for " \
                           "the Nasdaq 100. 12 of them beat the S&P 500, and 11 the Nasdaq 100.")
    expect(texts[1]).to eq("Kept until now, on average, they beat the S&P 500 and did about as well as the Nasdaq 100. " \
                           "The 22 lists counted made +53% on average, against +43% and +54%. 12 of them are ahead of " \
                           "the S&P 500, and 13 of the Nasdaq 100. Nvidia is on 16 of the 24 lists.")
    expect(texts[2]).to eq("Lately, fewer are ahead. Of the 4 lists bought three to twelve months ago, none is ahead of " \
                           "the S&P 500 so far, and 1 of the Nasdaq 100, against 12 of 18 after a first year.")
  end

  it "says the lists trailed or stayed level", :aggregate_failures do
    allow(page).to receive(:summary_of).with(12).and_return(year.with(stock: 1.20, nasdaq: 1.10))
    expect(texts[0]).to start_with("In their first year, on average, they did about as well as the S&P 500 and beat")

    allow(page).to receive(:summary_of).with(12).and_return(year.with(stock: 1.10))
    expect(texts[0]).to start_with("In their first year, on average, they trailed the S&P 500 and trailed the Nasdaq 100.")
  end

  it "says as many or more recent lists are ahead", :aggregate_failures do
    allow(page).to receive(:trend).and_return(:as_many)
    expect(texts[2]).to start_with("Lately, about as many are ahead.")

    allow(page).to receive(:trend).and_return(:more)
    expect(texts[2]).to start_with("Lately, more are ahead.")
  end

  it "leaves out the first year and the recent lists while there are none" do
    allow(page).to receive_messages(summary_of: nil, trend: nil)
    allow(page).to receive(:summary_of).with(:now).and_return(now)

    expect(texts.size).to eq(1)
  end

  it "writes it in French with the number of recent lists ahead" do
    I18n.with_locale(:fr) do
      allow(page).to receive_messages(trend: :more, recent_summary: recent.with(ahead: 2))

      expect(texts[2]).to eq("Depuis peu, elles sont plus souvent devant. Sur les 4 listes achetées il y a trois à douze " \
                             "mois, 2 sont devant le S&P 500 pour l'instant, et 1 devant le Nasdaq 100, contre 12 sur 18 " \
                             "après une première année.")
    end
  end

  describe "#ai_pick_proof" do
    let(:ranked) { Array.new(20, :list) }

    before do
      allow(page).to receive_messages(publishers: [summary.new(**now.to_h, key: "Finbold", count: 11)], counted: ranked,
                                      ranked: ranked, beat_most: 13, random_behind: 15)
    end

    it "says how little the lists prove, with the largest publisher and how low the random bar is" do
      expect(helper.ai_pick_proof(page)).to eq(
        "That proves little. These 20 lists are not 20 separate tries: many hold the same stocks and were bought " \
        "within months of each other. Finbold alone published 11 of the 20: the table by publisher shows each one's " \
        "part. Beside 1,000 random lists of as many S&P 500 stocks of the same day, 13 of the 20 did better than half " \
        "of theirs. That bar is low: the random lists are in equal parts, and their middle one trailed the S&P 500 " \
        "for 15 of the 20 lists."
      )
    end

    it "calls the bar no lower once the middle random list trails the S&P 500 for half the lists or fewer" do
      allow(page).to receive(:random_behind).and_return(10)

      expect(helper.ai_pick_bar(page)).to start_with("The random lists are in equal parts; their middle one trailed")
    end
  end

  describe "#ai_pick_stock" do
    let(:holding) { AiStockPicks::ResultsService::Holding }
    let(:list) { ai_pick_list("a", "2024-01-05", { "BST" => 1, "UNK" => 1 }) }

    before do
      allow(page).to receive(:takeover).and_return(nil)
      stub_const("AiStockPicks::WIPED_OUT", { "BST" => Date.new(2024, 10, 1) })
      stub_const("AiStockPicks::CONFIG", { "wiped_out" => { "BST" => { "source" => "https://example.com/notice" } } })
      stub_const("AiStockPicks::DEALS", { "SWP" => [Date.new(2026, 11, 6), BigDecimal("160.600536")] })
    end

    it "says a stock was wiped out, with its source, bought for cash and shares, or not priced", :aggregate_failures do
      wiped = helper.ai_pick_stock(page, holding.new("BST", 1.0, 0.0), list)
      expect(strip_tags(wiped)).to eq("shares cancelled on Oct 1, 2024, holders got nothing: counted at −100% since (source)")
      expect(wiped).to include('href="https://example.com/notice"')
      expect(helper.ai_pick_stock(page, holding.new("SWP", 1.0, 1.7), list))
        .to eq("bought out for cash and shares on Nov 6, 2026, counted since at what they were worth that day, $160.60")
      expect(helper.ai_pick_stock(page, holding.new("UNK", 1.0, nil), list)).to eq("not priced here")
    end
  end

  describe "#ai_pick_counted" do
    it "says every stock is priced, or how many are", :aggregate_failures do
      allow(page).to receive_messages(missing: [], priced_count: 90, symbol_count: 90)
      expect(helper.ai_pick_counted(page)).to include("All 90 stocks named are priced. The few never stored here")

      allow(page).to receive_messages(missing: %w[UNK], priced_count: 89)
      expect(helper.ai_pick_counted(page))
        .to include("89 of the 90 stocks named are priced here; each of the others is named in its list.")
    end
  end

  describe "#ai_pick_rank" do
    let(:outcome) { Struct.new(:beaten_share, :uncounted, :counted_from) }

    it "gives the share of random lists beaten, or why there is none", :aggregate_failures do
      expect(helper.ai_pick_rank(outcome.new(62.5, nil, nil))).to eq("63%")
      expect(helper.ai_pick_rank(outcome.new(nil, :young, Date.new(2027, 3, 31)))).to eq("Counted from Mar 31, 2027")
      expect(helper.ai_pick_rank(outcome.new(nil, :few_priced, nil))).to eq("Too few priced")
    end
  end
end
