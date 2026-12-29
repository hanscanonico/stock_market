# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaRecordHelper do
  def french(&) = I18n.with_locale(:fr, &).tr("\u202F\u00A0", " ")

  describe "#arena_record_answer" do
    let(:random) { instance_double(Arena::Tally, beaten: 4, finished: 15) }

    def answer(ahead, baseline: nil)
      helper.arena_record_answer(instance_double(Arena::StrategyRecord, ahead: Array.new(ahead), tallies: Array.new(12), baseline: baseline))
    end

    it "says how many strategies have beaten the S&P 500 in most of their rounds", :aggregate_failures do
      expect(answer(0)).to eq("So far, none of the 12 strategies has beaten it in more than half of its one-week rounds.")
      expect(answer(1)).to eq("So far, only one of the 12 strategies has beaten it in more than half of its one-week rounds.")
      expect(answer(2)).to eq("So far, 2 of the 12 strategies have beaten it in more than half of their one-week rounds.")
    end

    it "says it in French", :aggregate_failures do
      expect(french { answer(0) })
        .to eq("Pour l'instant, aucune des 12 stratégies ne l'a battu dans plus de la moitié de ses manches d'une semaine.")
      expect(french { answer(1) })
        .to eq("Pour l'instant, une seule des 12 stratégies l'a battu dans plus de la moitié de ses manches d'une semaine.")
      expect(french { answer(2) })
        .to eq("Pour l'instant, 2 des 12 stratégies l'ont battu dans plus de la moitié de leurs manches d'une semaine.")
    end

    it "sets them beside the one that picks at random" do
      expect(answer(2, baseline: random)).to end_with("of their one-week rounds. The one that picks at random beat it in 4 of 15.")
    end
  end

  describe "#arena_ai_chart_title" do
    def title(ahead, of: 3) = helper.arena_ai_chart_title(instance_double(Arena::AiChart, ahead: ahead, models: of, since: Date.new(2026, 10, 28)))

    it "says how many Claude models beat the S&P 500, and from which day", :aggregate_failures do
      expect(title(0)).to eq("No Claude model has beaten the S&P 500 since Oct 28, 2026")
      expect(title(1)).to eq("One of the 3 Claude models has beaten the S&P 500 since Oct 28, 2026")
      expect(title(2)).to eq("2 of the 3 Claude models have beaten the S&P 500 since Oct 28, 2026")
    end

    it "says it in French", :aggregate_failures do
      expect(french { title(0) }).to eq("Aucun modèle Claude n'a battu le S&P 500 depuis le 28 octobre 2026")
      expect(french { title(1) }).to eq("Un seul des 3 modèles Claude a battu le S&P 500 depuis le 28 octobre 2026")
      expect(french { title(2) }).to eq("2 des 3 modèles Claude ont battu le S&P 500 depuis le 28 octobre 2026")
    end

    it "says it of every model, however many there are", :aggregate_failures do
      [1, 2, 3].each { |count| expect(title(count, of: count)).to eq("Every Claude model has beaten the S&P 500 since Oct 28, 2026") }
      expect(french { title(3) }).to eq("Chaque modèle Claude a battu le S&P 500 depuis le 28 octobre 2026")
    end

    it "asks the question while the S&P 500 has no price" do
      expect(title(nil)).to eq("Can AI beat the S&P 500? Or a monkey?")
    end
  end

  describe "#arena_ai_chart_reading" do
    def reading(behind_random, ahead: 1)
      helper.arena_ai_chart_reading(instance_double(Arena::AiChart, ahead: ahead, behind_random: behind_random, since: Date.new(2026, 10, 28)))
    end

    it "says how the models did against the one that picks at random, and how rounds add up", :aggregate_failures do
      expect(reading(0)).to eq("Every Claude model did better than the monkey that picks at random. Each round's result rolls into the next.")
      expect(reading(1)).to start_with("The monkey that picks at random did better than one Claude model. Each round")
      expect(reading(2)).to start_with("The monkey that picks at random did better than 2 Claude models. Each round")
      expect(reading(nil)).to eq("Each round's result rolls into the next.")
    end

    it "gives the first day itself while the title is a question" do
      expect(reading(nil, ahead: nil)).to eq("Growth since Oct 28, 2026. Each round's result rolls into the next.")
    end
  end

  describe "an agent's curve" do
    def curve(last)
      days = [Date.new(2026, 10, 28), Date.new(2026, 12, 1), Date.new(2026, 12, 28)]
      Arena::AgentPage::Curve.new(points: days.zip([100_000.to_d, 90_000.to_d, last.to_d]))
    end

    def page(made, market: 96_490, outage: nil)
      instance_double(Arena::AgentPage, agent: instance_double(Arena::Agent, name: "Claude Opus"), record: curve(made),
                                        market: market && curve(market), outage: outage)
    end

    it "opens on who did better since the first day", :aggregate_failures do
      expect(helper.arena_curve_title(page(97_000))).to eq("Since Oct 28, 2026, Claude Opus has done better than the S&P 500")
      expect(helper.arena_curve_title(page(95_126))).to eq("Since Oct 28, 2026, Claude Opus has done worse than the S&P 500")
      expect(french { helper.arena_curve_title(page(97_000)) })
        .to eq("Depuis le 28 octobre 2026, Claude Opus a fait mieux que le S&P 500")
      expect(french { helper.arena_curve_title(page(95_126)) })
        .to eq("Depuis le 28 octobre 2026, Claude Opus a fait moins bien que le S&P 500")
    end

    it "names no winner on a draw in the amounts it shows, or without the S&P 500's prices", :aggregate_failures do
      expect(helper.arena_curve_title(page(96_490.4))).to eq("What $100,000 became")
      expect(helper.arena_curve_title(page(95_126, market: nil))).to eq("What $100,000 became")
    end

    it "gives both amounts and both falls, on a day", :aggregate_failures do
      expect(helper.arena_curve_reading(page(95_126)))
        .to eq("By Dec 28, 2026, a fake $100,000 had become $95,126. In the S&P 500 it would have become $96,490. " \
               "Worst drop from a high: -10.00%, against -10.00% for the S&P 500.")
      expect(french { helper.arena_curve_reading(page(95_126)) })
        .to eq("Au 28 décembre 2026, 100 000 $ fictifs étaient devenus 95 126 $. Dans le S&P 500, ils seraient devenus 96 490 $. " \
               "Plus forte baisse depuis un sommet : -10,00 %, contre -10,00 % pour le S&P 500.")
    end

    it "leaves out the S&P 500 without its prices" do
      expect(helper.arena_curve_reading(page(95_126, market: nil)))
        .to eq("By Dec 28, 2026, a fake $100,000 had become $95,126. Worst drop from a high: -10.00%.")
    end

    it "adds the days the Arena was down" do
      down = Arena::Outage.new(from: Date.new(2026, 11, 3), to: Date.new(2026, 11, 9))

      expect(helper.arena_curve_reading(page(95_126, outage: down))).to end_with(helper.arena_outage_note(down))
    end
  end
end
