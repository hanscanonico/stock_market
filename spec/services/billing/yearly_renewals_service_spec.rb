# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::YearlyRenewalsService do
  let!(:member) { create(:user, :with_stripe, stripe_subscription_id: "sub_yearly") }
  let(:renews_at) { Time.zone.local(2027, 12, 28, 9, 4) }
  let(:now) { Time.zone.local(2027, 11, 1) }
  let(:listed) { [subscription("sub_yearly")] }
  let(:renewals) { travel_to(now) { described_class.call(before: 2.months.from_now) } }

  include ActiveSupport::Testing::TimeHelpers

  def subscription(id, interval: "year", cancel_at: nil)
    price = { unit_amount: 4000, currency: "eur", recurring: { interval: } }
    { id:, object: "subscription", cancel_at:, items: { object: "list", data: [{ current_period_end: renews_at.to_i, price: }] } }
  end

  before do
    page = Stripe::ListObject.construct_from(object: "list", data: listed, has_more: false)
    allow(Stripe::Subscription).to receive(:list).and_return(page)
  end

  it "gives each plan with its member, date and price" do
    expect(renewals).to eq([YearlyRenewal.new(subscription_id: "sub_yearly", user: member, at: renews_at, cents: 4000, currency: "EUR")])
  end

  it "asks for the paid plans that renew from now to the given time" do
    renewals

    expect(Stripe::Subscription).to have_received(:list)
      .with(status: "active", current_period_end: { gt: now.to_i, lte: Time.zone.local(2028, 1, 1).to_i }, limit: 100)
  end

  context "with a monthly plan and one that is set to end" do
    let(:listed) { [subscription("sub_monthly", interval: "month"), subscription("sub_ending", cancel_at: renews_at.to_i)] }

    it "leaves them out" do
      expect(renewals).to be_empty
    end
  end

  context "with a plan that no account holds" do
    let(:listed) { [subscription("sub_unknown")] }

    it "gives it without a member" do
      expect(renewals.map(&:user)).to eq([nil])
    end
  end
end
