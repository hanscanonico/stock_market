# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alpha Arena — 1,000 monkeys" do
  include ActiveSupport::Testing::TimeHelpers

  let(:monday) { Date.new(2026, 12, 14) }

  def round_for(name, values, strategy_key: "momentum_5d", **attributes)
    agent = create(:arena_agent, name: name, strategy_key: strategy_key, horizon: "week")
    round = create(:arena_round, agent: agent, started_on: monday, ends_on: monday + 6, **attributes)
    values.each { |day, value| create(:arena_snapshot, round: round, date: monday + day, total_value: value) }
    round
  end

  describe "the round under way" do
    before do
      travel_to(Time.utc(2026, 12, 17, 23))
      create_list(:stock, 6, created_at: monday - 30).each do |stock|
        (-3..2).each { |day| create(:stock_value, asset: stock, date: monday + day, base_price: 100, low: 100, high: 100) }
      end
    end

    it "is set against its monkeys after the daily run, in both languages", :aggregate_failures do
      round_for("Steady", { 0 => 99_950, 2 => 104_000 })
      round_for("Bold", { 0 => 99_950, 2 => 96_000 })

      Arena::MonkeysJob.perform_now
      visit alpha_arena_path(horizon: "week")

      expect(page).to have_css("th", text: "1,000 monkeys")
      expect(all("tbody tr.asset-table-row").map(&:text)).to match([/Steady.*ahead of all/m, /Bold.*behind all/m])
      expect(page).to have_text("Each result is set against 1,000 monkeys")
      expect(page).to have_text("With 2 agents, luck alone puts at least one of them ahead of 95% of the monkeys in 10% of rounds.")
      expect(page).to have_text("Places against the monkeys are as of the last close")

      visit alpha_arena_path(horizon: "week", locale: "fr")
      expect(page).to have_css("th", text: "1 000 singes")
      expect(page).to have_text("devant tous")
    end

    it "folds the place under the agent's name on a phone", :aggregate_failures, :js do
      round_for("Steady", { 0 => 99_950, 2 => 104_000 })
      Arena::MonkeysJob.perform_now

      emulate_width(320)
      visit alpha_arena_path(horizon: "week")

      expect(page).to have_css("tbody tr", text: /Steady\s+ahead of all monkeys/)
      expect(page).to have_no_css("th", text: "1,000 monkeys")
    ensure
      clear_emulated_width
    end

    it "writes the place on one line under the figures of a phone, inside the table", :aggregate_failures, :js do
      round_for("Steady", { 0 => 99_950, 2 => 104_000 })
      Arena::MonkeysJob.perform_now

      emulate_width(320)
      visit alpha_arena_path(horizon: "week", locale: "fr")

      place = find(".arena-row-notes span", text: "devant tous les singes")
      line, past_its_column, past_the_table, under_the_figures = place.evaluate_script(<<~JS)
        (() => {
          const text = document.createRange()
          const boxOf = (element) => { text.selectNodeContents(element); return text.getBoundingClientRect() }
          const words = boxOf(this)
          return [words.height / parseFloat(getComputedStyle(this).lineHeight), words.right - this.closest("td").getBoundingClientRect().right,
                  words.right - this.closest("table").getBoundingClientRect().right,
                  words.top - boxOf(this.closest("td").nextElementSibling).bottom]
        })()
      JS
      expect(line).to be < 1.5
      expect(past_its_column).to be > 0
      expect(past_the_table).to be < 0
      expect(under_the_figures).to be >= 0
    ensure
      clear_emulated_width
    end
  end

  describe "a finished round" do
    before do
      winner = round_for("Dog Catcher", (0..7).index_with(100_000).merge(7 => 108_000), status: "settled", rank: 1,
                                                                                        return_pct: 8, monkeys_beaten: 973)
      round_for("Random Monkey", (0..7).index_with(100_000).merge(7 => 97_000), strategy_key: "random_monkey",
                                                                                status: "settled", rank: 2, return_pct: -3,
                                                                                monkeys_beaten: 5)
      create(:arena_monkey_band, started_on: monday, ends_on: winner.ends_on, closed_on: monday + 7,
                                 lines: (0..7).to_h { |day| [(monday + day).iso8601, [-2.0, 0.5, 3.0]] })
    end

    it "shows where each agent stands among the monkeys, under their band", :aggregate_failures do
      visit arena_result_path("week", (monday + 6).iso8601)

      expect(page).to have_text("The grey band holds the middle 90% of 1,000 monkeys")
      expect(all("tbody tr").map(&:text)).to match([/Dog Catcher.*ahead of 97%/m, /Random Monkey.*ahead of 0\.5%/m])

      visit arena_result_path("week", (monday + 6).iso8601, locale: "fr")
      expect(page).to have_text("La bande grise couvre les 90 % du milieu de 1 000 singes")
      expect(all("tbody tr").map(&:text)).to match([/Dog Catcher.*devant 97 %/m, /Random Monkey.*devant 0,5 %/m])
    end
  end

  describe "Claude's page" do
    before do
      travel_to(Time.utc(2026, 12, 30, 12))
      round_for("Claude Opus", {}, strategy_key: "claude_opus", status: "settled", return_pct: 1, benchmark_return_pct: 2,
                                   monkeys_beaten: 370)
    end

    it "says under its answer how far ahead of the monkeys the models were", :aggregate_failures do
      visit arena_claude_path

      expect(page).to have_text("Against 1,000 monkeys that buy five assets at random and hold them, the Claude models' " \
                                "rounds were ahead of 37% of them on average: luck alone explains it.")
      expect(page).to have_css("td", text: "ahead of 37%")

      visit arena_claude_path(locale: "fr")
      expect(page).to have_text("les manches des modèles Claude en ont devancé 37 % en moyenne : la chance suffit à l'expliquer.")
    end

    it "folds the record's place under each model on a phone", :aggregate_failures, :js do
      emulate_width(320)
      visit arena_claude_path

      expect(page).to have_css("tbody th", text: /Claude Opus.*ahead of 37% of monkeys/m)
      expect(page).to have_no_css("thead th", text: "1,000 monkeys")
      expect(page_overflow).to eq(0)
    ensure
      clear_emulated_width
    end
  end

  it "tells on the Random Monkey's page what picking every day costs", :aggregate_failures do
    round_for("Random Monkey", {}, strategy_key: "random_monkey", fees_paid: 3_512)

    visit alpha_arena_agent_path(Arena::Agent.sole.slug)
    expect(page).to have_text("Picking again every day has cost it $3,512 in trading costs since Dec 14, 2026, 3.5% of its money.")

    visit alpha_arena_agent_path(Arena::Agent.sole.slug, locale: "fr")
    expect(page).to have_text(/Choisir à nouveau chaque jour lui a coûté 3[[:space:]]512 \$ de frais de transaction depuis le 14 décembre 2026, soit 3,5 % de son argent\./)
  end
end
