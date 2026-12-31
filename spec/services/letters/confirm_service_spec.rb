# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letters::ConfirmService do
  let(:now) { Time.find_zone("America/New_York").parse("2026-03-04 12:00") }

  it "makes it wait for a fall that starts after the newest close", :aggregate_failures do
    letter = create(:letter)

    described_class.call(letter, now: now)

    expect(letter.reload).to have_attributes(confirmed_at: now, after_date: Date.new(2026, 3, 3))
    expect(LetterTally.find_by(event: "confirmed").count).to eq(1)
  end

  it "forgets the attempts to send the confirmation, which this click answers" do
    letter = create(:letter, attempted_at: 1.hour.before(now), refusals: 1, first_refused_at: 1.hour.before(now))

    described_class.call(letter, now: now)

    expect(letter.reload).to have_attributes(attempted_at: nil, refusals: 0, first_refused_at: nil)
  end

  it "changes nothing the second time" do
    letter = create(:letter, :confirmed)

    expect { described_class.call(letter, now: now) }.not_to(change { letter.reload.attributes })
  end
end
