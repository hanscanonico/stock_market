# frozen_string_literal: true

require "rails_helper"

RSpec.describe KeepToPlanJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:member) { create(:user, :on_pro_trial) }

  def run
    ActionMailer::Base.deliveries.clear
    perform_enqueued_jobs { described_class.perform_now }
    ActionMailer::Base.deliveries.map(&:to)
  end

  %i[indicator_alert price_alert].each do |kind|
    it "leaves each #{kind.to_s.humanize(capitalize: false)} on until Pro ends, then tells its member once", :aggregate_failures do
      alerts = create_list(kind, 2, user: member)
      expect(run).to be_empty

      travel_to(member.pro_trial_ends_at + 14.hours) do
        expect(run).to eq([[member.email]])
        expect(run).to be_empty
      end
      expect(alerts.map { |alert| alert.reload.active }).to eq([true, false])
    end
  end

  it "leaves Arena agents to trade until Pro ends, then tells their member once", :aggregate_failures do
    agents = create_list(:arena_agent, 2, :private_agent, user: member)
    expect(run).to be_empty

    travel_to(member.pro_trial_ends_at + 14.hours) do
      expect(run).to eq([[member.email]])
      expect(run).to be_empty
    end
    expect(agents.map { |agent| agent.reload.paused? }).to eq([false, true])
  end

  it "tells a member whose subscription ends, and turns the alerts on again once it is back", :aggregate_failures do
    subscriber = create(:user, :pro)
    stock = create(:stock, current_price: 100, current_price_date: Date.current)
    alerts = create_list(:price_alert, 2, user: subscriber, asset: stock)
    ActionMailer::Base.deliveries.clear

    perform_enqueued_jobs { subscriber.cancel_stripe_data! }
    expect(ActionMailer::Base.deliveries.map(&:to)).to eq([[subscriber.email]])
    expect(alerts.map { |alert| alert.reload.active }).to eq([true, false])

    perform_enqueued_jobs { subscriber.update!(plan: :pro) }
    expect(alerts.map { |alert| alert.reload.active }).to eq([true, true])
    expect(ActionMailer::Base.deliveries.size).to eq(1)
  end

  context "when one member's plan changes" do
    it "looks at nobody else" do
      another = create(:user, :on_pro_trial)
      others = create_list(:price_alert, 2, user: another)
      another.update!(pro_trial_ends_at: 1.hour.ago)
      described_class.perform_now(member)

      expect(others.map { |alert| alert.reload.active }).to eq([true, true])
    end
  end

  it "has nothing to say to a member of the free plan with one alert" do
    create(:price_alert)

    expect(run).to be_empty
  end

  context "with one member who fails" do
    let(:another) { create(:user, :on_pro_trial) }

    before do
      [member, another].each { |user| create_list(:price_alert, 2, user: user) }
      allow(Users::KeepToPlanService).to receive(:call).and_call_original
      allow(Users::KeepToPlanService).to receive(:call).with(member).and_raise("lost")
      allow(Sentry).to receive_messages(initialized?: true, capture_exception: nil)
    end

    it "goes on with the others and reports it", :aggregate_failures do
      travel_to(1.month.from_now) { expect(run).to eq([[another.email]]) }

      expect(Sentry).to have_received(:capture_exception).with(an_instance_of(RuntimeError), extra: { user_id: member.id })
    end
  end
end
