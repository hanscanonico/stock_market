# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letters::UpdateService do
  let(:now) { Time.find_zone("America/New_York").parse("2026-03-04 18:00") }
  let(:letter) { create(:letter, :confirmed, written_on: Date.new(2026, 1, 5), after_date: Date.new(2026, 1, 2)) }

  def update(**attributes) = described_class.call(letter, attributes: attributes, now: now)

  it "dates a new text of the day, and keeps the fall's wait" do
    update(body: "Something else.")

    expect(letter.reload).to have_attributes(body: "Something else.", written_on: Date.new(2026, 3, 4),
                                             after_date: Date.new(2026, 1, 2))
  end

  it "makes another fall wait for one that starts after the newest close" do
    update(fall: "20")

    expect(letter.reload).to have_attributes(fall: 20, written_on: Date.new(2026, 1, 5), after_date: Date.new(2026, 3, 4))
  end

  describe "a letter whose email may have gone, or was refused" do
    let(:tried) { { attempted_at: 2.days.before(now), held_at: 1.day.before(now), refusals: 1, first_refused_at: 2.days.before(now) } }

    before { letter.update!(tried) }

    it "waits for another fall as if nothing had been tried" do
      update(fall: "20")

      expect(letter.reload).to have_attributes(attempted_at: nil, held_at: nil, refusals: 0, first_refused_at: nil)
    end

    it "is as it was after a new text alone" do
      update(body: "Something else.")

      expect(letter.reload).to have_attributes(tried)
    end
  end

  it "keeps the letter as it was, refusing a change that isn't valid", :aggregate_failures do
    expect(update(body: "")).to be(false)
    expect(letter.reload.body).to eq("Keep buying every month. Don't sell.")
    expect(LetterTally.count).to eq(0)
  end
end
