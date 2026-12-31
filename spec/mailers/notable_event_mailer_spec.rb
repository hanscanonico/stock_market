# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotableEventMailer do
  let(:index) { create(:index, symbol: "^GSPC", name: "S&P 500") }
  let(:sessions) { (Date.new(2024, 1, 1)..).lazy.select(&:on_weekday?).first(closes.size) }
  # A golden cross at 210, a crash of 20% and more at 300, a death cross at 310.
  let(:closes) { ([100] * 210) + ([110] * 60) + ([120] * 30) + ([50] * 60) + ([54] * 40) }
  let(:events) { NotableEvents::FindService.call(since: sessions[200]).map { NotableEvent.note(**it) } }
  let(:admin) { create(:user, role: :admin, locale: "en") }

  before { seed_asset_values(index, sessions) { |_date, i| { open: closes[i], close: closes[i] } } }

  def session(position) = I18n.l(sessions[position], format: :session, locale: :en)
  def text(mail) = mail.text_part.decoded

  it "names the rarest event in the subject, and counts the others" do
    expect(described_class.digest(admin, events.map(&:id)).subject).to eq("To post: S&P 500: 20% below its high, and 5 more")
  end

  it "says each fact with its date and the page's figures, the rarest first", :aggregate_failures do
    body = text(described_class.digest(admin, events.map(&:id)))

    facts = ["On #{session(300)}, the S&P 500 closed 20% or more below its high of #{session(270)}, which makes a bear market.",
             "On #{session(300)}, the S&P 500 closed 10% or more below its high of #{session(270)}.",
             "On #{session(210)}, the S&P 500 made a golden cross",
             "On #{session(300)}, the S&P 500 fell 58.3%, its worst day in 12 months, and one of its 10 worst since 2024."]
    expect(facts.map { body.index(it) }).to all(be_present)
    expect(facts.map { body.index(it) }).to eq(facts.map { body.index(it) }.sort)
  end

  it "gives each page's address, the picture a post shows, a draft in English and a search for that day", :aggregate_failures do
    body = text(described_class.digest(create(:user, role: :admin, locale: "fr"), events.map(&:id)))

    expect(body).to include("https://vantage-ledger.com/golden-death-crosses", "https://vantage-ledger.com/bear-markets")
    expect(body).to include(SeoHelper.share_card_url("average_crosses").sub("-fr", "-en"))
    expect(body).to include("Le #{I18n.l(sessions[310], format: :session, locale: :fr)}, le S&P 500 a fait un death cross")
    expect(body).to include("On #{session(310)}, the S&P 500 made a death cross")
    query = { q: %("S&P 500" ("death cross" OR "golden cross") since:#{sessions[310].iso8601}), f: "live" }.to_query
    expect(body).to include("https://x.com/search?#{query}")
  end

  it "dates the earlier cross of the same kind" do
    event = NotableEvent.create!(kind: "cross", subject: "^GSPC", variant: "golden", occurred_on: sessions[210],
                                 facts: { previous_on: sessions[100] })

    expect(text(described_class.digest(admin, [event.id]))).to include("200-day average, for the first time since #{session(100)}.")
  end

  it "tells how Claude did in the Arena, and the end of a quarter", :aggregate_failures do
    round = NotableEvent.create!(kind: "arena_round", subject: "month:2027-03-26", variant: "last", occurred_on: Date.new(2027, 3, 26),
                                 facts: { horizon: "month", strategy_key: "claude_opus", return_pct: -4.25,
                                          benchmark_return_pct: 1.5, agents: 12 })
    period = NotableEvent.create!(kind: "period_end", subject: "2027-03", variant: "quarter", occurred_on: Date.new(2027, 3, 31),
                                  facts: { stocks: 1.0, bonds: 0.5, gold: 2.0, bitcoin: -3.0 })

    body = text(described_class.digest(admin, [period.id, round.id]))

    expect(body).to include("Claude Opus finished last of 12 agents in the Alpha Arena's monthly round that ended on Mar 26, 2027: " \
                            "−4.3%, against +1.5% for the S&P 500.")
    expect(body).to include("The last session of Q1 2027 was on Mar 31, 2027.", "+1.0%", "−3.0%",
                            "https://vantage-ledger.com/alpha-arena/results/month/2027-03-26",
                            "https://vantage-ledger.com/markets/2027/q1")
  end

  it "writes d'avril and d'octobre in French", :aggregate_failures do
    ends = %w[2027-04 2027-05].map do |month|
      NotableEvent.create!(kind: "period_end", subject: month, variant: "month", occurred_on: Date.strptime(month, "%Y-%m").end_of_month,
                           facts: { stocks: 1.0, bonds: 0.5, gold: 2.0, bitcoin: -3.0 })
    end
    body = text(described_class.digest(create(:user, role: :admin, locale: "fr"), ends.map(&:id)))

    expect(body).to include("Fin d'avril 2027", "La dernière séance d'avril 2027", "Fin de mai 2027", "La dernière séance de mai 2027")
  end

  it "sends nothing to a member who is no admin" do
    expect(described_class.digest(create(:user), events.map(&:id)).message).to be_a(ActionMailer::Base::NullMail)
  end

  describe "the figures", type: :request do
    # Long enough for what followed a year later, and a last year with moves.
    let(:closes) { ([100] * 210) + ([110] * 60) + ([120] * 30) + ([50] * 60) + ([54] * 300) + [56, 55] }

    it "are those of the page the email links to" do
      body = text(described_class.digest(admin, events.map(&:id)))
      followed = { "/golden-death-crosses" => "About a year after a death", "/stock-market-corrections" => "One year after the first",
                   "/bear-markets" => "One year after the single", "/best-and-worst-days" => "Over the past 12 months" }

      followed.each do |path, start|
        line = body.lines.find { it.start_with?(start) }&.strip
        get path
        expect(response.parsed_body.text.squish).to include(line), "#{path}: #{line.inspect}"
      end
    end

    it "puts the figures of the golden crosses first in the email of a golden cross", :aggregate_failures do
      golden = events.find { it.variant == "golden" }
      body = text(described_class.digest(admin, [golden.id]))

      expect(body).to include("About a year after a golden cross, the index was higher in 0 of 1 cases. After a death cross, " \
                              "it was higher in 1 of 1")
      expect(body).not_to include("About a year after a death cross")
    end
  end
end
