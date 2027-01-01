# frozen_string_literal: true

require "rails_helper"

RSpec.describe FedRateCyclesHelper do
  let!(:dates) { seed_fed_market }
  # A rise, then cuts and rises in turn: a cut on a new day follows two earlier first cuts, a rise two earlier rises.
  let(:before_cut) { [[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[200], 1.5]] }
  let(:before_rise) { [*before_cut, [dates[250], 1.25]] }
  let(:earlier_cuts) do
    "A month after the 2 earlier first cuts since 2020, the S&amp;P 500 was higher in 2 of them, against 94% of the " \
      "time after any day since March 2020. <strong>A year after the earlier first cuts, it was higher in 2 cases out " \
      "of 2</strong>, against 100% of the time after any day."
  end
  let(:earlier_cuts_fr) do
    "Un mois après les 2 premières baisses précédentes depuis 2020, le S&amp;P 500 était plus haut dans 2 cas, contre " \
      "94\u00a0% du temps après un jour quelconque depuis mars 2020. <strong>Un an après les premières baisses " \
      "précédentes, il était plus haut dans 2 cas sur 2</strong>, contre 100\u00a0% du temps après un jour quelconque."
  end

  def page = FedRateCycles::IndexPage.build
  def long(date) = I18n.l(date, format: :long)
  def answer(locale = :en) = I18n.with_locale(locale) { helper.fed_turn_answer(page) }
  def cut_on(day) = stub_fed_decisions([*before_cut, [day, 1.25]])

  it "writes a single target before December 16, 2008, and a range by its top since", :aggregate_failures do
    single = RateDecision.new(date: Date.new(2008, 10, 29), rate: 1.0, previous: 1.5)
    range = RateDecision.new(date: Date.new(2008, 12, 16), rate: 0.25, previous: 1.0)

    expect(helper.fed_turn_rate(single)).to eq("1.00%")
    expect(helper.fed_turn_rate(range)).to eq("0.00–\u20600.25%")
    expect(helper.fed_turn_rate(range, joiner: "")).to eq("0.00–0.25%")
  end

  describe "#fed_turn_answer" do
    context "with a cut entered before the close of its day" do
      before { cut_on(dates.last + 1) }

      it "says that the Fed turned and that the first close isn't in, then what followed the earlier cuts",
         :aggregate_failures do
        expect(answer).to eq("<strong>The Fed started cutting rates again on #{long(dates.last + 1)}.</strong> The " \
                             "first close to count from isn&#39;t in yet. #{earlier_cuts}")
        expect(answer(:fr)).to eq("<strong>La Fed a recommencé à baisser ses taux le " \
                                  "#{I18n.l(dates.last + 1, format: :long, locale: :fr)}.</strong> La première " \
                                  "clôture à partir de laquelle compter n&#39;est pas encore là. #{earlier_cuts_fr}")
      end
    end

    context "with a cut on the day of the last close" do
      before { cut_on(dates.last) }

      it "says that the clock starts at that close, with nothing to measure yet", :aggregate_failures do
        expect(answer).to eq("<strong>The Fed started cutting rates again on #{long(dates.last)}.</strong> The clock " \
                             "starts at the close of #{long(dates.last)}, with nothing to measure yet. #{earlier_cuts}")
        expect(answer(:fr)).to include("L&#39;horloge part de la clôture du " \
                                       "#{I18n.l(dates.last, format: :long, locale: :fr)}, sans rien à mesurer encore.")
      end
    end

    context "with a cut one, two and five sessions before the last close" do
      it "says how far the index went so far, then what followed the earlier cuts", :aggregate_failures do
        { -2 => "1 session later, the S&amp;P 500 is 0.1% lower.", -3 => "2 sessions later, the S&amp;P 500 is 0.2% lower.",
          -6 => "5 sessions later, the S&amp;P 500 is 0.5% lower." }.each do |session, so_far|
          cut_on(dates[session])
          expect(answer).to eq("<strong>The Fed started cutting rates again on #{long(dates[session])}.</strong> " \
                               "#{so_far} #{earlier_cuts}")
        end
        expect(answer(:fr)).to include("5 séances plus tard, le S&amp;P 500 est 0,5\u00a0% plus bas. #{earlier_cuts_fr}")
      end
    end

    context "with a rise a session before the last close" do
      before { stub_fed_decisions([*before_rise, [dates[-2], 1.5]]) }

      it "sets it beside the earlier rises", :aggregate_failures do
        expect(answer).to eq("<strong>The Fed started raising rates again on #{long(dates[-2])}.</strong> 1 session " \
                             "later, the S&amp;P 500 is 0.1% lower. #{earlier_cuts.gsub('cuts', 'rises')}")
        expect(answer(:fr)).to include("La Fed a recommencé à relever ses taux", "1 séance plus tard",
                                       earlier_cuts_fr.gsub("baisses", "hausses"))
      end
    end

    context "with a month past" do
      before { cut_on(dates[-30]) }

      it "counts the earlier cuts on the side of this one, and keeps this one apart", :aggregate_failures do
        expect(answer).to include("A month after the 2 earlier first cuts since 2020, the S&amp;P 500 was lower in 0 " \
                                  "of them, against 6% of the time after any day since March 2020. This time, it was " \
                                  "1.9% lower. <strong>A year after")
        expect(answer(:fr)).to include("plus bas dans 0 cas, contre 6\u00a0%", "Cette fois, il était 1,9\u00a0% plus bas.")
      end
    end

    context "with a month past and the earlier cuts on the same side" do
      before { stub_fed_decisions([*before_cut, [dates[600], 1.25]]) }

      it "says this one went the same way too", :aggregate_failures do
        expect(answer).to include("was higher in 2 of them", "This time, it was ")
        expect(answer).to match(/This time, it was [\d.]+% higher too\./)
        expect(answer(:fr)).to match(/Cette fois aussi, il était plus haut, de [\d,]+\u00a0%\./)
      end
    end

    context "without an earlier turn of the kind that got a year on" do
      it "looks no further on" do
        stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[690], 1.5]])

        expect(answer).to end_with("is 0.8% lower.")
      end
    end

    context "with the index exactly where it started" do
      let!(:dates) do
        seed_sp500(Date.new(2020, 1, 6), *Array.new(FedTurnsStub::SESSIONS, 1000)).tap do |days|
          stub_fed_decisions([[days[10], 1.5], [days[50], 1.25], [days[100], 1.5], [days[150], 1.25]])
        end
      end

      it "calls a change that rounds to nothing about unchanged, never higher or lower", :aggregate_failures do
        stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[-3], 1.5]])
        expect(answer).to include("2 sessions later, the S&amp;P 500 is about unchanged.")
        expect(answer(:fr)).to include("2 séances plus tard, le S&amp;P 500 est à peu près inchangé.")

        stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25], [dates[600], 1.5]])
        expect(answer).to include("was lower in 1 case out of 1", "This time, it was about unchanged.")
        expect(answer(:fr)).to include("Cette fois, il était à peu près inchangé.")
      end
    end

    context "with the index a hair above where it started" do
      let!(:dates) do
        closes = Array.new(FedTurnsStub::SESSIONS, 1000).tap { |all| all[663] = all[699] = 1000.4 }
        seed_sp500(Date.new(2020, 1, 6), *closes)
      end
      let(:earlier) { [[dates[10], 1.5], [dates[50], 1.25], [dates[100], 1.5], [dates[150], 1.25]] }

      it "calls a change of 0.04% about unchanged too", :aggregate_failures do
        stub_fed_decisions([*earlier, [dates[-2], 1.5]])
        expect(answer).to include("1 session later, the S&amp;P 500 is about unchanged.")

        stub_fed_decisions([*earlier, [dates[600], 1.5]])
        expect(answer).to include("was higher in 0 case out of 1", "This time, it was about unchanged.")
      end
    end
  end

  describe "#fed_turn_now" do
    it "shows no figure before the first close, and no change at it", :aggregate_failures do
      cut_on(dates.last + 1)
      expect(helper.fed_turn_now(page).pluck(1)).to eq(["—", "—", "1.00–\u20601.25%"])
      expect(helper.fed_turn_now(page).first[2]).to eq("Its first close isn't in yet")

      cut_on(dates.last)
      expect(helper.fed_turn_now(page).pluck(1).first(2)).to eq(["0", "—"])

      cut_on(dates[-6])
      expect(helper.fed_turn_now(page).pluck(1).first(2)).to eq(["5", "−0.5%"])
    end
  end

  describe "#fed_turn_chance" do
    def chance(figure) = MarketEvents::Chance.new(figure, 60, ([100] * 995) + ([0] * 5))

    def page_with(chance, cases: 6, luck: 12.2, questions: 10)
      row = BesideAnyDay::Row.new(horizon: :quarter, sessions: 63, cases: EventOutcome.of(([-1.0] * (cases - 1)) + [1.0]),
                                  any: nil, chance: nil, rise_chance: chance)
      instance_double(FedRateCycles::IndexPage, reached: :quarter, kind: :raised, row: row, luck: luck,
                                                questions: questions)
    end

    it "sets a rare share beside how often the page's questions give one by luck", :aggregate_failures do
      expect(helper.fed_turn_chance(page_with(chance(16.7)))).to eq(
        "Three months later, under 1% of random groups of 6 ordinary days were higher as seldom or less. Chance " \
        "rarely gives a gap that size to one question. Yet this page asks 10, one for each kind of turn and period, " \
        "and across 10 questions, chance alone gives one like it about 12% of the time. But 6 cases prove nothing, " \
        "and none of this says what stocks will do next."
      )
      expect(I18n.with_locale(:fr) { helper.fed_turn_chance(page_with(chance(16.7))) }).to include(
        "moins de 1\u00a0% des groupes de 6", "Or cette page en pose 10", "environ 12\u00a0% du temps"
      )
    end

    it "calls a rare share special only from ADR 0045's 20 cases, and says so without luck to weigh", :aggregate_failures do
      expect(helper.fed_turn_chance(page_with(chance(16.7), cases: 20))).to include("rarely gives a gap that size: it stands out.")
      expect(helper.fed_turn_chance(page_with(chance(16.7), luck: nil))).to include("to one question. But 6 cases")
    end

    it "says chance gives a common gap easily, in whole percents" do
      common = MarketEvents::Chance.new(50, 60, ([10] * 312) + ([90] * 688))

      expect(helper.fed_turn_chance(page_with(common))).to start_with(
        "Three months later, 31% of random groups of 6 ordinary days were higher as seldom or less. Chance gives a gap " \
        "that size easily."
      )
    end

    it "says nothing of chance under five turns" do
      expect(helper.fed_turn_chance(page)).to be_nil
    end
  end

  it "names the decisions taken but not entered yet, and none once all are", :aggregate_failures do
    expect(helper.fed_turn_missing(page)).to be_nil

    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates[650], 1.5], [Date.current - 1, nil]])
    expect(helper.fed_turn_missing(page)).to eq("The decision of #{I18n.l(Date.current - 1, format: '%b %-d, %Y')} isn't entered here yet.")
  end

  it "titles the page by the year of its first turn, and plainly without prices", :aggregate_failures do
    expect(helper.fed_turn_seo(page)).to include(title: I18n.t("fed_rate_cycles.seo.title", year: 2020),
                                                 share_card: "fed_rate_cycles")
    Assets::Value.delete_all
    expect(helper.fed_turn_seo(page)).to eq(title: I18n.t("fed_rate_cycles.title"),
                                            description: I18n.t("fed_rate_cycles.llms_txt.description"))
  end

  it "writes shares of random groups in whole percents, and under 1% below it", :aggregate_failures do
    expect([0.99, 1.0, 1.6].map { helper.fed_turn_share(it) }).to eq(["under 1%", "1%", "2%"])
  end

  it "names the turn under way, the first turn, the sources and the recessions", :aggregate_failures do
    expect(helper.fed_turn_last(page)).to eq("The last turn was the first rise of #{long(dates[650])}, to 1.00–\u20601.25%.")
    expect([helper.fed_turn_under_way(page, :raised), helper.fed_turn_under_way(page, :cut)])
      .to eq(["The middle one and the counts leave out the turn under way, of #{I18n.l(dates[650], format: '%b %-d, %Y')}.", nil])
    expect(helper.fed_turn_rule(page)).to include("The first here, the cut of #{long(dates[50])}, counts because the " \
                                                  "change before it, on #{long(dates[10])}, was a rise.")
    expect(helper.fed_turn_sources(page)).to include("the list since 2003</a> and <a", FedMeetings::SOURCES.last)
    expect([helper.fed_turn_note(:cut), helper.fed_turn_note(:raised)]).to match([include("NBER"), nil])
  end

  it "leaves the table of a turn not yet begun as it is" do
    stub_fed_decisions([[dates[10], 1.5], [dates[50], 1.25], [dates.last + 1, 1.5]])

    expect(helper.fed_turn_under_way(page, :raised)).to be_nil
  end
end
