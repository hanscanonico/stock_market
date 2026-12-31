# frozen_string_literal: true

require "rails_helper"

RSpec.describe NotableEventsJob do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:monday) { Date.new(2027, 3, 8) }
  let!(:admin) { create(:user, role: :admin) }
  let(:found) { [] }

  before do
    create(:user)
    travel_to monday.in_time_zone("UTC") + 6.hours
    allow(NotableEvents::FindService).to receive(:call) { found }
  end

  def event(kind = "cross", on: monday - 1, variant: "death")
    { kind: kind, subject: "^GSPC", variant: variant, occurred_on: on, facts: {} }
  end

  def emails
    enqueued_jobs.select { it["job_class"] == "EmailDeliveryJob" }.map do |job|
      _mailer, _action, _delivery, options = ActiveJob::Arguments.deserialize(job["arguments"])
      [options[:params], *options[:args]]
    end
  end

  def run
    clear_enqueued_jobs
    described_class.perform_now
    emails.map { |_params, user, ids| [user, NotableEvent.where(id: ids).rarest_first.pluck(:kind, :occurred_on)] }
  end

  it "emails each admin the events found, the rarest first" do
    found.push(event("period_end"), event("cross"), event("bear_market"))

    expect(run).to eq([[admin, [["bear_market", monday - 1], ["cross", monday - 1], ["period_end", monday - 1]]]])
  end

  it "sends nothing on a day nothing happened" do
    expect(run).to be_empty
  end

  it "sends each event once, after a second run or a second import of the same day", :aggregate_failures do
    found.push(event)
    run

    expect(run).to be_empty
    travel 1.day
    expect(run).to be_empty
  end

  it "sends one email a day at most, and an event found after it the next day", :aggregate_failures do
    found.push(event)
    run
    found.push(event("record"))

    expect(run).to be_empty
    travel 1.day
    expect(run).to eq([[admin, [["record", monday - 1]]]])
  end

  it "doesn't send an event again once a corrected price moved it by a day" do
    found.push(event)
    run
    travel 1.day
    found.replace([event(on: monday)])

    expect(run).to be_empty
  end

  it "says the real date of an event found days late" do
    found.push(event("correction", on: monday - 6))

    expect(run.dig(0, 1)).to eq([["correction", monday - 6]])
  end

  it "looks 10 days back once an event is kept, and only 2 before, as on the first deploy", :aggregate_failures do
    run
    expect(NotableEvents::FindService).to have_received(:call).with(since: monday - 2)

    NotableEvent.note(**event(on: monday - 30))
    run
    expect(NotableEvents::FindService).to have_received(:call).with(since: monday - 10)
  end

  it "never looks before the first event kept", :aggregate_failures do
    NotableEvent.note(**event(on: monday - 3))
    run
    expect(NotableEvents::FindService).to have_received(:call).with(since: monday - 3)

    NotableEvent.note(**event("record", on: monday - 20))
    run
    expect(NotableEvents::FindService).to have_received(:call).with(since: monday - 10)
  end

  context "with a deploy on December 31" do
    let(:old_cross) { event(on: Date.new(2026, 12, 29)) }
    let(:year_end) { event("period_end", on: Date.new(2026, 12, 31), variant: "year") }
    let(:record) { event("record", on: Date.new(2026, 12, 31), variant: "new") }
    let(:late) { [] }

    before do
      allow(NotableEvents::FindService).to receive(:call) do |since:|
        [old_cross, record, *late].select { it[:occurred_on] >= since }
      end
    end

    def run_at(time)
      travel_to time
      run.flat_map(&:last)
    end

    it "never sends what happened before it, and sends an event of its last day found late", :aggregate_failures do
      expect(run_at(Time.utc(2027, 1, 1, 5, 50))).to eq([["record", Date.new(2026, 12, 31)]])
      late.push(year_end)
      expect(run_at(Time.utc(2027, 1, 1, 11, 20))).to be_empty
      expect(run_at(Time.utc(2027, 1, 2, 5, 50))).to eq([["period_end", Date.new(2026, 12, 31)]])
      expect(NotableEvent.where(occurred_on: Date.new(2026, 12, 29))).to be_empty
    end
  end

  it "names each admin's email of the day, so that the mail server drops a second copy" do
    found.push(event)
    run

    expect(emails.map(&:first)).to eq([{ delivery_id: "notable-events-#{monday}-#{admin.id}" }])
  end

  it "leaves the events to the next run if the email can't be queued", :aggregate_failures do
    found.push(event)
    allow(NotableEventMailer).to receive(:with).and_raise(ActiveJob::EnqueueError)

    expect { described_class.perform_now }.to raise_error(ActiveJob::EnqueueError)
    expect(NotableEvent.pending.count).to eq(1)
    allow(NotableEventMailer).to receive(:with).and_call_original
    expect(run).to eq([[admin, [["cross", monday - 1]]]])
  end

  it "runs once the funds and gold are in, and again once the Arena's rounds have settled" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"]
    hours = %w[daily_asset_update_commodity notable_events alpha_arena_daily notable_events_after_arena]
            .map { |task| schedule.dig(task, "schedule").split.first(2).reverse.join(":") }

    expect(hours).to eq(%w[5:30 5:50 10:45 11:20])
  end
end
