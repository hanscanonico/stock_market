# frozen_string_literal: true

require "rails_helper"

RSpec.describe User do
  describe "validations" do
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_presence_of(:password) }

    context "email uniqueness" do
      subject { build(:user) }

      it { is_expected.to validate_uniqueness_of(:email).case_insensitive }
    end

    it "validates role inclusion" do
      user = build(:user, role: "user")
      expect(user).to be_valid

      user.role = "admin"
      expect(user).to be_valid

      expect { user.role = "invalid" }.to raise_error(ArgumentError)
    end
  end

  describe "role enum" do
    let(:user) { create(:user) }

    it "defaults to user role" do
      expect(user.role).to eq("user")
      expect(user.user?).to be true
      expect(user.admin?).to be false
    end

    it "can be set to admin" do
      user.update(role: "admin")
      expect(user.role).to eq("admin")
      expect(user.admin?).to be true
      expect(user.user?).to be false
    end

    it "provides role predicates" do
      expect(user).to respond_to(:user?)
      expect(user).to respond_to(:admin?)
    end
  end

  describe "stripe methods" do
    describe "#stripe_active?" do
      %w[active trialing past_due].each do |status|
        context "with #{status} subscription_status" do
          it "returns true" do
            user = build(:user, subscription_status: status)
            expect(user.stripe_active?).to be true
          end
        end
      end

      %w[canceled unpaid incomplete incomplete_expired paused].each do |status|
        context "with #{status} subscription_status" do
          it "returns false" do
            user = build(:user, subscription_status: status)
            expect(user.stripe_active?).to be false
          end
        end
      end

      context "with nil subscription_status" do
        it "returns false" do
          user = build(:user, subscription_status: nil)
          expect(user.stripe_active?).to be false
        end
      end
    end

    describe "#sync_plan_from_stripe!" do
      %w[active trialing past_due].each do |status|
        context "with #{status} subscription_status" do
          it "keeps plan as pro" do
            user = create(:user, subscription_status: status)
            user.sync_plan_from_stripe!
            expect(user.reload.plan).to eq("pro")
          end
        end
      end

      context "with canceled subscription_status" do
        it "sets plan to free" do
          user = create(:user, :pro, subscription_status: "canceled")
          user.sync_plan_from_stripe!
          expect(user.reload.plan).to eq("free")
        end
      end
    end

    describe "#cancel_stripe_data!" do
      it "clears subscription id and sets plan to free" do
        user = create(:user, :with_stripe)
        user.cancel_stripe_data!
        expect(user.reload.stripe_subscription_id).to be_nil
        expect(user.subscription_status).to eq("canceled")
        expect(user.plan).to eq("free")
      end

      it "clears the scheduled cancellation date" do
        user = create(:user, :with_stripe, subscription_cancel_at: 1.day.from_now)
        user.cancel_stripe_data!
        expect(user.reload.subscription_cancel_at).to be_nil
      end
    end

    describe "#pro_ends_on" do
      it "is the date of the scheduled cancellation" do
        user = build(:user, subscription_cancel_at: Time.zone.local(2026, 11, 25, 12, 48))
        expect(user.pro_ends_on).to eq(Date.new(2026, 11, 25))
      end

      context "without a scheduled cancellation" do
        it "is nil" do
          expect(build(:user).pro_ends_on).to be_nil
        end
      end
    end
  end

  describe "#pro_trial_available?" do
    it "is open to a free member who never had a trial or a subscription" do
      expect(build_stubbed(:user)).to be_pro_trial_available
    end

    {
      "a Pro member" => { plan: "pro" },
      "a member who had a trial" => { pro_trial_ends_at: 1.day.ago },
      "a member with a live subscription" => { stripe_subscription_id: "sub_1", subscription_status: "past_due" },
      "a former subscriber" => { subscription_status: "canceled" }
    }.each do |who, attributes|
      it "is closed to #{who}" do
        expect(build_stubbed(:user, **attributes)).not_to be_pro_trial_available
      end
    end
  end

  describe "devise modules" do
    it "includes database_authenticatable" do
      expect(described_class.devise_modules).to include(:database_authenticatable)
    end

    it "includes registerable" do
      expect(described_class.devise_modules).to include(:registerable)
    end

    it "includes recoverable" do
      expect(described_class.devise_modules).to include(:recoverable)
    end

    it "includes rememberable" do
      expect(described_class.devise_modules).to include(:rememberable)
    end

    it "includes validatable" do
      expect(described_class.devise_modules).to include(:validatable)
    end

    it "includes confirmable" do
      expect(described_class.devise_modules).to include(:confirmable)
    end

    it "includes lockable" do
      expect(described_class.devise_modules).to include(:lockable)
    end

    it "includes timeoutable" do
      expect(described_class.devise_modules).to include(:timeoutable)
    end
  end

  describe "#nothing_set_up?" do
    let(:things) do
      [*%i[watchlist_item indicator_alert price_alert saved_screener arena_backtest].map { |kind| create(kind) },
       create(:arena_agent, :private_agent), create(:arena_follow, seen_through: Date.new(2025, 4, 30))]
    end

    it "ends with the first thing of any kind", :aggregate_failures do
      expect(create(:user)).to be_nothing_set_up
      expect([create(:user, claude_emails_through: Date.current), *things.map(&:user)].map(&:nothing_set_up?)).to all(be(false))
    end
  end

  describe "#authenticatable_salt" do
    it "is Devise's own until the first sign-out, so the sessions of before go on" do
      member = build_stubbed(:user)

      expect(member.authenticatable_salt).to eq(member.encrypted_password[0, 29])
    end
  end

  describe "watchlist" do
    it { is_expected.to have_many(:watchlist_items).dependent(:destroy) }
  end

  describe "lockable" do
    let(:user) { create(:user, password: "password123") }

    it "reports as locked with locked_at set" do
      user.update!(locked_at: Time.current, failed_attempts: 10)

      expect(user.access_locked?).to be true
    end

    it "is not locked with zero failed attempts" do
      expect(user.access_locked?).to be false
    end

    it "unlocks after lock period expires" do
      user.update!(locked_at: 2.hours.ago, failed_attempts: 10)

      expect(user.access_locked?).to be false
    end

    it "remains locked within lock period" do
      user.update!(locked_at: 30.minutes.ago, failed_attempts: 10)

      expect(user.access_locked?).to be true
    end
  end
end
