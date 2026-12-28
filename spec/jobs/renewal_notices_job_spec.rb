# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe RenewalNoticesJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:renews_at) { Time.zone.local(2027, 12, 28, 9, 4) }
  let(:member) { create(:user, :with_stripe) }
  let(:renewal) { YearlyRenewal.new(subscription_id: "sub_yearly", user: member, at: renews_at) }
  let(:renewals) { [renewal] }
  let(:invoice) { Stripe::Invoice.construct_from(total: 3600, currency: "eur") }

  before do
    allow(Billing::YearlyRenewalsService).to receive(:call) { |before:| renewals.select { it.at <= before } }
    allow(Stripe::Invoice).to receive(:create_preview).with(subscription: "sub_yearly").and_return(invoice)
    allow(Sentry).to receive(:initialized?).and_return(true)
    allow(Sentry).to receive(:capture_message)
    ActionMailer::Base.deliveries.clear
  end

  def run(at)
    travel_to(at) { perform_enqueued_jobs { described_class.perform_now } }
    ActionMailer::Base.deliveries.size
  end

  it "tells the member once, two months ahead", :aggregate_failures do
    expect(run(renews_at - 2.months - 1.day)).to eq(0)
    expect(run(renews_at - 2.months)).to eq(1)
    expect(member.reload.renewal_notice_sent_at).to eq(renews_at - 2.months)
    expect(run(renews_at - 2.months + 1.day)).to eq(1)
    expect(run(renews_at - 1.week)).to eq(1)
    expect(Sentry).not_to have_received(:capture_message)
  end

  it "tells them again the year after" do
    member.update!(renewal_notice_sent_at: renews_at - 14.months)

    expect(run(renews_at - 2.months)).to eq(1)
  end

  context "with an email that doesn't leave" do
    before { allow(PlanMailer).to receive(:renewal_notice).and_return(instance_double(ActionMailer::MessageDelivery, deliver_later: nil)) }

    it "tries again each day" do
      2.times { |day| run(renews_at - 2.months + day.days) }

      expect(PlanMailer).to have_received(:renewal_notice).with(member, renews_at, 3600, "EUR").twice
    end

    it "alerts two weeks before it is too late", :aggregate_failures do
      run(renews_at - 1.month - 15.days)
      expect(Sentry).not_to have_received(:capture_message)

      run(renews_at - 1.month - 13.days)
      expect(Sentry).to have_received(:capture_message).once.with(
        "RenewalNoticesJob: yearly plans about to renew without their notice",
        level: :error, extra: { subscriptions: ["sub_yearly"] }
      )
    end
  end

  context "with a plan whose price Stripe can't tell" do
    let(:other) { create(:user, :with_stripe) }
    let(:renewals) { [YearlyRenewal.new(subscription_id: "sub_broken", user: other, at: renews_at), renewal] }

    before do
      allow(Stripe::Invoice).to receive(:create_preview).with(subscription: "sub_broken").and_raise(Stripe::InvalidRequestError.new("no", nil))
      allow(Sentry).to receive(:capture_exception)
    end

    it "reports it, and still tells the others", :aggregate_failures do
      expect(run(renews_at - 2.months)).to eq(1)
      expect(ActionMailer::Base.deliveries.last.to).to eq([member.email])
      expect(Sentry).to have_received(:capture_exception).with(Stripe::InvalidRequestError, extra: { user_id: other.id })
    end
  end

  context "with a plan that no account holds" do
    let(:member) { nil }

    it "alerts, and writes to no one", :aggregate_failures do
      expect(run(renews_at - 1.month)).to eq(0)
      expect(Sentry).to have_received(:capture_message).once
    end
  end

  it "runs every day" do
    task = YAML.load_file(Rails.root.join("config/recurring.yml")).dig("production", "renewal_notices")
    cron = Fugit.parse(task.fetch("schedule"))

    expect([task.fetch("class"), cron.rough_frequency]).to eq([described_class.name, 1.day.to_i])
  end
end
