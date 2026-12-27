# frozen_string_literal: true

require "rails_helper"
require "fugit"

RSpec.describe WelcomeEmailsJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:confirmed_on) { Date.new(2027, 1, 4) }
  let!(:user) { travel_to(confirmed_on.in_time_zone + 15.hours) { create(:user) } }

  def deliver(on:)
    travel_to(on.in_time_zone + 13.hours + 38.minutes) do
      ActionMailer::Base.deliveries.clear
      perform_enqueued_jobs { described_class.perform_now }
    end
    ActionMailer::Base.deliveries
  end

  def subjects(days) = days.flat_map { |day| deliver(on: confirmed_on + day).map(&:subject) }

  it "counts from the confirmation" do
    expect(user.welcome_emails_from).to eq(confirmed_on)
  end

  it "sends the four emails on days 1, 4, 8 and 13, one at a time", :aggregate_failures do
    sent = (0..20).index_with { |day| deliver(on: confirmed_on + day).map(&:subject) }.reject { |_, mails| mails.empty? }

    expect(sent).to eq(1 => ["Set your first alert"], 4 => ["Keep the stocks you follow in one list"],
                       8 => ["Find the stocks that meet your conditions"], 13 => ["What Pro adds"])
    expect(ActionMailer::Base.deliveries.map(&:to)).to all(eq([user.email]))
  end

  it "sends a step once, even if the job runs again the same day", :aggregate_failures do
    expect(deliver(on: confirmed_on + 1).size).to eq(1)
    expect(deliver(on: confirmed_on + 1)).to be_empty
    expect(deliver(on: confirmed_on + 2)).to be_empty
  end

  it "sends a step once if another run claimed it in between" do
    stale = User.find(user.id)
    deliver(on: confirmed_on + 1)

    expect { WelcomeEmails::DeliverService.call(stale, today: confirmed_on + 1) }.not_to have_enqueued_mail
  end

  context "with a run missed" do
    it "sends a step the day after its own" do
      expect(subjects([2])).to eq(["Set your first alert"])
    end

    it "drops a step later than that, for good, and never sends two in a day", :aggregate_failures do
      expect(subjects([5])).to eq(["Keep the stocks you follow in one list"])
      expect(subjects([10])).to be_empty
      expect(subjects([13, 14])).to eq(["What Pro adds"])
    end

    it "sends nothing after the last step's window" do
      expect(subjects([20, 21])).to be_empty
    end
  end

  context "with the action already done" do
    it "skips the alert after an indicator or a price alert", :aggregate_failures do
      create(:price_alert, user: user)

      expect(subjects([1, 2])).to be_empty
      expect(subjects([4])).to eq(["Keep the stocks you follow in one list"])
    end

    it "skips the watchlist, the saved screen and Pro", :aggregate_failures do
      create(:watchlist_item, user: user)
      create(:saved_screener, user: user)
      user.update!(plan: "pro")

      expect(subjects(0..20)).to eq(["Set your first alert"])
    end

    it "says nothing of Pro to a member who is trying it" do
      user.update!(pro_trial_ends_at: confirmed_on.in_time_zone + 15.days)
      expect(subjects([13, 14])).to be_empty
    end

    it "doesn't send a skipped step later, once it is undone" do
      watched = create(:watchlist_item, user: user)
      deliver(on: confirmed_on + 4)
      watched.destroy

      expect(subjects([5])).to be_empty
    end
  end

  it "sends nothing to members who confirmed before the emails existed" do
    user.update_columns(welcome_emails_from: nil)

    expect(subjects(0..20)).to be_empty
  end

  it "waits for the confirmation", :aggregate_failures do
    unconfirmed = create(:user, :unconfirmed)
    expect(unconfirmed.welcome_emails_from).to be_nil

    travel_to(confirmed_on.in_time_zone + 20.hours) { unconfirmed.confirm }
    expect(unconfirmed.reload.welcome_emails_from).to eq(confirmed_on)
  end

  it "counts a Google sign-up from its creation" do
    result = travel_to(confirmed_on.in_time_zone) { Users::GoogleSignInService.call(auth: google_auth) }

    expect(result.user.welcome_emails_from).to eq(confirmed_on)
  end

  it "doesn't start again after a change of address", :aggregate_failures do
    travel_to(confirmed_on.in_time_zone + 3.days) do
      user.update!(email: "new@example.com")
      user.confirm
    end

    expect(user.reload).to have_attributes(email: "new@example.com", welcome_emails_from: confirmed_on)
  end

  it "stops after the link in an email" do
    RecurringEmails::StopService.call(RecurringEmail.new(kind: "welcome", user: user))

    expect(subjects(0..20)).to be_empty
  end

  it "goes on with the other members after one fails" do
    other = travel_to(confirmed_on.in_time_zone) { create(:user) }
    allow(WelcomeMailer).to receive(:first_alert).and_call_original
    allow(WelcomeMailer).to receive(:first_alert).with(user).and_raise("no mail server")

    expect(deliver(on: confirmed_on + 1).map(&:to)).to eq([[other.email]])
  end

  it "runs in New York's morning on the notifications lane, between the checks at current prices", :aggregate_failures do
    tasks = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"]
    cron = Fugit::Cron.parse(tasks.dig("welcome_emails", "schedule"))
    crons = tasks.except("welcome_emails").values.pluck("schedule").select { it&.include?("*") }.map { Fugit::Cron.parse(it) }
    taken = crons.select { |other| other.hours.nil? || other.hours.include?(13) }.flat_map(&:minutes)

    expect(cron.hours).to eq([13])
    expect(taken).not_to include(*cron.minutes)
    expect(described_class.queue_name).to eq("notifications")
  end
end
