# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArenaChoicesHelper do
  let(:versions) do
    [version("claude-haiku-5-5", 94.2, 0.0), version("claude-sonnet-5-5", 89.2, 0.0), version("claude-opus-5-5", 85.3, 1.0)]
  end

  def version(model, rising, falling)
    Arena::ShortlistChoices::Version.new(model: model, chosen: 100, rising_pct: rising, falling_pct: falling)
  end

  def choices(**values)
    instance_double(Arena::ShortlistChoices, since: Date.new(2026, 10, 28), ready_versions: versions,
                                             too_new: %w[claude-sonnet-5-6 claude-opus-5-6],
                                             too_new_since: Date.new(2026, 12, 28), losers_offered: 3329,
                                             losers_chosen: 2, paid_out: 0, left_out: 0, **values)
  end

  describe "#arena_choices_summary" do
    it "gives the range over the versions with enough decisions, and names those too new to tell" do
      expect(helper.arena_choices_summary(choices)).to eq(
        "Claude mostly picks what is already rising. For each version with enough decisions, 85% to 94% of its new " \
        "choices came from the two rules that look for rising prices, and 0% to 1% from the two that look for falling " \
        "ones. Sonnet 5.6 and Opus 5.6, playing since Dec 28, 2026, are too new to tell. In all, the models were " \
        "offered one of the week's biggest losers 3,329 times, and chose 2."
      )
    end

    it "speaks French" do
      I18n.with_locale(:fr) do
        expect(helper.arena_choices_summary(choices)).to eq(
          "Claude choisit surtout ce qui monte déjà. Pour chaque version qui a pris assez de décisions, 85 à " \
          "94\u00a0% des nouveaux choix viennent des deux règles qui cherchent les prix en hausse, et 0 à 1\u00a0% des " \
          "deux qui cherchent les prix en baisse. Sonnet 5.6 et Opus 5.6, en lice depuis le 28 décembre 2026, sont " \
          "trop récents pour en juger. En tout, les modèles se sont vu proposer 3\u202f329 fois l'une des plus fortes " \
          "baisses de la semaine, et en ont choisi 2."
        )
      end
    end

    it "gives one figure for one version, with none too new" do
      expect(helper.arena_choices_summary(choices(ready_versions: versions.first(1), too_new: [], losers_chosen: 0)))
        .to eq("Claude mostly picks what is already rising. For Haiku 5.5, the only version with enough decisions, 94% " \
               "of its new choices came from the two rules that look for rising prices, and 0% from the two that look " \
               "for falling ones. In all, the models were offered one of the week's biggest losers 3,329 times, and " \
               "chose none.")
    end

    it "gives one figure for a range whose ends round alike" do
      expect(helper.arena_choices_summary(choices(ready_versions: [version("claude-haiku-5-5", 60.2, 0.4),
                                                                   version("claude-opus-5-5", 59.8, 0.4)])))
        .to include("version with enough decisions, 60% of its new choices").and include("and 0.4% from")
    end

    it "leaves out what Claude mostly picks once a version takes half its new choices or fewer from rising prices" do
      expect(helper.arena_choices_summary(choices(ready_versions: [*versions, version("claude-opus-5-6", 50.0, 40.0)])))
        .to start_with("For each version with enough decisions, 50% to 94%")
    end

    it "says what Claude mostly picks while every version takes just over half its new choices from rising prices" do
      expect(helper.arena_choices_summary(choices(ready_versions: [version("claude-haiku-5-5", 50.5, 40.0)], too_new: [])))
        .to start_with("Claude mostly picks what is already rising. For Haiku 5.5,")
    end

    it "says it's too early while no version has enough decisions" do
      expect(helper.arena_choices_summary(choices(ready_versions: [], losers_chosen: 1))).to eq(
        "Since Oct 28, 2026, no version has made 30 decisions yet: too early to say where its choices come from. In " \
        "all, the models were offered one of the week's biggest losers 3,329 times, and chose one."
      )
    end
  end

  describe "#arena_choices_outcome_counts" do
    context "when there are any" do
      it "counts the cases paid out and left out," do
        expect(helper.arena_choices_outcome_counts(choices(paid_out: 53, left_out: 0))).to eq(
          ["53 cases are companies bought out for cash within the four weeks: they count at the deal's price, held as " \
           "cash to the end, against the S&P 500 over the full four weeks."]
        )
      end
    end
  end

  describe "#arena_choice_share" do
    it "keeps a decimal only for a share under half a percent", :aggregate_failures do
      expect([nil, 0, 0.16, 0.5, 61.8].map { |value| helper.arena_choice_share(value) })
        .to eq(["—", "0%", "0.2%", "1%", "62%"])
    end

    it "writes a share the French way" do
      I18n.with_locale(:fr) { expect(helper.arena_choice_share(0.16)).to eq("0,2\u00a0%") }
    end
  end
end
