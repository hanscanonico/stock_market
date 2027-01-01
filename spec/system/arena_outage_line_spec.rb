# frozen_string_literal: true

require "rails_helper"

RSpec.describe "An agent's line over an outage of the Arena", :js do
  def parts
    page.evaluate_script(<<~JS)
      (() => {
        const line = window.Chart?.getChart(document.querySelector(".arena-chart canvas"))?.getDatasetMeta(0).dataset
        return line?.segments.map(({ start, end, style }) => [start, end, style?.borderDash?.length > 0])
      })()
    JS
  end

  it "is dotted from the last value before it to the first one after, and nowhere else" do
    round = create(:arena_round, started_on: Date.new(2026, 7, 9))
    [0, 1, 4, 20, 21].each { |day| create(:arena_snapshot, round: round, date: round.started_on + day, total_value: 100_000) }
    visit alpha_arena_agent_path(round.agent.slug)

    page.document.synchronize { parts || raise(Capybara::ElementNotFound, "no chart yet") }
    expect(parts).to eq([[0, 4, false], [4, 20, true], [20, 21, false]])
  end
end
