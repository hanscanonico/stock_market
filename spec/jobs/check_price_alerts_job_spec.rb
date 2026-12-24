# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckPriceAlertsJob do
  include ActiveJob::TestHelper

  it "sends one email a user, with all the prices reached", :aggregate_failures do
    first, second = create_list(:user, 2, :pro)
    mine = create_list(:price_alert, 2, user: first, active: false, reached_price: 111, reached_on: Date.current)
    theirs = create(:price_alert, user: second, active: false, reached_price: 111, reached_on: Date.current)
    allow(PriceAlerts::CheckService).to receive(:call).and_return([*mine, theirs])

    expect { described_class.perform_now }
      .to have_enqueued_mail(PriceAlertMailer, :reached).with(first, mine).once
      .and have_enqueued_mail(PriceAlertMailer, :reached).with(second, [theirs]).once
  end

  it "sends nothing without one" do
    expect { described_class.perform_now }.not_to have_enqueued_mail(PriceAlertMailer, :reached)
  end
end
