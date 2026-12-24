# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckPriceAlertsJob do
  include ActiveJob::TestHelper

  let(:users) { create_list(:user, 2, :pro) }

  def reached(user, **)
    create(:price_alert, user: user, active: false, reached_price: 111, reached_on: Date.current, **)
  end

  it "sends one email a user, with all the prices reached, once", :aggregate_failures do
    mine = Array.new(2) { reached(users.first) }
    theirs = reached(users.last)

    expect { 2.times { described_class.perform_now } }
      .to have_enqueued_mail(PriceAlertMailer, :reached).with(users.first, mine.map(&:id)).once
      .and have_enqueued_mail(PriceAlertMailer, :reached).with(users.last, [theirs.id]).once
      .and have_enqueued_job(PushAlertsJob).with(users.first, mine.map(&:id), kind: "price").once
      .and have_enqueued_job(PushAlertsJob).with(users.last, [theirs.id], kind: "price").once
    expect([*mine, theirs].map { |alert| alert.reload.notified_at }).to all(be_present)
  end

  it "makes up for a run that died before it sent them" do
    late = reached(users.first, reached_on: Date.current - 1)

    expect { described_class.perform_now }
      .to have_enqueued_mail(PriceAlertMailer, :reached).with(users.first, [late.id]).once
  end

  it "waits for the run before it, or both would announce the same alerts" do
    expect(described_class.concurrency_limit).to eq(1)
    expect(described_class.new.concurrency_key).to eq("CheckPriceAlertsJob/price_alerts")
  end

  it "sends nothing about an alert that still waits or was announced" do
    create(:price_alert, user: users.first)
    reached(users.last, notified_at: Time.current)

    expect { described_class.perform_now }.not_to have_enqueued_mail(PriceAlertMailer, :reached)
  end
end
