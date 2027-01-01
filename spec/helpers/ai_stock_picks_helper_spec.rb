# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiStockPicksHelper do
  let(:summary) { AiStockPicks::IndexPage::Summary }
  let(:year) { summary.new(key: 12, count: 18, stock: 1.35, index: 1.21, nasdaq: 1.27, ahead: 12, ahead_of_nasdaq: 11) }
  let(:now) { summary.new(key: :now, count: 22, stock: 1.53, index: 1.43, nasdaq: 1.54, ahead: 12, ahead_of_nasdaq: 13) }
  let(:recent) { summary.new(key: :recent, count: 4, stock: 0.97, index: 0.98, nasdaq: 0.93, ahead: 0, ahead_of_nasdaq: 1) }
  let(:page) do
    instance_double(AiStockPicks::IndexPage, summary_of: nil, recent_summary: recent, slowed?: true, list_count: 22,
                                             most_named: AiStockPicks::IndexPage::Name.new("NVDA", 16),
                                             name_in_text: "Nvidia")
  end

  before do
    allow(page).to receive(:summary_of).with(12).and_return(year)
    allow(page).to receive(:summary_of).with(:now).and_return(now)
  end

  def texts = helper.ai_pick_answer(page).map { CGI.unescapeHTML(strip_tags(it)) }

  it "says the lists beat the index in their first year, did as well as the Nasdaq 100, and fell behind lately",
     :aggregate_failures do
    expect(texts[0]).to start_with("At first, they beat the S&P 500. The 18 lists at least a year old made +35%")
    expect(texts[1]).to eq("They mostly held the large technology stocks everybody knew. Nvidia is on 16 of the 22 lists. " \
                           "Kept until now, the lists made +53% on average, against +43% for the S&P 500 and +54% for " \
                           "the Nasdaq 100. A Nasdaq 100 fund, the largest technology companies in one fund, did about as well.")
    expect(texts[2]).to eq("Lately, fewer are ahead. Of the 4 lists bought in the last twelve months, none is ahead of " \
                           "the S&P 500 so far, and 1 of the Nasdaq 100.")
  end

  it "says the first year trailed or stayed level, and the Nasdaq 100 did better or worse", :aggregate_failures do
    allow(page).to receive(:summary_of).with(12).and_return(year.with(stock: 1.20))
    allow(page).to receive(:summary_of).with(:now).and_return(now.with(nasdaq: 1.60))
    expect(texts[0]).to start_with("At first, they did about as well as the S&P 500.")
    expect(texts[1]).to end_with("did better.")

    allow(page).to receive(:summary_of).with(12).and_return(year.with(stock: 1.10))
    allow(page).to receive(:summary_of).with(:now).and_return(now.with(nasdaq: 1.40))
    expect(texts[0]).to start_with("At first, they trailed the S&P 500.")
    expect(texts[1]).to end_with("did less well.")
  end

  it "leaves out the first year and the recent lists while there are none" do
    allow(page).to receive(:summary_of).with(12).and_return(nil)

    expect(texts.size).to eq(1)
  end

  it "writes it in French with the number of recent lists ahead" do
    I18n.with_locale(:fr) do
      allow(page).to receive_messages(slowed?: false, recent_summary: recent.with(ahead: 2))

      expect(texts[2]).to eq("Depuis un an, elles restent aussi souvent devant. Sur les 4 listes achetées ces douze " \
                             "derniers mois, 2 sont devant le S&P 500 pour l'instant, et 1 devant le Nasdaq 100.")
    end
  end
end
