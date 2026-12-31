# frozen_string_literal: true

require "rails_helper"

RSpec.describe Letter do
  include ActiveSupport::Testing::TimeHelpers

  def stored(letter) = described_class.connection.select_one("SELECT email, body FROM letters WHERE id = #{letter.id}")

  it "keeps its text and address unreadable in the database", :aggregate_failures do
    letter = create(:letter, email: "Me@Example.com ", body: "Hold on, I said.")

    expect(stored(letter).values.join).not_to include("Hold on", "example")
    expect(described_class.find(letter.id)).to have_attributes(body: "Hold on, I said.", email: "me@example.com")
    expect(described_class.where(email: " ME@example.com").sole).to eq(letter)
  end

  it "takes an address of up to 254 characters", :aggregate_failures do
    expect(build(:letter, email: "#{'a' * 242}@example.com")).to be_valid
    expect(build(:letter, email: "#{'a' * 243}@example.com")).not_to be_valid
  end

  it "waits for a fall of 10% or 20% only" do
    expect(build(:letter, fall: 15)).not_to be_valid
  end

  it "takes a text up to its limit", :aggregate_failures do
    expect(build(:letter, body: "a" * described_class::MAX_LENGTH)).to be_valid
    expect(build(:letter, body: "a" * (described_class::MAX_LENGTH + 1))).not_to be_valid
  end

  it "is found by its token, and by nothing else", :aggregate_failures do
    letter = create(:letter)

    expect(described_class.from_token(letter.token)).to eq(letter)
    expect(described_class.from_token(letter.id.to_s)).to be_nil
    expect(described_class.from_token(nil)).to be_nil
  end

  it "keeps a link alive from one yearly reminder to the next, and no longer", :aggregate_failures do
    letter = create(:letter)
    token = letter.token

    travel described_class::REMINDER_EVERY + 1.week
    expect(described_class.from_token(token)).to eq(letter)
    travel described_class::LINK_LIFE
    expect(described_class.from_token(token)).to be_nil
  end

  it "opens no other letter that a restored backup gives the same id" do
    letter = create(:letter)
    token = letter.token
    letter.destroy!

    create(:letter, id: letter.id)

    expect(described_class.from_token(token)).to be_nil
  end

  describe ".due" do
    let!(:before_the_fall) { create(:letter, :confirmed, after_date: Date.new(2027, 3, 4)) }

    before do
      create(:letter, :confirmed, after_date: Date.new(2027, 3, 5))
      create(:letter, :confirmed, fall: 20, after_date: Date.new(2027, 3, 1))
      create(:letter, after_date: Date.new(2027, 3, 1))
    end

    it "gives the confirmed letters of that fall written before its first close past the line" do
      expect(described_class.due(10, Date.new(2027, 3, 5))).to contain_exactly(before_the_fall)
    end

    it "gives none before any fall" do
      expect(described_class.due(10, nil)).to be_empty
    end
  end

  describe ".reminder_due" do
    let(:now) { Time.zone.local(2028, 3, 5, 12) }

    it "gives those confirmed or last reminded a year ago or more", :aggregate_failures do
      year_old = create(:letter, :confirmed, confirmed_at: 1.year.before(now))
      reminded = create(:letter, :confirmed, confirmed_at: 3.years.before(now), reminded_at: 1.year.before(now))
      create(:letter, :confirmed, confirmed_at: (1.year - 1.minute).before(now))
      create(:letter, :confirmed, confirmed_at: 3.years.before(now), reminded_at: 1.month.before(now))
      create(:letter, created_at: 2.years.before(now))

      expect(described_class.reminder_due(now)).to contain_exactly(year_old, reminded)
      expect([year_old, reminded]).to all(be_reminder_due(now))
    end
  end

  describe "the account of its address" do
    let!(:letter) { create(:letter, email: "member@example.com") }

    it "takes it along as it is deleted" do
      expect { create(:user, email: "member@example.com").destroy }.to change(described_class, :count).by(-1)
    end

    it "leaves it to a stranger who signed up with that address and never confirmed" do
      create(:user, :unconfirmed, email: "member@example.com").destroy

      expect(letter.reload).to be_present
    end
  end
end
