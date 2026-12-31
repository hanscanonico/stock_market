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
end
