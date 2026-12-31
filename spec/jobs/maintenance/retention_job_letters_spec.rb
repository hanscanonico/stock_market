# frozen_string_literal: true

require "rails_helper"

RSpec.describe Maintenance::RetentionJob do
  include ActiveSupport::Testing::TimeHelpers

  before { freeze_time }

  describe "unconfirmed_letters" do
    it "deletes a letter its address didn't confirm in two days, and keeps the others", :aggregate_failures do
      expired = create(:letter, created_at: 2.days.ago - 1.second)
      recent = create(:letter, created_at: 2.days.ago + 1.second)
      confirmed = create(:letter, :confirmed, created_at: 3.years.ago)

      described_class.perform_now

      expect(Letter.ids).to contain_exactly(recent.id, confirmed.id)
      expect(Letter.exists?(expired.id)).to be(false)
    end
  end

  describe "held_letters" do
    it "deletes a letter held for 30 days, whose email may have gone, and keeps one held since", :aggregate_failures do
      old = create(:letter, :confirmed, held_at: Letter::HELD_LIFE.ago - 1.second)
      recent = create(:letter, :confirmed, held_at: Letter::HELD_LIFE.ago + 1.second)

      described_class.perform_now

      expect(Letter.ids).to eq([recent.id])
      expect(Letter.exists?(old.id)).to be(false)
    end
  end

  describe "letter_mailboxes" do
    it "forgets a mailbox's confirmation after 30 days" do
      LetterMailbox.create!(digest: "old", created_at: LetterMailbox::MEMORY.ago - 1.second)
      LetterMailbox.create!(digest: "recent", created_at: LetterMailbox::MEMORY.ago + 1.second)

      described_class.perform_now

      expect(LetterMailbox.pluck(:digest)).to eq(["recent"])
    end
  end
end
