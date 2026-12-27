# frozen_string_literal: true

require "rails_helper"

RSpec.describe Users::StartProTrialService do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, analytics_consented_at: Time.current) }

  before { travel_to(Time.zone.local(2026, 12, 27, 15)) }

  it "starts seven days of Pro rights and returns their end, leaving the plan free", :aggregate_failures do
    expect(described_class.call(user)).to eq(Time.zone.local(2027, 1, 3, 15))
    expect(user.reload).to have_attributes(plan: "free", pro_trial_ends_at: Time.zone.local(2027, 1, 3, 15))
    expect(Entitlement.free_limits?(user)).to be(false)
  end

  it "records a pro_trial_started funnel event, never a subscription_started" do
    allow(Funnel::TrackService).to receive(:call)
    described_class.call(user)
    expect(Funnel::TrackService).to have_received(:call).once.with(user: user, event: :pro_trial_started)
  end

  context "with a trial already taken" do
    before { user.update!(pro_trial_ends_at: 1.month.ago) }

    it "starts nothing and records nothing", :aggregate_failures do
      allow(Funnel::TrackService).to receive(:call)
      expect(described_class.call(user)).to be_nil
      expect(user.reload.pro_trial_ends_at).to eq(1.month.ago)
      expect(Funnel::TrackService).not_to have_received(:call)
    end
  end

  context "with a second click from a copy of the account loaded before the first" do
    it "starts the trial once" do
      stale = User.find(user.id)
      described_class.call(user)
      travel 1.hour
      expect(described_class.call(stale)).to be_nil
    end
  end

  context "with a Pro member" do
    let(:user) { create(:user, :with_stripe) }

    it "starts nothing" do
      expect(described_class.call(user)).to be_nil
    end
  end
end
