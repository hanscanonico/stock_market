# frozen_string_literal: true

require "rails_helper"

RSpec.describe Users::StartProTrialService do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user, analytics_consented_at: Time.current) }

  before { travel_to(Time.zone.local(2026, 12, 27, 15)) }

  it "gives Pro's rights through the seventh day, leaving the plan free", :aggregate_failures do
    described_class.call(user)
    expect(user.reload).to have_attributes(plan: "free", pro_trial_ends_at: be_within(1.second).of(Time.zone.local(2027, 1, 4)))
    travel_to(Time.zone.local(2027, 1, 3, 23, 59))
    expect(user).to be_pro_trial_running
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
      described_class.call(user)
      expect(user.reload.pro_trial_ends_at).to eq(1.month.ago)
      expect(Funnel::TrackService).not_to have_received(:call)
    end
  end

  context "with a second click from a copy of the account loaded before the first" do
    it "starts the trial once" do
      stale = User.find(user.id)
      described_class.call(user)
      travel 1.day
      expect { described_class.call(stale) }.not_to(change { user.reload.pro_trial_ends_at })
    end
  end
end
