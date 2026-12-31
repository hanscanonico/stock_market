# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letters::WriteService do
  include ActiveSupport::Testing::TimeHelpers

  let(:attributes) { { body: "Stay the course.", fall: "20", email: "me@example.com" } }

  def write(**changes) = described_class.call(attributes: attributes.merge(changes), locale: :fr)

  it "keeps the letter in the page's language and asks its address to confirm it", :aggregate_failures do
    expect { expect(write).to be_sent }.to have_enqueued_job(LetterDeliveryJob).with(kind_of(Integer), "confirmation")

    expect(Letter.sole).to have_attributes(fall: 20, locale: "fr", written_on: Date.current, confirmed_at: nil)
    expect(LetterTally.find_by(event: "written").count).to eq(1)
  end

  it "keeps nothing that isn't valid", :aggregate_failures do
    result = write(email: "not an address")

    expect(result.state).to eq(:invalid)
    expect(Letter.count).to eq(0)
  end

  it "keeps nothing once the day's confirmations are used, and says so", :aggregate_failures do
    LetterTally.upsert({ day: Date.current, event: "written", count: LetterTally::CONFIRMATIONS_PER_DAY },
                       unique_by: %i[day event])

    expect(write.state).to eq(:full)
    expect(Letter.count).to eq(0)
  end

  it "says the same to a known address once the confirmations are used" do
    create(:letter, email: "me@example.com")
    LetterTally.upsert({ day: Date.current, event: "written", count: LetterTally::CONFIRMATIONS_PER_DAY },
                       unique_by: %i[day event])

    expect(write.state).to eq(:full)
  end

  it "writes no letter for the arrivals of the day" do
    LetterTally.upsert({ day: Date.current, event: "arrival", count: LetterTally::LETTERS_PER_DAY }, unique_by: %i[day event])

    expect(write).to be_sent
  end

  context "with a mailbox sent as many confirmations as it may have" do
    before { LetterMailbox::CONFIRMATIONS.times { LetterMailbox.record("me@gmail.com") } }

    it "answers the same to another spelling of it, and sends nothing", :aggregate_failures do
      expect { expect(write(email: "M.E+letters@gmail.com")).to be_sent }.not_to have_enqueued_job(LetterDeliveryJob)
      expect(Letter.count).to eq(0)
    end

    it "sends one again once the oldest is past the mailbox's memory" do
      travel LetterMailbox::MEMORY + 1.minute

      expect { write(email: "me@gmail.com") }.to change(Letter, :count).by(1)
    end
  end

  it "counts apart the confirmations of the emails at a cross" do
    CrossEmailMailbox::CONFIRMATIONS.times { CrossEmailMailbox.record("me@example.com") }

    expect { write }.to change(Letter, :count).by(1)
  end

  it "remembers the mailbox of each confirmation, never its address" do
    write

    expect(LetterMailbox.sole.digest).to eq(Mailbox.digest("me@example.com"))
  end

  context "with as many letters as an address may have" do
    before { create_list(:letter, Letter::PER_ADDRESS, email: "me@example.com") }

    it "answers the same, and sends nothing", :aggregate_failures do
      expect { expect(write).to be_sent }.not_to have_enqueued_job(LetterDeliveryJob)
      expect(Letter.count).to eq(Letter::PER_ADDRESS)
    end
  end

  context "with one letter less" do
    before { create_list(:letter, Letter::PER_ADDRESS - 1, email: "me@example.com") }

    it "keeps one more" do
      expect { write }.to change(Letter, :count).by(1)
    end
  end
end
